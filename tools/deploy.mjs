// Turns the files under src/ into Studio steps: node deploy.mjs <src dir> <steps.json> [path filter]
// Each script opens in Studio's editor and fills in as it is written, so it can be watched.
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
const quote = (s) => `[====[\n${s}]====]`;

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
pcall(function() Editor:OpenScriptDocumentAsync(at) end)
local lines = string.split(source, "\\n")
for i = 1, 5 do
	local part = table.concat(lines, "\\n", 1, math.max(1, #lines * i // 6))
	pcall(function() Editor:UpdateSourceAsync(at, function() return part end) end)
	task.wait(0.12)
end
Editor:UpdateSourceAsync(at, function() return source end)
task.wait(0.2)
assert(at.Source == source, "source did not match")
return at:GetFullName() .. " - " .. #lines .. " lines"`,
    },
  };
});
writeFileSync(out, JSON.stringify(steps));
console.log(`${steps.length} scripts ready`);
