"use strict";

const fs = require("fs");
const path = require("path");
const fengari = require("fengari");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;

const root = path.resolve(__dirname, "..");
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

function runFile(filePath) {
  const code = fs.readFileSync(filePath, "utf8");
  const buf = to_luastring(code);
  const name = to_luastring("@" + path.basename(filePath));
  let status = lauxlib.luaL_loadbuffer(L, buf, buf.length, name);
  if (status !== lua.LUA_OK) {
    throw new Error(path.basename(filePath) + ": " + to_jsstring(lua.lua_tostring(L, -1)));
  }
  status = lua.lua_pcall(L, 0, 0, 0);
  if (status !== lua.LUA_OK) {
    throw new Error(path.basename(filePath) + ": " + to_jsstring(lua.lua_tostring(L, -1)));
  }
}

function callParse(name, source) {
  lua.lua_getglobal(L, to_luastring("FSS_CheckParse"));
  lua.lua_pushstring(L, to_luastring(name));
  lua.lua_pushstring(L, to_luastring(source));
  const status = lua.lua_pcall(L, 2, 0, 0);
  if (status !== lua.LUA_OK) {
    throw new Error("parse " + name + ": " + to_jsstring(lua.lua_tostring(L, -1)));
  }
}

function walkFss(dir, acc) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === "node_modules" || entry.name === ".git") continue;
      walkFss(full, acc);
    } else if (entry.name.endsWith(".fss")) {
      acc.push(full);
    }
  }
  return acc;
}

runFile(path.join(__dirname, "mocks.lua"));
runFile(path.join(root, "fivescript", "server", "lexer.lua"));
runFile(path.join(root, "fivescript", "server", "parser.lua"));
runFile(path.join(root, "fivescript", "server", "executor.lua"));
runFile(path.join(__dirname, "unit.lua"));

for (const file of walkFss(root, [])) {
  const rel = path.relative(root, file).replace(/\\/g, "/");
  callParse(rel, fs.readFileSync(file, "utf8"));
}

runFile(path.join(root, "fivescript", "server", "main.lua"));
runFile(path.join(__dirname, "integration.lua"));

// Browser linter stays in step with kick/ban.
require(path.join(root, "web-linter", "validate.js"));
const web = global.FiveScriptValidate.validate(
  'on player command "k":\n    kick player "bye"\n    ban player "nope"\n',
  "web.fss"
);
if (!web.ok || web.triggerCount !== 1) {
  console.error("FAIL web linter kick/ban", web);
  process.exit(1);
}
console.log("PASS web linter kick/ban");

lua.lua_getglobal(L, to_luastring("FSS_FAIL"));
const failed = Number(lua.lua_tointeger(L, -1));
if (!Number.isFinite(failed)) {
  console.error("Could not read FSS_FAIL from the Lua test state");
  process.exit(1);
}
if (failed !== 0) process.exit(1);
