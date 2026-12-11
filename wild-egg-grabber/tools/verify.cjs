const fs = require("node:fs");
const path = require("node:path");

const modulePath = process.argv[2];
if (!modulePath) throw new Error("Pass the path to an existing Fengari module.");
const fengari = require(path.resolve(modulePath));
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;
const vm = lauxlib.luaL_newstate();
lualib.luaL_openlibs(vm);

function assertLua(status) {
    if (status !== lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(vm, -1)));
}

for (const [globalName, fileName] of [["MAIN", "main.lua"], ["CONFIG", "config.lua"]]) {
    const file = path.join(__dirname, "..", "WildEggGrabber", "Scripts", fileName);
    const source = fs.readFileSync(file);
    assertLua(lauxlib.luaL_loadbuffer(vm, source, null, to_luastring(fileName)));
    lua.lua_pop(vm, 1);
    lua.lua_pushlstring(vm, source, source.length);
    lua.lua_setglobal(vm, to_luastring(globalName));
    console.log(`Compiled ${fileName}`);
}

const harness = fs.readFileSync(path.join(__dirname, "behavior.lua"));
assertLua(lauxlib.luaL_loadbuffer(vm, harness, null, to_luastring("@behavior.lua")));
assertLua(lua.lua_pcall(vm, 0, 0, 0));
