"use strict";

const {
  lua,
  lauxlib,
  lualib,
  to_jsstring,
  to_luastring,
} = require("fengari");

const mainPath = process.argv[2];
const oldConfigBase64 = process.env.PALBOXTEAMS_OLD_CONFIG_BASE64;
if (!mainPath || !oldConfigBase64) {
  throw new Error("main.lua path and PALBOXTEAMS_OLD_CONFIG_BASE64 are required");
}

const oldConfig = Buffer.from(oldConfigBase64, "base64").toString("utf8");
const state = lauxlib.luaL_newstate();
lualib.luaL_openlibs(state);

function check(status, label) {
  if (status !== lua.LUA_OK) {
    const message = to_jsstring(lua.lua_tostring(state, -1));
    throw new Error(`${label}: ${message}`);
  }
}

function run(source, label) {
  check(
    lauxlib.luaL_loadbuffer(
      state,
      to_luastring(source),
      null,
      to_luastring(label),
    ),
    `${label} compile`,
  );
  check(lua.lua_pcall(state, 0, 0, 0), `${label} execute`);
}

run(
  `package.preload.config = function()
${oldConfig}
end

os.getenv = function() return nil end

local fixture_files = {
  ["PalboxTeams_CustomGroups.tsv"] =
    "PALBOX_TEAMS_CUSTOM_GROUPS_V1\\n" ..
    "G\\tfixture_group\\tFixture Group\\tFG\\t0\\n" ..
    "P\\traid_team\\t1\\t0\\t0\\t0\\n" ..
    "P\\tfixture_group\\t0\\t1\\t0\\t0\\n",
  ["PalboxTeams_v030_Data.tsv"] =
    "PALBOX_TEAMS_DATA_V1\\n" ..
    "M\\tpal_default\\traid_team\\tFixture Pal\\t42\\n" ..
    "M\\tpal_custom\\tfixture_group\\tFixture Custom\\t17\\n",
}

local function fixture_file(content)
  local lines = {}
  for line in content:gmatch("([^\\n]+)") do lines[#lines + 1] = line end
  local index = 1
  return {
    read = function(_, format)
      assert(format == "*l")
      local line = lines[index]
      index = index + 1
      return line
    end,
    lines = function()
      return function()
        local line = lines[index]
        index = index + 1
        return line
      end
    end,
    close = function() end,
  }
end

io.open = function(path, mode)
  if mode ~= "rb" then return nil, "fixture is read-only" end
  for suffix, content in pairs(fixture_files) do
    if tostring(path):sub(-#suffix) == suffix then return fixture_file(content) end
  end
  return nil, "fixture file not found"
end

Key = { F7 = {} }
RegisterHook = function() return 1, 2 end
NotifyOnNewObject = function() return true end
RegisterKeyBind = function() return true end
ExecuteInGameThread = function(callback) callback() end
StaticFindObject = function() return nil end
LoadAsset = function() return nil end
FindAllOf = function() return {} end
`,
  "stage1 fixture prelude",
);

check(
  lauxlib.luaL_loadfile(state, to_luastring(mainPath)),
  "main.lua load",
);
check(lua.lua_pcall(state, 0, 0, 0), "main.lua initialization");

run(
  `local config = require("config")
assert(config.EnableLifecycleDiagnostics == nil, "fixture is not the old config")
assert(PalboxTeamsAPI.IsMember("pal_default", "raid_team") == true)
assert(PalboxTeamsAPI.IsMember("pal_custom", "fixture_group") == true)

local default_status =
  PalboxTeamsAPI.GetPalProtectionStatus("pal_default", "Condensing")
assert(default_status.IsProtected == true)
assert(default_status.PrimaryProtectingGroup == "Raid Team")

local custom_status =
  PalboxTeamsAPI.GetPalProtectionStatus("pal_custom", "Selling")
assert(custom_status.IsProtected == true)
assert(custom_status.PrimaryProtectingGroup == "Fixture Group")

local found_custom = false
for _, group in ipairs(PalboxTeams_CustomGroupManager.groups or {}) do
  if group.Id == "fixture_group" then
    found_custom = group.ProtectFromSelling == true
  end
end
assert(found_custom == true)
`,
  "stage1 compatibility assertions",
);

lua.lua_close(state);
console.log("stage1-load-ok old-config memberships protection-rows");
