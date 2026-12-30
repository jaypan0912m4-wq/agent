// Runs the specs in this folder against the real source: node tests/run.mjs [name filter]
// Needs the Luau runtime (github.com/luau-lang/luau/releases) on the PATH, or its path in LUAU.
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const root = process.env.GAME ?? join(here, "..");
const walk = (d) => readdirSync(d).flatMap((n) => {
  const p = join(d, n);
  return statSync(p).isDirectory() ? walk(p) : [p];
});
const quote = (s) => {
  let level = "==";
  while (s.includes(`]${level}]`)) level += "=";
  return `[${level}[\n${s}]${level}]`;
};
const text = (p) => readFileSync(p, "utf8").replace(/\r\n/g, "\n");
const table = (dir) => `{ ${["src", "studio"].flatMap((d) => walk(join(dir, d))).filter((f) => f.endsWith(".luau"))
  .map((f) => `["${relative(dir, f).replaceAll("\\", "/")}"] = ${quote(text(f))}`).join(",\n")} }`;

const specs = readdirSync(here).filter((f) => f.endsWith(".spec.luau") && f.includes(process.argv[2] ?? ""));
const out = join(mkdtempSync(join(tmpdir(), "fps-")), "all.luau");
// What tools/deploy.mjs would send to Studio, with a file added that tries to break out of its quotes.
const work = dirname(out);
cpSync(join(root, "src"), join(work, "src"), { recursive: true });
writeFileSync(join(work, "src/shared/Nasty.luau"), 'return "]====] ]=====] \\n \\\\ %s 中文"\n');
spawnSync(process.execPath, [join(root, "tools/deploy.mjs"), join(work, "src"), join(work, "steps.json")]);
const steps = JSON.parse(text(join(work, "steps.json")));

writeFileSync(out, `local SOURCES = ${table(root)}
local STEPS = { ${steps.map((s) => `{ note = ${quote(s.note)}, code = ${quote(s.args.code)} }`).join(",\n")} }
local roblox = (function() ${text(join(here, "roblox.luau"))}
end)()
local layout = (function() ${text(join(here, "layout.luau"))}
end)()
local failed, passed = 0, 0
local function test(name, f)
	local start = os.clock()
	local ok, problem = xpcall(f, function(m) return m .. "\\n" .. debug.traceback() end)
	if ok then passed += 1 else failed += 1 end
	print((if ok then "  ok    " else "  FAIL  ") .. name .. string.format("  (%.1f s)", os.clock() - start))
	if not ok then print(problem) end
end
${specs.map((f) => `print("${f}")\n;(function() ${text(join(here, f))}\nend)()`).join("\n")}
print(passed .. " passed, " .. failed .. " failed")
if failed > 0 then error("tests failed", 0) end
`);
const result = spawnSync(process.env.LUAU ?? "luau", ["-O2", out], { stdio: "inherit" });
if (result.error) console.error("Could not start Luau:", result.error.message);
process.exit(result.status ?? 1);
