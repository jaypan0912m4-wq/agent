// Turns the files under src/ into Studio steps: node deploy.mjs <src dir> <steps.json> [path filter]
// Each script opens in Studio's editor as it arrives, so it can be watched.
import { readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { join, relative, sep } from "node:path";

const [srcDir, out, filter = ""] = process.argv.slice(2);
const ROOTS = {
  shared: ['game:GetService("ReplicatedStorage")', "Shared"],
  server: ['game:GetService("ServerScriptService")', "Server"],
  client: ['game:GetService("StarterPlayer").StarterPlayerScripts', "Client"],
};
const walk = (d) => readdirSync(d).flatMap((n) => {
  const p = join(d, n);
  return statSync(p).isDirectory() ? walk(p) : [p];
});
const quote = (s) => { // a long string whose closing bracket the source does not contain
  let level = "====";
  while (s.includes(`]${level}]`)) level += "=";
  return `[${level}[\n${s}]${level}]`;
};

const files = walk(srcDir).filter((f) => f.endsWith(".luau"))
  .map((f) => ({ f, parts: relative(srcDir, f).split(sep) }))
  .sort((a, b) => a.f.localeCompare(b.f))
  .filter(({ parts }) => parts.join("/").includes(filter));

const steps = files.map(({ f, parts }) => {
  const [service, top] = ROOTS[parts[0]];
  const file = parts.at(-1);
  const isInit = file.startsWith("init.");
  const cls = file.endsWith(".server.luau") ? "Script" : file.endsWith(".client.luau") ? "LocalScript" : "ModuleScript";
  const path = [top, ...parts.slice(1, -1), ...(isInit ? [] : [file.replace(/\.luau$/, "")])];
  return {
    tool: "execute_luau",
    note: path.join("/"),
    args: {
      datamodel_type: "Edit",
      code: `local Editor = game:GetService("ScriptEditorService")
local at: any = ${service}
local path = { ${path.map((p) => JSON.stringify(p)).join(", ")} }
for i, name in path do
	local class = if i == #path then "${cls}" else "Folder"
	local child = at:FindFirstChild(name)
	if child and i == #path and child.ClassName ~= class then
		local new = Instance.new(class)
		new.Name = name
		for _, kid in child:GetChildren() do kid.Parent = new end
		child:Destroy()
		new.Parent = at
		child = new
	elseif not child then
		child = Instance.new(class)
		child.Name = name
		child.Parent = at
	end
	at = child
end
local source = ${quote(readFileSync(f, "utf8").replace(/\r\n/g, "\n"))}
at.Source = source
-- Show it in the editor. Nothing waits for this, because editor calls sometimes never return.
task.spawn(function() pcall(function() Editor:OpenScriptDocumentAsync(at) end) end)
task.wait(0.4)
assert(at.Source == source, "source did not match")
return at:GetFullName() .. " - " .. #string.split(source, "\\n") .. " lines"`,
    },
  };
});
writeFileSync(out, JSON.stringify(steps));
console.log(`${steps.length} scripts ready`);
