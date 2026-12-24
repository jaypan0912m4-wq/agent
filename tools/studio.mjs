// Talks to Roblox Studio's built-in MCP server over stdio.
//   node studio.mjs list                      -> list the tools Studio offers
//   node studio.mjs steps.json [outDir]       -> run [{ "tool": "...", "args": {...} }, ...] in order
// An argument written as { "$file": "path" } is replaced by that file's text (relative to steps.json).
import { spawn } from "node:child_process";
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve, join } from "node:path";

const [mode, outDir = "."] = process.argv.slice(2);
if (!mode) {
  console.error("usage: node studio.mjs list | steps.json [outDir]");
  process.exit(2);
}

const launcher = join(process.env.LOCALAPPDATA, "Roblox", "mcp.bat");
const child = spawn("cmd.exe", ["/c", launcher], { stdio: ["pipe", "pipe", "pipe"] });
child.stderr.on("data", (d) => process.env.STUDIO_DEBUG && process.stderr.write(d));

let nextId = 1;
let buffer = "";
const waiting = new Map();
child.stdout.setEncoding("utf8");
child.stdout.on("data", (chunk) => {
  buffer += chunk;
  let nl;
  while ((nl = buffer.indexOf("\n")) >= 0) {
    const line = buffer.slice(0, nl).trim();
    buffer = buffer.slice(nl + 1);
    if (!line) continue;
    let msg;
    try { msg = JSON.parse(line); } catch { continue; }
    const entry = waiting.get(msg.id);
    if (entry && ("result" in msg || "error" in msg)) {
      waiting.delete(msg.id);
      clearTimeout(entry.timer);
      msg.error ? entry.reject(new Error(JSON.stringify(msg.error))) : entry.resolve(msg.result);
    }
  }
});
child.on("exit", (code) => {
  for (const e of waiting.values()) e.reject(new Error(`Studio MCP exited (${code})`));
});

const send = (obj) => child.stdin.write(JSON.stringify({ jsonrpc: "2.0", ...obj }) + "\n");
const request = (method, params, ms = 90000) => new Promise((res, rej) => {
  const id = nextId++;
  const timer = setTimeout(() => { waiting.delete(id); rej(new Error(`${method} timed out`)); }, ms);
  waiting.set(id, { resolve: res, reject: rej, timer });
  send({ id, method, params });
});

function fillFiles(value, base) {
  if (Array.isArray(value)) return value.map((v) => fillFiles(v, base));
  if (value && typeof value === "object") {
    if (typeof value.$file === "string") return readFileSync(resolve(base, value.$file), "utf8");
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, fillFiles(v, base)]));
  }
  return value;
}

let failed = false;
try {
  const init = await request("initialize", {
    protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "studio-steps", version: "1.0.0" },
  }, 20000);
  send({ method: "notifications/initialized" });
  console.log("connected:", JSON.stringify(init.serverInfo));
  if (mode === "list") {
    for (let i = 0; i < 5 && !(await request("tools/list", {})).tools.length; i++) await new Promise((r) => setTimeout(r, 3000));
    const listed = await request("tools/list", {}); const tools = listed.tools; console.log("tool count:", tools.length, "| server says:", (init.instructions || "").slice(0, 1500), "| caps:", JSON.stringify(init.capabilities));
    for (const t of tools) {
      console.log(`\n## ${t.name}\n${(t.description || "").slice(0, 420)}\n${JSON.stringify(t.inputSchema?.properties ?? {})} required=${JSON.stringify(t.inputSchema?.required ?? [])}`);
    }
  } else {
    const file = resolve(mode);
    const steps = fillFiles(JSON.parse(readFileSync(file, "utf8")), dirname(file));
    // Studio polls for new clients, so it can take most of a minute to show up.
    let studioId;
    for (let i = 0; i < 45 && !studioId; i++) {
      const r = await request("tools/call", { name: "list_roblox_studios", arguments: {} }).catch(() => null);
      try { const d = JSON.parse(r.content[0].text); studioId = d.studios[0]?.id ?? d.studios[0]?.studio_id; if (studioId) console.log("studio:", JSON.stringify(d.studios)); } catch {}
      if (!studioId) await new Promise((res) => setTimeout(res, 2000));
    }
    if (!studioId) throw new Error("Studio did not connect");
    const state = JSON.parse((await request("tools/call", { name: "list_roblox_studios", arguments: {} })).content[0].text);
    if (state.studios[0].mode !== "Edit" && steps.some((s) => s.tool === "start_stop_play" || s.args?.datamodel_type === "Edit")) throw new Error("a playtest is already running; leaving it alone");
    let shot = 0;
    for (const [i, step] of steps.entries()) {
      if (step.wait) { await new Promise((r) => setTimeout(r, step.wait * 1000)); continue; }
      const result = await request("tools/call", { name: step.tool, arguments: { studio_id: studioId, ...step.args } }, 40000);
      console.log(`\n[${i + 1}/${steps.length}] ${step.tool}${step.note ? " - " + step.note : ""}${result.isError ? "  ** ERROR **" : ""}`);
      for (const c of result.content ?? []) {
        if (c.type === "text") console.log(c.text.slice(0, step.max ?? 6000));
        else if (c.type === "image") {
          mkdirSync(outDir, { recursive: true });
          const name = join(outDir, `shot-${Date.now()}-${++shot}.${(c.mimeType || "image/png").split("/")[1]}`);
          writeFileSync(name, Buffer.from(c.data, "base64"));
          console.log("saved image:", resolve(name));
        }
      }
      if (result.isError) { failed = true; if (!step.optional) break; }
    }
  }
} catch (e) {
  failed = true;
  console.error("FAILED:", e.message);
}
child.stdin.end();
setTimeout(() => { child.kill(); process.exit(failed ? 1 : 0); }, 300);
