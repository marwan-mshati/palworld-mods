local project_root = assert(arg[1], "project root argument is required")
package.path = project_root .. "/Scripts/?.lua;" .. package.path

if arg[2] == "old-config" then
    package.preload["config"] = function()
        return {
            Groups = {
                { Id = "legacy_group", Name = "Legacy Group", Badge = "L" },
            },
            UsePhysicalKeyboardInput = false,
            UseNativeKeyboardInput = false,
            OpenPalboxHotkey = "F7",
        }
    end
end

local real_getenv = os.getenv
local real_io_open = io.open
local real_os_execute = os.execute
os.getenv = function(name)
    if arg[2] == "persistence" and name == "LOCALAPPDATA" then
        return arg[3]
    end
    return nil
end
if arg[2] == "persistence" then
    os.execute = nil
    local fixtures = {
        ["PalboxTeams_CustomGroups.tsv"] = table.concat({
            "PALBOX_TEAMS_CUSTOM_GROUPS_V1",
            "D\tbreeding",
            "G\tlegacy_custom\tLegacy Custom\tLC\t1",
            "P\traid_team\t1\t0\t0\t0",
            "P\tlegacy_custom\t0\t1\t0\t0",
            "",
        }, "\n"),
        ["PalboxTeams_v030_Data.tsv"] = table.concat({
            "PALBOX_TEAMS_DATA_V1",
            "M\tstable-pal-id\traid_team\tTest Pal\t50",
            "M\tstable-pal-id\tlegacy_custom\tTest Pal\t50",
            "",
        }, "\n"),
    }
    local function fake_reader(content)
        local lines = {}
        for line in tostring(content):gmatch("([^\n]*)\n") do
            lines[#lines + 1] = line
        end
        local index = 1
        return {
            read = function(_, pattern)
                if pattern == "*l" then
                    local line = lines[index]
                    index = index + 1
                    return line
                end
                if pattern == "*a" then return content end
                return nil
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
        local normalized = tostring(path):gsub("\\", "/")
        if mode == "wb" and normalized:match("/%.write_test%.tmp$") then
            return {
                write = function() end,
                close = function() end,
            }
        end
        if mode == "rb" then
            for name, content in pairs(fixtures) do
                if normalized:sub(-#name) == name then
                    return fake_reader(content)
                end
            end
        end
        return nil
    end
end

Key = {
    F7 = "F7",
}

RegisterHook = function()
    return 1, 2
end

RegisterKeyBind = function()
    return true
end

NotifyOnNewObject = function()
    return true
end

LoopAsync = function()
    return true
end

ExecuteInGameThread = function(callback)
    return callback()
end

StaticFindObject = function()
    return nil
end

FindObject = function()
    return nil
end

FindFirstOf = function()
    return nil
end

FindAllOf = function()
    return {}
end

LoadAsset = function()
    return nil
end

FText = function(value)
    return value
end

FName = function(value)
    return value
end

FVector2D = function(x, y)
    return { X = x, Y = y }
end

dofile(project_root .. "/Scripts/main.lua")

assert(PalboxTeamsAPI ~= nil, "PalboxTeamsAPI was not published")
assert(PalboxTeamsAPI.Version == "1.3 EXPERIMENTAL", "unexpected API version")
assert(type(PalboxTeamsAPI.GetSelectedCount) == "function", "selection API is unavailable")
assert(type(PalboxTeamsAPI.GetPalProtectionStatus) == "function", "protection API is unavailable")
assert(type(PalboxTeamsAPI.FilterProtectedPalsFromAction) == "function", "filter API is unavailable")
assert(PalboxTeamsAPI.GetProtectionConfiguration().ProtectionOverrideKey == "LeftShift")
assert(PalboxTeamsAPI.GetProtectionConfiguration().ExternalBadgeMode == "PrimaryPlusCount")
local manager = assert(
    PalboxTeams_CustomGroupManager,
    "custom group manager was not published"
)
local loaded_config = require("config")
local visible_actions = manager.visible_menu_definitions({
    { label = "Select Group", action = { kind = "select_group" } },
    { label = "Unavailable", enabled = false },
    { label = "", action = { kind = "blank" } },
    { label = "Back", action = { kind = "back" } },
})
assert(#visible_actions == 2, "disabled or blank action rows remained visible")
assert(visible_actions[1].label == "Select Group")
assert(visible_actions[2].label == "Back")
assert(#manager.build_paging_definitions("sort", 1, 1) == 0)
assert(#manager.build_paging_definitions("sort", 1, 3) == 1)
assert(#manager.build_paging_definitions("sort", 2, 3) == 2)
assert(#manager.build_paging_definitions("sort", 3, 3) == 1)
local sample_groups = {}
for index = 1, 17 do
    sample_groups[index] = {
        Id = "group_" .. tostring(index),
        Name = "Readable Group " .. tostring(index),
        Badge = "G",
    }
end
loaded_config.GroupMenuColumnMode = "Auto"
local auto_metrics = manager.calculate_group_menu_metrics(sample_groups, 5)
assert(auto_metrics.columns == 2, "Auto did not choose a safe two-column layout")
loaded_config.GroupMenuColumnMode = "SingleColumn"
local single_metrics = manager.calculate_group_menu_metrics(sample_groups, 5)
assert(single_metrics.columns == 1, "SingleColumn was not honored")
loaded_config.GroupMenuColumnMode = "TwoColumns"
local two_metrics = manager.calculate_group_menu_metrics(sample_groups, 5)
assert(two_metrics.columns == 2, "TwoColumns was not honored")
sample_groups[1].Name = string.rep("Localized", 8)
loaded_config.GroupMenuColumnMode = "Auto"
local localized_metrics = manager.calculate_group_menu_metrics(sample_groups, 5)
assert(localized_metrics.columns == 1, "long-name Auto fallback did not use one column")
assert(auto_metrics.x >= 0 and auto_metrics.x + auto_metrics.width <= 620)
assert(auto_metrics.visible_rows <= 9)
assert(manager.calculate_group_menu_metrics({}, 0).visible_rows == 0)
assert(manager.calculate_group_menu_metrics({}, 0).footer_rows == 0)
assert(manager.normalize_action_type("condensation") == "Condensing")
assert(manager.normalize_action_type("dismantling") == "Butchering")
assert(manager.normalize_action_type("delete") == "Releasing")
assert(manager.normalize_action_type("unknown") == nil)
local protection_sample = {}
manager.normalize_group_protection(protection_sample, false)
assert(protection_sample.ProtectFromCondensing == false)
assert(protection_sample.ProtectFromSelling == false)
assert(protection_sample.ProtectFromButchering == false)
assert(protection_sample.ProtectFromReleasing == false)
protection_sample.ProtectFromSelling = true
assert(manager.group_has_any_protection(protection_sample) == true)
local filtered, blocked, protecting_names, override_used, invalid =
    manager.filter_protected_pals_from_action(
        { "stable-id", {}, { id = "second-stable-id" } },
        "Selling"
    )
assert(#filtered == 2)
assert(blocked == 0)
assert(#protecting_names == 0)
assert(override_used == false)
assert(invalid == 1)
local missing_status = PalboxTeamsAPI.GetPalProtectionStatus("missing-id", "Selling")
assert(missing_status.IsProtected == false)
assert(missing_status.ActionType == "Selling")
assert(#missing_status.ProtectingGroupNames == 0)
if arg[2] == "old-config" then
    assert(manager.config_number("GroupMenuRowHeight", 38, 34, 42) == 38)
    assert(manager.group_menu_column_mode() == "Auto")
    assert(manager.config_boolean("SelectGroupReplacesCurrentSelection", true) == true)
    assert(#loaded_config.Groups == 1)
    assert(loaded_config.Groups[1].ProtectFromCondensing == false)
    assert(loaded_config.Groups[1].ProtectFromSelling == false)
    assert(loaded_config.Groups[1].ProtectFromButchering == false)
    assert(loaded_config.Groups[1].ProtectFromReleasing == false)
elseif arg[2] == "persistence" then
    assert(#loaded_config.Groups == 5, "deleted default/custom migration count is wrong")
    local condensing = PalboxTeamsAPI.GetPalProtectionStatus("stable-pal-id", "Condensing")
    assert(condensing.IsProtected == true)
    assert(condensing.PrimaryProtectingGroup == "Raid Team")
    local selling = PalboxTeamsAPI.GetPalProtectionStatus("stable-pal-id", "Selling")
    assert(selling.IsProtected == true)
    assert(selling.PrimaryProtectingGroup == "Legacy Custom")
    local butchering = PalboxTeamsAPI.GetPalProtectionStatus("stable-pal-id", "Butchering")
    assert(butchering.IsProtected == false)
    local allowed, protected_count, group_names, used_override, invalid_entries =
        PalboxTeamsAPI.FilterProtectedPalsFromAction(
            { "stable-pal-id", "unprotected-pal-id", {} },
            "Selling",
            { Notify = false }
        )
    assert(#allowed == 1)
    assert(allowed[1] == "unprotected-pal-id")
    assert(protected_count == 1)
    assert(#group_names == 1 and group_names[1] == "Legacy Custom")
    assert(used_override == false)
    assert(invalid_entries == 1)
    assert(PalboxTeamsAPI.GetExternalBadgeText("stable-pal-id") == "R +1")
end

os.getenv = real_getenv
io.open = real_io_open
os.execute = real_os_execute
print("smoke-ok " .. project_root)
