-- Palbox Command Center v1.3 EXPERIMENTAL
-- Persistent user-created Pal groups for Palworld.
--
-- Built from the tested v0.3.0 custom-group branch while preserving the
-- user-confirmed v0.2.22 idle-safe selection, sorting and F7 architecture.
-- The stable CTRL selection, badges, Add to Group, cleanup and F7 behavior remain.
-- Group View is replaced by a separate Sort Groups popup. Fast mode uses only
-- the minimum swaps needed to put the selected group at the front.

local Config = require("config")

local MOD_NAME = "PalboxTeams"
local VERSION = "1.3 EXPERIMENTAL"
local TAG = "[PalboxTeams]"
local DATA_VERSION = "PALBOX_TEAMS_DATA_V1"
local CUSTOM_GROUPS_VERSION = "PALBOX_TEAMS_CUSTOM_GROUPS_V1"
local SELECT_SLOT_FUNCTION = "/Script/Pal.PalUIPalBoxBase:SelectCharacterSlot"
local BOX_LEFT_CLICK_FUNCTION =
    "/Game/Pal/Blueprint/UI/UserInterface/Common/" ..
    "WBP_BoxPalList.WBP_BoxPalList_C:" ..
    "BndEvt__WBP_BoxPalList_WBP_BoxPalListBase_" ..
    "K2Node_ComponentBoundEvent_5_OnLeftClickedSlot__DelegateSignature"
local HUD_DRAW_FUNCTION =
    "/Game/Pal/Blueprint/UI/BP_PalHUD_InGame." ..
    "BP_PalHUD_InGame_C:ReceiveDrawHUD"
local PALBOX_CLASS_PATH =
    "/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/PalBox/" ..
    "WBP_IngameMenu_PalBox.WBP_IngameMenu_PalBox_C"
local PALBOX_CLASS_SHORT = "WBP_IngameMenu_PalBox_C"
local COMMON_BUTTON_CLASS_PATH =
    "/Game/Pal/Blueprint/UI/UserInterface/Common/" ..
    "WBP_CommonButton_1.WBP_CommonButton_1_C"
local COMMON_BUTTON_CLICK_FUNCTION =
    COMMON_BUTTON_CLASS_PATH .. ":" ..
    "BndEvt__WBP_CommonButton_WBP_PalInvisibleButton_" ..
    "K2Node_ComponentBoundEvent_3_CommonButtonBaseClicked__DelegateSignature"
local PAL_TEXT_CLASS_PATH =
    "/Game/Pal/Blueprint/UI/PalTextBlock/" ..
    "BP_PalTextBlock.BP_PalTextBlock_C"
local BOX_LIST_CLICK_FUNCTION =
    "/Game/Pal/Blueprint/UI/UserInterface/Common/" ..
    "WBP_BoxPalList.WBP_BoxPalList_C:" ..
    "BndEvt__WBP_BoxPalList_WBP_BoxPalListBase_" ..
    "K2Node_ComponentBoundEvent_5_OnLeftClickedSlot__DelegateSignature"
local PALBOX_CONSTRUCT_FUNCTION = PALBOX_CLASS_PATH .. ":Construct"
local BOX_LIST_CONSTRUCT_FUNCTION =
    "/Game/Pal/Blueprint/UI/UserInterface/Common/" ..
    "WBP_BoxPalList.WBP_BoxPalList_C:Construct"
local PALBOX_DESTRUCT_FUNCTION = PALBOX_CLASS_PATH .. ":Destruct"
local PALBOX_SLOT_CREATED_FUNCTION = PALBOX_CLASS_PATH .. ":" ..
    "BndEvt__WBP_IngameMenu_PalBox_WBP_BoxPalList_" ..
    "K2Node_ComponentBoundEvent_1_OnCreatedNewSlot__DelegateSignature"
local PALBOX_SLOT_UPDATED_FUNCTION =
    "/Game/Pal/Blueprint/UI/UserInterface/Common/" ..
    "WBP_BoxPalListBase.WBP_BoxPalListBase_C:" ..
    "BndEvt__WBP_BoxPalListBase_WBP_BoxPalScrollList_" ..
    "K2Node_ComponentBoundEvent_8_OnUpdateSlot__DelegateSignature"
local PALBOX_OPEN_FUNCTION = PALBOX_CLASS_PATH .. ":AnmEvent_Open"
local PALBOX_CLOSE_FUNCTION = PALBOX_CLASS_PATH .. ":AnmEvent_Close"
local PALBOX_RETURN_CLICK_FUNCTION = PALBOX_CLASS_PATH .. ":" ..
    "BndEvt__WBP_IngameMenu_PalBox_WBP_CommonButton_Return_" ..
    "K2Node_ComponentBoundEvent_2_OnClicked__DelegateSignature"
local PAL_UTILITY_PATH = "/Script/Pal.Default__PalUtility"
local PALBOX_PARAMETER_CLASS_PATH = "/Script/Pal.PalHUDDispatchParameter_PalBox"
local PAL_STORAGE_WIDGET_ASSET_PATH =
    "/Game/Pal/Blueprint/UI/PalStorage/WBP_PalStorageMenu"
local PAL_STORAGE_WIDGET_CLASS_PATH =
    "/Game/Pal/Blueprint/UI/PalStorage/WBP_PalStorageMenu.WBP_PalStorageMenu_C"
local PAL_STORAGE_RESET_CANCEL_FUNCTION =
    PAL_STORAGE_WIDGET_CLASS_PATH .. ":ResetCancelAction"
local PAL_EDITABLE_TEXT_BOX_CLASS_PATH = "/Script/Pal.PalEditableTextBox"
local PAL_EDITABLE_STYLE_ASSET_PATH =
    "/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Technology/" ..
    "WBP_MainMenu_Technology_00"
local PAL_EDITABLE_STYLE_CLASS_PATH = PAL_EDITABLE_STYLE_ASSET_PATH ..
    ".WBP_MainMenu_Technology_00_C"
local PAL_EDITABLE_STYLE_OBJECT_PATH = PAL_EDITABLE_STYLE_ASSET_PATH ..
    ".WBP_MainMenu_Technology_00"
local PAL_EDITABLE_STYLE_TEMPLATE_PATH = PAL_EDITABLE_STYLE_CLASS_PATH ..
    ":WidgetTree.PalEditableTextBox_Search"

_G.PalboxTeams_Retained = _G.PalboxTeams_Retained or {}
local Retained = _G.PalboxTeams_Retained

local Memberships = {}
local Metadata = {}
local Selected = nil
local DataPath = nil
_G.PalboxTeams_CustomGroupManager = _G.PalboxTeams_CustomGroupManager or {}
local CG = _G.PalboxTeams_CustomGroupManager
CG.path = nil
CG.groups = {}
CG.default_groups = {}
CG.default_group_ids = {}
CG.deleted_default_ids = {}
local NotificationLines = nil
local NotificationExpiry = 0
local ProtectionNotificationTimes = {}
local HudHookRegistered = false
local DrawErrorReported = false
local FontObject = nil
local MathLibrary = nil
local ColorCache = {}

local MultiSelected = {}
local MultiSelectionOrder = {}
local LastSelectionEvent = { id = nil, ctrl = false, time = -100.0 }
local NativeSelectionState = {
    ctrl = false,
    cancel_lift = false,
}
local UIUtility = nil
local WidgetBlueprintLibrary = nil
local CommonButtonClass = nil
local PalTextClass = nil
local NativeTextClass = nil
local EditableTextBoxClass = nil
local KismetTextLibrary = nil
local KismetStringLibrary = nil
local UiHooksRegistered = false
local UiNotifyRegistered = false
local UiLoopStarted = false
local ResolverFailureLogAt = {}
local PalUtility = nil
local CharacterDatabase = nil

_G.PalboxTeams_RemoteOpenState = _G.PalboxTeams_RemoteOpenState or {
    in_progress = false,
    cooldown_until = 0.0,
    sequence = 0,
}
local RemoteOpenState = _G.PalboxTeams_RemoteOpenState
-- Normalize state left by older editions. v0.2.20 uses a clock deadline and
-- never schedules a delayed Lua callback for the F7 cooldown.
RemoteOpenState.in_progress = false
RemoteOpenState.cooldown = nil
RemoteOpenState.cooldown_until = tonumber(RemoteOpenState.cooldown_until) or 0.0

local Ui = {
    palbox = nil,
    canvas = nil,
    box_list = nil,
    box_base = nil,
    box_list_slot = nil,
    groups_button = nil,
    assign_button = nil,
    popup_parent = nil,
    popup_buttons = {},
    popup_button_keys = {},
    popup_pages = {},
    popup_member_counts = {},
    popup_mode = nil,
    button_actions = {},
    button_state = {},
    badge_widgets = {},
    injected_key = nil,
    popup_total_buttons = 0,
    was_visible = false,
    refresh_requested = false,
    pending_palbox = nil,
    scan_requested = false,
    initial_discovery_done = false,
    active_group_id = nil,
}

CG.editor = {
    active = false,
    mode = nil,
    group_id = nil,
    text = "",
    assign_selected = false,
    preview_button = nil,
    input_widget = nil,
    focus_requested = false,
    inline_input = false,
}
CG.editor_cancel = CG.editor_cancel or {}
CG.editor_cancel.active = false
CG.editor_cancel.storage_menu = nil
CG.editor_cancel.storage_key = nil
CG.editor_cancel.suppress_reclear = false
CG.editor_cancel.hook_registered = false
CG.native = CG.native or {}
CG.native.active = false
CG.native.mode = nil
CG.native.group_id = nil
CG.native.initial_text = ""
CG.native.assign_selected = false
CG.native.selected_records = nil
CG.native.parameter_key = nil
CG.native.widget_key = nil
CG.native.commit_started = false
CG.native.committed = false
CG.native.widget_asset_path =
    "/Game/Pal/Blueprint/UI/UserInterface/InGame/Signboard/" ..
    "WBP_Ingame_Signboard_TextInput"
CG.native.widget_class_path = CG.native.widget_asset_path ..
    ".WBP_Ingame_Signboard_TextInput_C"
CG.native.parameter_class_path = "/Script/Pal.PalHUDDispatchParameter_Signboard"
CG.native.setup_function = CG.native.widget_class_path .. ":OnSetup"
CG.native.closed_function = CG.native.widget_class_path .. ":OnClosed"
CG.native.confirm_function = CG.native.widget_class_path .. ":" ..
    "BndEvt__WBP_CharaCre_PlayerNameEdit_WBP_CommonButton_" ..
    "K2Node_ComponentBoundEvent_2_OnClicked__DelegateSignature"
CG.native.close_function = CG.native.widget_class_path .. ":" ..
    "BndEvt__WBP_Ingame_Signboard_TextInput_WBP_Menu_btn_" ..
    "K2Node_ComponentBoundEvent_1_OnButtonClicked__DelegateSignature"

local function log(message)
    print(string.format("%s %s\n", TAG, tostring(message)))
end

local function debug_log(message)
    if Config.Debug == true then log("DEBUG: " .. tostring(message)) end
end

local function safe_call(default_value, callback)
    local ok, result = pcall(callback)
    if ok and result ~= nil then return result end
    return default_value
end

local function unwrap(value)
    if value == nil then return nil end
    local ok, result = pcall(function() return value:get() end)
    if ok and result ~= nil then return result end
    return value
end

local function valid(object)
    object = unwrap(object)
    if object == nil then return false end
    local ok, result = pcall(function() return object:IsValid() end)
    return ok and result == true
end

local function to_number(value, fallback)
    value = unwrap(value)
    local direct = tonumber(value)
    if direct ~= nil then return direct end
    if type(value) == "table" then
        direct = tonumber(value.Value or value.value or value[1])
        if direct ~= nil then return direct end
    end
    return fallback
end

CG.config_number = function(name, fallback, minimum, maximum)
    local value = tonumber(Config[name])
    if value == nil then value = fallback end
    if minimum ~= nil then value = math.max(minimum, value) end
    if maximum ~= nil then value = math.min(maximum, value) end
    return value
end

CG.config_boolean = function(name, fallback)
    local value = Config[name]
    if type(value) ~= "boolean" then return fallback end
    return value
end

CG.protection_actions = {
    {
        key = "Condensing",
        field = "ProtectFromCondensing",
        label = "Condensing",
    },
    {
        key = "Selling",
        field = "ProtectFromSelling",
        label = "Selling",
    },
    {
        key = "Butchering",
        field = "ProtectFromButchering",
        label = "Butchering / Disassembly",
    },
    {
        key = "Releasing",
        field = "ProtectFromReleasing",
        label = "Releasing / Deleting",
    },
}

CG.normalize_action_type = function(value)
    local normalized = tostring(value or ""):lower():gsub("[^%a]", "")
    local aliases = {
        condense = "Condensing",
        condenser = "Condensing",
        condensing = "Condensing",
        condensation = "Condensing",
        sell = "Selling",
        selling = "Selling",
        sale = "Selling",
        butcher = "Butchering",
        butchering = "Butchering",
        disassemble = "Butchering",
        disassembly = "Butchering",
        dismantle = "Butchering",
        dismantling = "Butchering",
        release = "Releasing",
        releasing = "Releasing",
        delete = "Releasing",
        deleting = "Releasing",
        discard = "Releasing",
    }
    return aliases[normalized]
end

CG.protection_field_for_action = function(value)
    local action_type = CG.normalize_action_type(value)
    if action_type == nil then return nil, nil end
    for _, definition in ipairs(CG.protection_actions) do
        if definition.key == action_type then
            return definition.field, definition
        end
    end
    return nil, nil
end

CG.normalize_group_protection = function(group, reset)
    if type(group) ~= "table" then return group end
    for _, definition in ipairs(CG.protection_actions) do
        if reset == true or type(group[definition.field]) ~= "boolean" then
            group[definition.field] = false
        end
    end
    return group
end

CG.group_has_any_protection = function(group)
    if type(group) ~= "table" then return false end
    for _, definition in ipairs(CG.protection_actions) do
        if group[definition.field] == true then return true end
    end
    return false
end

CG.external_badge_mode = function()
    local value = tostring(Config.ExternalBadgeMode or "PrimaryPlusCount")
    local normalized = value:lower()
    if normalized == "primaryonly" then return "PrimaryOnly" end
    if normalized == "uptotwo" then return "UpToTwo" end
    if normalized == "hidden" then return "Hidden" end
    return "PrimaryPlusCount"
end

CG.protection_override_key = function()
    local normalized = tostring(
        Config.ProtectionOverrideKey or "LeftShift"
    ):lower():gsub("[^%a]", "")
    if normalized == "leftshift" or normalized == "lshift" then
        return "LeftShift"
    end
    return "LeftShift"
end

CG.group_menu_column_mode = function()
    local value = tostring(Config.GroupMenuColumnMode or "Auto")
    local normalized = value:lower()
    if normalized == "singlecolumn" then return "SingleColumn" end
    if normalized == "twocolumns" then return "TwoColumns" end
    return "Auto"
end

local function value_to_string(value, fallback)
    if value == nil then return fallback or "" end
    value = unwrap(value)
    local ok, result = pcall(function() return value:ToString() end)
    if ok and result ~= nil then return tostring(result) end
    local text = tostring(value)
    if text == "nil" then return fallback or "" end
    return text
end

local function guid_key(guid)
    guid = unwrap(guid)
    if guid == nil then return nil end
    local a = to_number(safe_call(nil, function() return guid.A end), nil)
    local b = to_number(safe_call(nil, function() return guid.B end), nil)
    local c = to_number(safe_call(nil, function() return guid.C end), nil)
    local d = to_number(safe_call(nil, function() return guid.D end), nil)
    if a == nil or b == nil or c == nil or d == nil then return nil end
    return string.format("%d-%d-%d-%d", a, b, c, d)
end

local function individual_id_key(handle)
    handle = unwrap(handle)
    if not valid(handle) then return nil end
    local individual_id = safe_call(nil, function()
        return handle:GetIndividualID()
    end)
    if individual_id == nil then return nil end

    local player_uid = guid_key(safe_call(nil, function()
        return individual_id.PlayerUId
    end))
    local instance_uid = guid_key(safe_call(nil, function()
        return individual_id.InstanceId
    end))
    if player_uid == nil or instance_uid == nil then return nil end
    return player_uid .. "|" .. instance_uid
end

local function get_handle_from_slot(slot)
    slot = unwrap(slot)
    if not valid(slot) then return nil end
    local handle = safe_call(nil, function() return slot:GetHandle() end)
    if valid(handle) then return handle end
    handle = safe_call(nil, function() return slot.Handle end)
    if valid(handle) then return handle end
    return nil
end

local function get_parameter(handle)
    handle = unwrap(handle)
    if not valid(handle) then return nil end
    local parameter = safe_call(nil, function()
        return handle:TryGetIndividualParameter()
    end)
    if valid(parameter) then return parameter end
    return nil
end

local function build_selected_record(slot)
    slot = unwrap(slot)
    local handle = get_handle_from_slot(slot)
    if not valid(handle) then return nil end
    local id = individual_id_key(handle)
    if id == nil then return nil end

    local parameter = get_parameter(handle)
    local species = "Unknown Pal"
    local level = 0
    if valid(parameter) then
        species = value_to_string(safe_call(nil, function()
            return parameter:GetCharacterID()
        end), "Unknown Pal")
        level = math.floor(to_number(safe_call(0, function()
            return parameter:GetLevel()
        end), 0) or 0)
    end

    local slot_index = math.floor(to_number(safe_call(-1, function()
        return slot:GetSlotIndex()
    end), -1) or -1)

    return {
        id = id,
        slot = slot,
        handle = handle,
        parameter = parameter,
        species = species,
        level = level,
        slot_index = slot_index,
    }
end

local function path_directory(path)
    if type(path) ~= "string" then return nil end
    return path:match("^(.*)[/\\][^/\\]+$")
end

local function find_mod_directory()
    local ok, result = pcall(function()
        if debug == nil or debug.getinfo == nil then return nil end
        local info = debug.getinfo(find_mod_directory, "S")
        local source = info ~= nil and info.source or nil
        if type(source) ~= "string" or source == "" then return nil end
        if string.sub(source, 1, 1) == "@" then source = string.sub(source, 2) end
        local scripts = path_directory(source)
        if scripts == nil then return nil end
        local leaf = scripts:match("([^/\\]+)$")
        if leaf ~= nil and string.lower(leaf) == "scripts" then
            return path_directory(scripts)
        end
        return scripts
    end)
    if ok then return result end
    return nil
end

local function ensure_data_path()
    if DataPath ~= nil then return DataPath end
    local filename = tostring(Config.DataFileName or "PalboxTeams_Data.tsv")

    local local_app_data = nil
    if os ~= nil and os.getenv ~= nil then
        local_app_data = os.getenv("LOCALAPPDATA")
    end
    if type(local_app_data) == "string" and local_app_data ~= "" then
        local folder = local_app_data .. "\\Pal\\Saved\\PalboxTeams"
        if os ~= nil and os.execute ~= nil then
            pcall(function()
                os.execute('if not exist "' .. folder .. '" mkdir "' ..
                    folder .. '" >nul 2>&1')
            end)
        end
        if io ~= nil and io.open ~= nil then
            local probe_path = folder .. "\\.write_test.tmp"
            local probe = io.open(probe_path, "wb")
            if probe ~= nil then
                probe:close()
                if os.remove ~= nil then pcall(os.remove, probe_path) end
                DataPath = folder .. "\\" .. filename
                return DataPath
            end
        end
    end

    local mod_directory = find_mod_directory()
    if mod_directory == nil then return nil end
    local separator = string.find(mod_directory, "\\", 1, true) and "\\" or "/"
    DataPath = mod_directory .. separator .. filename
    return DataPath
end

local function encode_field(value)
    local text = tostring(value or "")
    text = text:gsub("%%", "%%25")
    text = text:gsub("\t", "%%09")
    text = text:gsub("\r", "%%0D")
    text = text:gsub("\n", "%%0A")
    return text
end

local function decode_field(value)
    local text = tostring(value or "")
    text = text:gsub("%%09", "\t")
    text = text:gsub("%%0D", "\r")
    text = text:gsub("%%0A", "\n")
    text = text:gsub("%%25", "%%")
    return text
end

local function sorted_keys(map)
    local keys = {}
    for key, _ in pairs(map or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function save_data()
    local path = ensure_data_path()
    if path == nil or io == nil or io.open == nil then
        log("Unable to save group data: no writable data path")
        return false
    end

    local temporary = path .. ".tmp"
    local file, error_message = io.open(temporary, "wb")
    if file == nil then
        log("Unable to create group data file: " .. tostring(error_message))
        return false
    end

    file:write(DATA_VERSION, "\n")
    for _, pal_id in ipairs(sorted_keys(Memberships)) do
        local groups = Memberships[pal_id] or {}
        local meta = Metadata[pal_id] or {}
        for _, group_id in ipairs(sorted_keys(groups)) do
            if groups[group_id] == true then
                file:write(
                    "M\t", encode_field(pal_id),
                    "\t", encode_field(group_id),
                    "\t", encode_field(meta.species or "Unknown Pal"),
                    "\t", tostring(math.floor(tonumber(meta.level) or 0)),
                    "\n"
                )
            end
        end
    end
    file:close()

    if os ~= nil and os.remove ~= nil then pcall(os.remove, path .. ".bak") end
    if os ~= nil and os.rename ~= nil then
        pcall(os.rename, path, path .. ".bak")
        if os.remove ~= nil then pcall(os.remove, path) end
        local renamed = safe_call(false, function()
            return os.rename(temporary, path)
        end)
        if renamed then return true end
    end

    local source = io.open(temporary, "rb")
    local target = io.open(path, "wb")
    if source ~= nil and target ~= nil then
        target:write(source:read("*a") or "")
        source:close()
        target:close()
        if os ~= nil and os.remove ~= nil then pcall(os.remove, temporary) end
        return true
    end
    if source ~= nil then source:close() end
    if target ~= nil then target:close() end
    log("Unable to finalize group data file")
    return false
end


CG.sibling_data_path = function(filename)
    local current = ensure_data_path()
    if current == nil then return nil end
    local directory = current:match("^(.*[\\/])")
    if directory ~= nil then return directory .. tostring(filename) end
    return tostring(filename)
end

CG.ensure_custom_groups_path = function()
    if CG.path ~= nil then return CG.path end
    CG.path = CG.sibling_data_path(
        Config.CustomGroupsFileName or "PalboxTeams_CustomGroups.tsv"
    )
    return CG.path
end

CG.normalize_group_name = function(value)
    local text = tostring(value or "")
    text = text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    local maximum = math.max(3, math.floor(tonumber(Config.CustomGroupMaxNameLength) or 20))
    if #text > maximum then text = text:sub(1, maximum) end
    return text
end

CG.display_group_name = function(value)
    local text = CG.normalize_group_name(value):lower()
    text = text:gsub("(%a)([%w]*)", function(first, rest)
        return first:upper() .. rest
    end)
    return text
end

CG.badge_from_group_name = function(value)
    local initials = {}
    for word in tostring(value or ""):gmatch("[%w]+") do
        initials[#initials + 1] = word:sub(1, 1):upper()
        if #initials >= 2 then break end
    end
    if #initials == 0 then return "G" end
    return table.concat(initials)
end

CG.rebuild_visible_groups = function()
    local visible_groups = {}
    for _, group in ipairs(CG.default_groups or {}) do
        if CG.deleted_default_ids[tostring(group.Id)] ~= true then
            visible_groups[#visible_groups + 1] = group
        end
    end
    for _, group in ipairs(CG.groups or {}) do
        visible_groups[#visible_groups + 1] = group
    end
    Config.Groups = visible_groups
end

CG.deleted_default_count = function()
    local count = 0
    for _, deleted in pairs(CG.deleted_default_ids or {}) do
        if deleted == true then count = count + 1 end
    end
    return count
end

CG.group_name_exists = function(name, excluded_id)
    local wanted = tostring(name or ""):lower()
    for _, group in ipairs(Config.Groups or {}) do
        if tostring(group.Id) ~= tostring(excluded_id or "")
            and tostring(group.Name or ""):lower() == wanted then
            return true
        end
    end
    -- Deleted defaults remain reserved so restoring them cannot create a
    -- duplicate name alongside a custom group.
    for _, group in ipairs(CG.default_groups or {}) do
        if tostring(group.Id) ~= tostring(excluded_id or "")
            and tostring(group.Name or ""):lower() == wanted then
            return true
        end
    end
    return false
end

CG.unique_custom_group_id = function(name)
    local base = tostring(name or ""):lower()
    base = base:gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
    if base == "" then base = "custom_group" end
    local candidate = base
    local suffix = 2
    local function exists(group_id)
        if CG.default_group_ids[tostring(group_id)] == true then return true end
        for _, group in ipairs(Config.Groups or {}) do
            if tostring(group.Id) == tostring(group_id) then return true end
        end
        return false
    end
    candidate = base
    suffix = 2
    while exists(candidate) do
        candidate = base .. "_" .. tostring(suffix)
        suffix = suffix + 1
    end
    return candidate
end

CG.save_custom_groups = function()
    local path = CG.ensure_custom_groups_path()
    if path == nil or io == nil or io.open == nil then
        log("Unable to save custom groups: no writable data path")
        return false
    end

    local temporary = path .. ".tmp"
    local file, error_message = io.open(temporary, "wb")
    if file == nil then
        log("Unable to create custom group file: " .. tostring(error_message))
        return false
    end

    file:write(CUSTOM_GROUPS_VERSION, "\n")
    for _, group in ipairs(CG.groups) do
        file:write(
            "G\t", encode_field(group.Id),
            "\t", encode_field(group.Name),
            "\t", encode_field(group.Badge),
            "\t", group.ProtectFromCondensation == false and "0" or "1",
            "\n"
        )
    end
    -- Optional P rows extend the existing V1 file without changing its header.
    -- v1.2.2 ignores unknown rows, so the file remains rollback-readable.
    for _, group in ipairs(Config.Groups or {}) do
        CG.normalize_group_protection(group, false)
        file:write(
            "P\t", encode_field(group.Id),
            "\t", group.ProtectFromCondensing == true and "1" or "0",
            "\t", group.ProtectFromSelling == true and "1" or "0",
            "\t", group.ProtectFromButchering == true and "1" or "0",
            "\t", group.ProtectFromReleasing == true and "1" or "0",
            "\n"
        )
    end
    -- Optional D rows are backward-compatible with v0.3.6: its loader ignores
    -- unrecognized rows, while memberships remain in their original file.
    for _, group_id in ipairs(sorted_keys(CG.deleted_default_ids)) do
        if CG.deleted_default_ids[group_id] == true then
            file:write("D\t", encode_field(group_id), "\n")
        end
    end
    file:close()

    if os ~= nil and os.remove ~= nil then pcall(os.remove, path .. ".bak") end
    if os ~= nil and os.rename ~= nil then
        pcall(os.rename, path, path .. ".bak")
        if os.remove ~= nil then pcall(os.remove, path) end
        local renamed = safe_call(false, function() return os.rename(temporary, path) end)
        if renamed then return true end
    end

    local source = io.open(temporary, "rb")
    local target = io.open(path, "wb")
    if source ~= nil and target ~= nil then
        target:write(source:read("*a") or "")
        source:close()
        target:close()
        if os ~= nil and os.remove ~= nil then pcall(os.remove, temporary) end
        return true
    end
    if source ~= nil then source:close() end
    if target ~= nil then target:close() end
    log("Unable to finalize custom group file")
    return false
end

CG.load_custom_groups = function()
    CG.groups = {}
    CG.default_groups = {}
    CG.default_group_ids = {}
    CG.deleted_default_ids = {}
    for _, group in ipairs(Config.Groups or {}) do
        if group.UserCreated ~= true then
            CG.normalize_group_protection(group, false)
            CG.default_groups[#CG.default_groups + 1] = group
            CG.default_group_ids[tostring(group.Id)] = true
        end
    end
    Config.Groups = {}

    local path = CG.ensure_custom_groups_path()
    if path == nil or io == nil or io.open == nil then
        CG.rebuild_visible_groups()
        log("Custom group storage is unavailable; in-game groups will be session-only")
        return false
    end

    local file = io.open(path, "rb")
    if file == nil then
        CG.rebuild_visible_groups()
        return true
    end
    local header = file:read("*l")
    if header ~= CUSTOM_GROUPS_VERSION then
        file:close()
        CG.rebuild_visible_groups()
        log("Custom group file has an unsupported format: " .. tostring(header))
        return false
    end

    local rows = {}
    for line in file:lines() do rows[#rows + 1] = line end
    file:close()

    for _, line in ipairs(rows) do
        local encoded_id = line:match("^D\t([^\t]+)$")
        if encoded_id ~= nil then
            local group_id = decode_field(encoded_id)
            if CG.default_group_ids[group_id] == true then
                CG.deleted_default_ids[group_id] = true
            end
        end
    end
    CG.rebuild_visible_groups()

    local loaded = 0
    local known_ids = {}
    for group_id, _ in pairs(CG.default_group_ids) do known_ids[group_id] = true end
    for _, line in ipairs(rows) do
        local encoded_id, encoded_name, encoded_badge, protected_text =
            line:match("^G\t([^\t]+)\t([^\t]+)\t([^\t]*)\t([^\t]*)$")
        if encoded_id ~= nil and encoded_name ~= nil then
            local group_id = decode_field(encoded_id)
            local group_name = CG.normalize_group_name(decode_field(encoded_name))
            local badge = decode_field(encoded_badge)
            if group_id ~= "" and group_name ~= "" and known_ids[group_id] ~= true then
                local group = {
                    Id = group_id,
                    Name = group_name,
                    Badge = badge ~= "" and badge or CG.badge_from_group_name(group_name),
                    -- Kept only so a rollback to v1.2.2 can still read the row.
                    ProtectFromCondensation = protected_text ~= "0",
                    ProtectFromCondensing = false,
                    ProtectFromSelling = false,
                    ProtectFromButchering = false,
                    ProtectFromReleasing = false,
                    UserCreated = true,
                }
                Config.Groups[#Config.Groups + 1] = group
                CG.groups[#CG.groups + 1] = group
                known_ids[group_id] = true
                loaded = loaded + 1
            end
        end
    end
    -- Protection rows are applied only after every visible default and custom
    -- group exists. Missing rows intentionally migrate as fully unprotected.
    for _, line in ipairs(rows) do
        local encoded_id, condensing, selling, butchering, releasing =
            line:match("^P\t([^\t]+)\t([01])\t([01])\t([01])\t([01])$")
        if encoded_id ~= nil then
            local group_id = decode_field(encoded_id)
            for _, group in ipairs(Config.Groups or {}) do
                if tostring(group.Id) == group_id then
                    group.ProtectFromCondensing = condensing == "1"
                    group.ProtectFromSelling = selling == "1"
                    group.ProtectFromButchering = butchering == "1"
                    group.ProtectFromReleasing = releasing == "1"
                    break
                end
            end
        end
    end
    if loaded > 0 then log(string.format("Loaded %d in-game custom group(s)", loaded)) end
    local deleted_count = CG.deleted_default_count()
    if deleted_count > 0 then
        log(string.format("Loaded %d deleted default group Id(s)", deleted_count))
    end
    return true
end

CG.create_custom_group = function(raw_name)
    local name = CG.display_group_name(raw_name)
    if name == "" then return nil, "Enter a group name first" end
    if CG.group_name_exists(name, nil) then return nil, "A group with that name already exists" end
    local maximum = math.max(1, math.floor(tonumber(Config.MaxCustomGroups) or 12))
    if #CG.groups >= maximum then
        return nil, "The maximum number of custom groups is " .. tostring(maximum)
    end

    local group = {
        Id = CG.unique_custom_group_id(name),
        Name = name,
        Badge = CG.badge_from_group_name(name),
        -- Legacy rollback field; v1.3 protection uses the four exact fields.
        ProtectFromCondensation = true,
        ProtectFromCondensing = false,
        ProtectFromSelling = false,
        ProtectFromButchering = false,
        ProtectFromReleasing = false,
        UserCreated = true,
    }
    Config.Groups[#Config.Groups + 1] = group
    CG.groups[#CG.groups + 1] = group
    if not CG.save_custom_groups() then
        table.remove(Config.Groups, #Config.Groups)
        table.remove(CG.groups, #CG.groups)
        return nil, "The custom group could not be saved"
    end
    return group, nil
end

CG.rename_custom_group = function(group_id, raw_name)
    local group = nil
    for _, candidate in ipairs(CG.groups) do
        if tostring(candidate.Id) == tostring(group_id) then group = candidate break end
    end
    if group == nil then return false, "Only in-game custom groups can be renamed" end
    local name = CG.display_group_name(raw_name)
    if name == "" then return false, "Enter a group name first" end
    if CG.group_name_exists(name, group.Id) then return false, "A group with that name already exists" end
    local old_name, old_badge = group.Name, group.Badge
    group.Name = name
    group.Badge = CG.badge_from_group_name(name)
    if not CG.save_custom_groups() then
        group.Name, group.Badge = old_name, old_badge
        return false, "The renamed group could not be saved"
    end
    return true, nil
end

CG.remove_group_memberships = function(group_id)
    local removed = 0
    group_id = tostring(group_id or "")
    local empty_pal_ids = {}
    for pal_id, groups in pairs(Memberships) do
        if groups[group_id] == true then removed = removed + 1 end
        groups[group_id] = nil
        local any = false
        for _, active in pairs(groups) do if active == true then any = true break end end
        if not any then empty_pal_ids[#empty_pal_ids + 1] = pal_id end
    end
    for _, pal_id in ipairs(empty_pal_ids) do Memberships[pal_id] = nil end
    return removed
end

CG.delete_custom_group = function(group_id)
    local custom_index, group = nil, nil
    for index, candidate in ipairs(CG.groups) do
        if tostring(candidate.Id) == tostring(group_id) then
            custom_index, group = index, candidate
            break
        end
    end
    if group == nil then return false, "Only in-game custom groups can be deleted" end

    for index = #(Config.Groups or {}), 1, -1 do
        if tostring(Config.Groups[index].Id) == tostring(group_id) then
            table.remove(Config.Groups, index)
            break
        end
    end
    table.remove(CG.groups, custom_index)

    local removed = CG.remove_group_memberships(group_id)
    CG.save_custom_groups()
    save_data()
    return true, tostring(group.Name or group.Id), "custom", removed
end

CG.delete_default_group = function(group_id)
    group_id = tostring(group_id or "")
    local group, group_index = nil, nil
    for index, candidate in ipairs(Config.Groups or {}) do
        if tostring(candidate.Id) == group_id and candidate.UserCreated ~= true then
            group, group_index = candidate, index
            break
        end
    end
    if group == nil then return false, "The default group is not available" end

    CG.deleted_default_ids[group_id] = true
    table.remove(Config.Groups, group_index)
    if not CG.save_custom_groups() then
        CG.deleted_default_ids[group_id] = nil
        table.insert(Config.Groups, group_index, group)
        return false, "The deleted default group state could not be saved"
    end

    local removed = CG.remove_group_memberships(group_id)
    if not save_data() then
        log("Deleted default group memberships could not be finalized on disk")
    end
    return true, tostring(group.Name or group.Id), "default", removed
end

CG.delete_group = function(group_id)
    for _, group in ipairs(CG.groups or {}) do
        if tostring(group.Id) == tostring(group_id or "") then
            return CG.delete_custom_group(group_id)
        end
    end
    return CG.delete_default_group(group_id)
end

CG.restore_deleted_default_groups = function()
    local count = CG.deleted_default_count()
    if count == 0 then return false, "No deleted default groups need restoring" end

    local previous = {}
    for group_id, deleted in pairs(CG.deleted_default_ids) do
        if deleted == true then previous[group_id] = true end
    end
    for _, group in ipairs(CG.default_groups or {}) do
        if previous[tostring(group.Id)] == true then
            CG.normalize_group_protection(group, true)
        end
    end
    CG.deleted_default_ids = {}
    CG.rebuild_visible_groups()
    if not CG.save_custom_groups() then
        CG.deleted_default_ids = previous
        CG.rebuild_visible_groups()
        return false, "The restored default group state could not be saved"
    end
    return true, count
end

local function load_data()
    Memberships = {}
    Metadata = {}
    local path = ensure_data_path()
    if path == nil or io == nil or io.open == nil then
        log("Persistent storage is unavailable; memberships will be session-only")
        return false
    end

    local file = io.open(path, "rb")
    local imported_legacy = false
    if file == nil and Config.LegacyDataFileName ~= nil then
        local legacy_path = CG.sibling_data_path(Config.LegacyDataFileName)
        if legacy_path ~= nil and legacy_path ~= path then
            file = io.open(legacy_path, "rb")
            imported_legacy = file ~= nil
        end
    end
    if file == nil then
        log("No existing group data was found; a new file will be created on first assignment")
        return true
    end

    local header = file:read("*l")
    if header ~= DATA_VERSION then
        file:close()
        log("Group data has an unsupported format and was not loaded: " .. tostring(header))
        return false
    end

    local allowed_groups = {}
    for _, group in ipairs(Config.Groups or {}) do
        allowed_groups[tostring(group.Id)] = true
    end

    local membership_count = 0
    local removed_count = 0
    for line in file:lines() do
        local encoded_pal, encoded_group, encoded_species, level_text =
            line:match("^M\t([^\t]+)\t([^\t]+)\t([^\t]*)\t([^\t]*)$")
        if encoded_pal ~= nil and encoded_group ~= nil then
            local pal_id = decode_field(encoded_pal)
            local group_id = decode_field(encoded_group)
            if allowed_groups[group_id] == true then
                Memberships[pal_id] = Memberships[pal_id] or {}
                Memberships[pal_id][group_id] = true
                Metadata[pal_id] = {
                    species = decode_field(encoded_species),
                    level = math.floor(tonumber(level_text) or 0),
                }
                membership_count = membership_count + 1
            else
                removed_count = removed_count + 1
            end
        end
    end
    file:close()
    log(string.format("Loaded %d saved group membership(s)", membership_count))
    if imported_legacy then
        save_data()
        log("Imported v0.2.22 memberships into the separate experimental v0.3 data file")
    end
    if removed_count > 0 then
        save_data()
        log(string.format(
            "Removed %d obsolete membership(s) for deleted group definitions",
            removed_count
        ))
    end
    debug_log("Data path: " .. path)
    return true
end

local function get_group_by_id(group_id)
    for index, group in ipairs(Config.Groups or {}) do
        if tostring(group.Id) == tostring(group_id) then return group, index end
    end
    return nil, nil
end

local function group_names_for_pal(pal_id)
    local names = {}
    local groups = Memberships[pal_id] or {}
    for _, group in ipairs(Config.Groups or {}) do
        if groups[tostring(group.Id)] == true then
            names[#names + 1] = tostring(group.Name or group.Id)
        end
    end
    return names
end

CG.get_pal_protection_status = function(pal_id, action_value)
    local action_type = CG.normalize_action_type(action_value)
    local status = {
        IsProtected = false,
        ActionType = action_type or tostring(action_value or ""),
        ProtectingGroupNames = {},
        PrimaryProtectingGroup = nil,
        ProtectionReason = nil,
    }
    if action_type == nil or type(pal_id) ~= "string" or pal_id == "" then
        return status
    end
    if not CG.config_boolean("EnableGroupProtection", true) then return status end

    local field = CG.protection_field_for_action(action_type)
    local memberships = Memberships[pal_id]
    if field == nil or type(memberships) ~= "table" then return status end

    for _, group in ipairs(Config.Groups or {}) do
        if group[field] == true
            and memberships[tostring(group.Id)] == true then
            local name = tostring(group.Name or group.Id)
            status.ProtectingGroupNames[#status.ProtectingGroupNames + 1] = name
            if status.PrimaryProtectingGroup == nil then
                status.PrimaryProtectingGroup = name
            end
        end
    end
    status.IsProtected = #status.ProtectingGroupNames > 0
    if status.IsProtected then
        status.ProtectionReason = string.format(
            "Protected from %s by %s",
            action_type,
            table.concat(status.ProtectingGroupNames, ", ")
        )
    end
    return status
end

CG.get_any_pal_protection = function(pal_id)
    local combined = {
        IsProtected = false,
        ActionTypes = {},
        ProtectingGroupNames = {},
        PrimaryProtectingGroup = nil,
    }
    local seen_groups = {}
    for _, definition in ipairs(CG.protection_actions) do
        local status = CG.get_pal_protection_status(pal_id, definition.key)
        if status.IsProtected then
            combined.IsProtected = true
            combined.ActionTypes[#combined.ActionTypes + 1] = definition.key
            for _, name in ipairs(status.ProtectingGroupNames) do
                if seen_groups[name] ~= true then
                    seen_groups[name] = true
                    combined.ProtectingGroupNames[#combined.ProtectingGroupNames + 1] = name
                    if combined.PrimaryProtectingGroup == nil then
                        combined.PrimaryProtectingGroup = name
                    end
                end
            end
        end
    end
    return combined
end

CG.filter_protected_pals_from_action = function(entries, action_value, options)
    local allowed = {}
    local blocked_count = 0
    local invalid_count = 0
    local protecting_group_names = {}
    local seen_groups = {}
    local override_requested = type(options) == "table"
        and options.OverrideRequested == true
    local confirmation_required =
        CG.config_boolean("RequireProtectionOverrideConfirmation", true)
    local override_confirmed = type(options) == "table"
        and options.OverrideConfirmed == true
    local allow_override = CG.config_boolean("EnableProtectionOverride", true)
        and override_requested
        and (not confirmation_required or override_confirmed)

    if type(entries) ~= "table" then
        return allowed, 0, protecting_group_names, false, 0
    end
    -- Snapshot the input first. Neither the caller's table nor memberships are
    -- modified while filtering.
    local snapshot = {}
    for index, entry in ipairs(entries) do snapshot[index] = entry end
    for _, entry in ipairs(snapshot) do
        local pal_id = nil
        if type(entry) == "string" then
            pal_id = entry
        elseif type(entry) == "table" and type(entry.id) == "string" then
            pal_id = entry.id
        end
        local status = CG.get_pal_protection_status(pal_id, action_value)
        if pal_id == nil or pal_id == "" then
            invalid_count = invalid_count + 1
        elseif status.IsProtected and not allow_override then
            blocked_count = blocked_count + 1
            for _, name in ipairs(status.ProtectingGroupNames) do
                if seen_groups[name] ~= true then
                    seen_groups[name] = true
                    protecting_group_names[#protecting_group_names + 1] = name
                end
            end
        else
            allowed[#allowed + 1] = entry
        end
    end
    if blocked_count > 0
        and (type(options) ~= "table" or options.Notify ~= false)
        and type(CG.notify_protection) == "function" then
        local secondary = nil
        if CG.config_boolean("ShowProtectionReason", true)
            and #protecting_group_names > 0 then
            secondary = "Protected by " .. table.concat(protecting_group_names, ", ")
        end
        if #allowed == 0 then
            CG.notify_protection("This action contains only protected Pals", secondary)
        else
            CG.notify_protection(string.format(
                "%d protected Pal%s removed from this action",
                blocked_count,
                blocked_count == 1 and " was" or "s were"
            ), secondary)
        end
    end
    return allowed, blocked_count, protecting_group_names, allow_override, invalid_count
end

local function set_notification(lines)
    NotificationLines = lines
    NotificationExpiry = os.clock() + (tonumber(Config.NotificationSeconds) or 4.0)
end

local function notify(primary, secondary)
    log(primary .. (secondary ~= nil and (" | " .. secondary) or ""))
    local lines = { tostring(primary) }
    if secondary ~= nil and tostring(secondary) ~= "" then
        lines[#lines + 1] = tostring(secondary)
    end
    set_notification(lines)
end

CG.notify_protection = function(primary, secondary)
    local message = tostring(primary or "")
    local now = os.clock()
    local previous = tonumber(ProtectionNotificationTimes[message]) or -1000
    local cooldown = math.max(
        0.25,
        tonumber(Config.ProtectionNotificationCooldownSeconds) or 2.0
    )
    if now - previous < cooldown then return false end
    ProtectionNotificationTimes[message] = now
    if CG.config_boolean("ShowProtectionNotifications", true) then
        notify(message, secondary)
    else
        log(message .. (secondary ~= nil and (" | " .. tostring(secondary)) or ""))
    end
    return true
end

CG.notify_group_action = function(primary, secondary)
    if CG.config_boolean("ShowGroupActionNotifications", true) then
        notify(primary, secondary)
    else
        log(primary .. (secondary ~= nil and (" | " .. secondary) or ""))
    end
end

local function selected_description()
    if Selected == nil then return "No Pal selected" end
    local description = tostring(Selected.species or "Unknown Pal")
    if (Selected.level or 0) > 0 then
        description = description .. " Lv." .. tostring(Selected.level)
    end
    return description
end

local function get_ui_utility()
    if valid(UIUtility) then return UIUtility end
    UIUtility = safe_call(nil, function()
        return StaticFindObject("/Script/Pal.Default__PalUIUtility")
    end)
    return UIUtility
end

local function is_control_down()
    local utility = get_ui_utility()
    if not valid(utility) then return false end
    return safe_call(false, function()
        return utility:IsControlDown_ForUI()
    end) == true
end

local function rebuild_selection_order()
    local rebuilt = {}
    for _, pal_id in ipairs(MultiSelectionOrder) do
        if MultiSelected[pal_id] ~= nil then rebuilt[#rebuilt + 1] = pal_id end
    end
    MultiSelectionOrder = rebuilt
end

local function clear_multi_selection(silent)
    MultiSelected = {}
    MultiSelectionOrder = {}
    Selected = nil
    if not silent then notify("Palbox Teams selection cleared") end
end

local function capture_selected_slot(slot, source, force_ctrl)
    local ctrl = force_ctrl
    if ctrl == nil then ctrl = is_control_down() end

    -- Teams selection exists only while CTRL is held. A normal Palbox click is
    -- deliberately ignored here so Palworld can lift, move, swap and inspect
    -- Pals exactly as it normally does.
    if ctrl ~= true then return false end

    local record = build_selected_record(slot)
    if record == nil then
        debug_log("CTRL selection received an empty or unresolved slot from " .. tostring(source))
        return false
    end

    local now = os.clock()
    if LastSelectionEvent.id == record.id
        and LastSelectionEvent.ctrl == true
        and (now - LastSelectionEvent.time) < 0.12 then
        debug_log("Ignored duplicate CTRL selection callback for " .. record.id)
        return true
    end
    LastSelectionEvent.id = record.id
    LastSelectionEvent.ctrl = true
    LastSelectionEvent.time = now

    Metadata[record.id] = Metadata[record.id] or {}
    Metadata[record.id].species = record.species
    Metadata[record.id].level = record.level

    if MultiSelected[record.id] ~= nil then
        MultiSelected[record.id] = nil
        rebuild_selection_order()
        if Selected ~= nil and Selected.id == record.id then
            Selected = nil
            local last_id = MultiSelectionOrder[#MultiSelectionOrder]
            if last_id ~= nil then Selected = MultiSelected[last_id] end
        end
        debug_log("CTRL removed from multi-selection: " .. record.id)
    else
        MultiSelected[record.id] = record
        MultiSelectionOrder[#MultiSelectionOrder + 1] = record.id
        Selected = record
        debug_log("CTRL added to multi-selection: " .. record.id)
    end

    NativeSelectionState.cancel_lift = true
    debug_log(string.format(
        "CTRL selected %s Lv.%d slot=%d id=%s via %s | selected_count=%d",
        record.species,
        record.level,
        record.slot_index,
        record.id,
        tostring(source),
        #MultiSelectionOrder
    ))
    Ui.refresh_requested = true
    return true
end

local function selected_records()
    local records = {}
    rebuild_selection_order()
    for _, pal_id in ipairs(MultiSelectionOrder) do
        local record = MultiSelected[pal_id]
        if record ~= nil then records[#records + 1] = record end
    end
    if #records == 0 and Selected ~= nil then records[1] = Selected end
    return records
end

local function find_slot_from_button(button)
    button = unwrap(button)
    if not valid(button) then return nil end
    local slot = safe_call(nil, function() return button:GetTargetSlot() end)
    if valid(slot) then return slot end
    slot = safe_call(nil, function() return button.TargetSlot end)
    if valid(slot) then return slot end
    slot = safe_call(nil, function() return button.Slot end)
    if valid(slot) then return slot end
    slot = safe_call(nil, function() return button.CharacterSlot end)
    if valid(slot) then return slot end
    return nil
end

local function pal_has_any_group(pal_id)
    for _, value in pairs(Memberships[pal_id] or {}) do
        if value == true then return true end
    end
    return false
end

local function all_selected_in_group(group_id)
    local records = selected_records()
    if #records == 0 then return false end
    for _, record in ipairs(records) do
        if Memberships[record.id] == nil
            or Memberships[record.id][tostring(group_id)] ~= true then
            return false
        end
    end
    return true
end

CG.selected_group_coverage = function(group_id)
    local records = selected_records()
    local members = 0
    for _, record in ipairs(records) do
        if Memberships[record.id] ~= nil
            and Memberships[record.id][tostring(group_id)] == true then
            members = members + 1
        end
    end
    if #records == 0 or members == 0 then return "none", members, #records end
    if members == #records then return "all", members, #records end
    return "some", members, #records
end

local function toggle_selected_in_group(group)
    local records = selected_records()
    if #records == 0 then
        notify("Select one or more Pals inside the Palbox first")
        return
    end
    local group_id = tostring(group.Id or "")
    local group_name = tostring(group.Name or group_id)
    if group_id == "" then
        notify("The selected group has no valid Id")
        return
    end

    local remove = all_selected_in_group(group_id)
    local changed = 0
    for _, record in ipairs(records) do
        Memberships[record.id] = Memberships[record.id] or {}
        if remove then
            if Memberships[record.id][group_id] == true then changed = changed + 1 end
            Memberships[record.id][group_id] = nil
            if not pal_has_any_group(record.id) then Memberships[record.id] = nil end
        else
            if Memberships[record.id][group_id] ~= true then changed = changed + 1 end
            Memberships[record.id][group_id] = true
        end
        Metadata[record.id] = {
            species = record.species,
            level = record.level,
        }
    end
    save_data()

    notify(
        string.format(
            "%s %d Pal%s %s %s",
            remove and "Removed" or "Added",
            changed,
            changed == 1 and "" or "s",
            remove and "from" or "to",
            group_name
        ),
        string.format("%d Pal%s currently selected", #records, #records == 1 and "" or "s")
    )
end

CG.remove_selected_from_group = function(group)
    local records = selected_records()
    if #records == 0 then
        notify("Select one or more Pals inside the Palbox first")
        return 0
    end
    if group == nil then
        notify("The selected group is not available")
        return 0
    end

    local group_id = tostring(group.Id or "")
    local group_name = tostring(group.Name or group_id)
    local changed = 0
    for _, record in ipairs(records) do
        local groups = Memberships[record.id]
        if groups ~= nil and groups[group_id] == true then
            groups[group_id] = nil
            changed = changed + 1
            if not pal_has_any_group(record.id) then Memberships[record.id] = nil end
        end
    end
    if changed > 0 then save_data() end
    if changed == 0 then
        CG.notify_group_action("No selected Pals were members of " .. group_name)
    else
        CG.notify_group_action(string.format(
            "Removed %d selected Pal%s from %s",
            changed,
            changed == 1 and "" or "s",
            group_name
        ))
    end
    Ui.refresh_requested = true
    return changed
end

local function remove_all_groups_from_selected()
    local records = selected_records()
    if #records == 0 then
        notify("Select one or more Pals inside the Palbox first")
        return 0
    end
    local changed_pals = 0
    for _, record in ipairs(records) do
        if Memberships[record.id] ~= nil then changed_pals = changed_pals + 1 end
        Memberships[record.id] = nil
    end
    if changed_pals > 0 then save_data() end
    if changed_pals == 0 then
        CG.notify_group_action("The selected Pals are not assigned to any groups")
    else
        CG.notify_group_action(string.format(
            "Removed %d selected Pal%s from all groups",
            changed_pals,
            changed_pals == 1 and "" or "s"
        ))
    end
    Ui.refresh_requested = true
    return changed_pals
end

local function show_selected_groups()
    if Selected == nil or Selected.id == nil then
        notify("Select a Pal inside the Palbox first")
        return
    end
    local names = group_names_for_pal(Selected.id)
    local text = #names > 0 and table.concat(names, ", ") or "No groups assigned"
    notify(selected_description(), text)
end

local function count_group_members(group_id)
    local count = 0
    for _, groups in pairs(Memberships) do
        if groups[tostring(group_id)] == true then count = count + 1 end
    end
    return count
end

local function show_group_summary()
    local lines = { "Palbox Teams summary" }
    for _, group in ipairs(Config.Groups or {}) do
        lines[#lines + 1] = string.format(
            "%s: %d",
            tostring(group.Name or group.Id),
            count_group_members(group.Id)
        )
    end
    log(table.concat(lines, " | "))
    NotificationLines = lines
    NotificationExpiry = os.clock() + math.max(
        tonumber(Config.NotificationSeconds) or 4.0,
        6.0
    )
end

local function get_math_library()
    if valid(MathLibrary) then return MathLibrary end
    MathLibrary = safe_call(nil, function()
        return StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
    end)
    return MathLibrary
end

local function make_color(red, green, blue, alpha)
    local key = string.format("%.2f|%.2f|%.2f|%.2f", red, green, blue, alpha)
    if ColorCache[key] ~= nil then return ColorCache[key] end
    local library = get_math_library()
    if not valid(library) then return nil end
    local color = safe_call(nil, function()
        return library:MakeColor(red, green, blue, alpha)
    end)
    ColorCache[key] = color
    return color
end

local function get_font()
    if valid(FontObject) then return FontObject end
    for _, path in ipairs({
        "/Game/Pal/Font/Ft_PalDefaultFont.Ft_PalDefaultFont",
        "/Engine/EngineFonts/Roboto.Roboto",
        "/Engine/EngineFonts/RobotoDistanceField.RobotoDistanceField",
    }) do
        local candidate = safe_call(nil, function() return StaticFindObject(path) end)
        if valid(candidate) then FontObject = candidate; return candidate end
    end
    return nil
end

local function draw_notification(hud, viewport_x)
    if NotificationLines == nil or os.clock() > NotificationExpiry then
        NotificationLines = nil
        return
    end
    local font = get_font()
    local text_color = make_color(0.94, 0.97, 1.00, 1.00)
    local accent_color = make_color(0.28, 0.86, 1.00, 1.00)
    local background = make_color(0.02, 0.03, 0.05, 0.88)
    if font == nil or text_color == nil or background == nil then return end

    local longest = 0
    for _, line in ipairs(NotificationLines) do
        longest = math.max(longest, #tostring(line))
    end
    local width = math.min(math.max(longest * 8.2 + 52, 340), viewport_x - 40)
    local line_height = 24
    local height = (#NotificationLines * line_height) + 30
    local x = (viewport_x - width) * 0.5
    local y = 75

    hud:DrawRect(background, x, y, width, height)
    hud:DrawRect(accent_color, x, y, width, 3)
    for index, line in ipairs(NotificationLines) do
        local color = index == 1 and accent_color or text_color
        hud:DrawText(
            tostring(line),
            color,
            x + 18,
            y + 12 + ((index - 1) * line_height),
            font,
            index == 1 and 0.86 or 0.76,
            false
        )
    end
end

local function register_hud_hook()
    if HudHookRegistered then return true end
    Retained.hud_draw = Retained.hud_draw or function(context, size_x_param, size_y_param)
        if NotificationLines == nil then return end
        local hud = unwrap(context)
        if not valid(hud) then return end
        local viewport_x = to_number(unwrap(size_x_param), 1920) or 1920
        local ok, error_message = pcall(draw_notification, hud, viewport_x)
        if not ok and not DrawErrorReported then
            DrawErrorReported = true
            log("On-screen notification draw failed: " .. tostring(error_message))
        end
    end

    local ok, pre_id = pcall(function()
        return RegisterHook(HUD_DRAW_FUNCTION, Retained.hud_draw)
    end)
    if ok and pre_id ~= nil then
        HudHookRegistered = true
        debug_log("HUD notification hook registered")
        return true
    end
    return false
end


local function register_selection_hooks()
    Retained.native_select_pre = Retained.native_select_pre or function(context, slot_param, press_type)
        local palbox = unwrap(context)
        local ctrl = is_control_down()
        NativeSelectionState.ctrl = ctrl
        NativeSelectionState.cancel_lift = ctrl

        if ctrl then
            local slot = unwrap(slot_param)
            -- Cancel any Pal already being carried before a CTRL Teams click.
            -- Normal clicks never enter the Teams selection path.
            if valid(palbox) then safe_call(nil, function() palbox:CancelLift() end) end
            capture_selected_slot(slot, "PalUIPalBoxBase.SelectCharacterSlot", true)
        end
    end

    Retained.native_select_post = Retained.native_select_post or function(context, slot_param, press_type)
        local palbox = unwrap(context)
        if NativeSelectionState.cancel_lift and valid(palbox) then
            safe_call(nil, function() palbox:CancelLift() end)
            debug_log("Cancelled Palworld lift/move state after Teams selection click")
        end
        NativeSelectionState.ctrl = false
        NativeSelectionState.cancel_lift = false
        Ui.refresh_requested = true
    end

    local native_ok, native_pre, native_post = pcall(function()
        return RegisterHook(
            SELECT_SLOT_FUNCTION,
            Retained.native_select_pre,
            Retained.native_select_post
        )
    end)
    if native_ok and native_pre ~= nil then
        log("Native Palbox selection pre/post hooks registered")
    else
        log("Native Palbox selection hook failed")
    end

    Retained.blueprint_click = Retained.blueprint_click or function(context, button_param, press_type)
        if not is_control_down() then return end
        local slot = find_slot_from_button(button_param)
        if slot ~= nil then capture_selected_slot(slot, "WBP_BoxPalList left click", true) end
    end

    local blueprint_ok, blueprint_pre = pcall(function()
        return RegisterHook(BOX_LEFT_CLICK_FUNCTION, Retained.blueprint_click)
    end)
    if blueprint_ok and blueprint_pre ~= nil then
        debug_log("Blueprint Palbox click fallback hook registered")
    else
        debug_log("Blueprint Palbox click fallback was not loaded; native hook remains active")
    end
end

local function object_key(object)
    object = unwrap(object)
    if not valid(object) then return nil end
    return safe_call(tostring(object), function() return object:GetFullName() end)
end

local function make_ftext(value)
    local text = tostring(value or "")
    if not valid(KismetTextLibrary) then
        KismetTextLibrary = safe_call(nil, function()
            return StaticFindObject("/Script/Engine.Default__KismetTextLibrary")
        end)
    end
    if valid(KismetTextLibrary) then
        local converted = safe_call(nil, function()
            return KismetTextLibrary:Conv_StringToText(text)
        end)
        if converted ~= nil then return converted end
    end
    local ok, result = pcall(function() return FText(text) end)
    if ok and result ~= nil then return result end
    return text
end

local function make_fname(value)
    local text = tostring(value or "")
    if not valid(KismetStringLibrary) then
        KismetStringLibrary = safe_call(nil, function()
            return StaticFindObject("/Script/Engine.Default__KismetStringLibrary")
        end)
    end
    if valid(KismetStringLibrary) then
        local converted = safe_call(nil, function()
            return KismetStringLibrary:Conv_StringToName(text)
        end)
        if converted ~= nil then return converted end
    end
    local ok, result = pcall(function() return FName(text) end)
    if ok and result ~= nil then return result end
    return text
end

local function make_vector2d(x, y)
    local ok, result = pcall(function() return FVector2D(x, y) end)
    if ok and result ~= nil then return result end
    return { X = x, Y = y }
end

local function get_widget_blueprint_library()
    if valid(WidgetBlueprintLibrary) then return WidgetBlueprintLibrary end
    WidgetBlueprintLibrary = safe_call(nil, function()
        return StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    end)
    return WidgetBlueprintLibrary
end

local function find_class(path)
    local class = safe_call(nil, function() return StaticFindObject(path) end)
    if valid(class) then return class end
    return nil
end

local function get_common_button_class(owner)
    if valid(CommonButtonClass) then return CommonButtonClass end

    owner = unwrap(owner)

    -- The class path exists in the cooked asset, but StaticFindObject can still
    -- return nil depending on load timing. Prefer the class of Palworld's live
    -- Return/Preset button because that class is already loaded and initialized.
    if valid(owner) then
        local live_names = {
            "WBP_CommonButton_Return",
            "WBP_CommonButton_Preset",
        }
        for _, widget_name in ipairs(live_names) do
            local live_button = safe_call(nil, function()
                return owner:GetWidgetFromName(tostring(widget_name))
            end)
            live_button = unwrap(live_button)
            if not valid(live_button) then
                live_button = unwrap(safe_call(nil, function()
                    return owner:GetWidgetFromName(make_fname(widget_name))
                end))
            end
            if valid(live_button) then
                local live_class = unwrap(safe_call(nil, function()
                    return live_button:GetClass()
                end))
                if valid(live_class) then
                    CommonButtonClass = live_class
                    debug_log("Resolved common button class from live " .. widget_name)
                    return CommonButtonClass
                end
            end
        end
    end

    CommonButtonClass = find_class(COMMON_BUTTON_CLASS_PATH)
    if valid(CommonButtonClass) then
        debug_log("Resolved common button class through StaticFindObject")
        return CommonButtonClass
    end

    CommonButtonClass = unwrap(safe_call(nil, function()
        return FindObject("WidgetBlueprintGeneratedClass", "WBP_CommonButton_1_C")
    end))
    if valid(CommonButtonClass) then
        debug_log("Resolved common button class through FindObject")
        return CommonButtonClass
    end

    local live_instance = unwrap(safe_call(nil, function()
        return FindFirstOf("WBP_CommonButton_1_C")
    end))
    if valid(live_instance) then
        CommonButtonClass = unwrap(safe_call(nil, function()
            return live_instance:GetClass()
        end))
        if valid(CommonButtonClass) then
            debug_log("Resolved common button class through a live global instance")
            return CommonButtonClass
        end
    end

    debug_log("Unable to resolve WBP_CommonButton_1_C")
    return nil
end

local function set_button_text(button, label)
    button = unwrap(button)
    if not valid(button) then return false end
    return safe_call(false, function()
        button:SetText(make_ftext(label))
        return true
    end)
end

local function first_valid_widget(...)
    local values = { ... }
    for index = 1, #values do
        local value = unwrap(values[index])
        if valid(value) then return value end
    end
    return nil
end

local function call_widget_create(library, context, class, player, description)
    context = unwrap(context)
    if not valid(context) then return nil end

    local ok, result_a, result_b, result_c = pcall(function()
        return library:Create(context, class, player)
    end)
    if not ok then
        debug_log("WidgetBlueprintLibrary.Create failed for " ..
            tostring(description) .. ": " .. tostring(result_a))
        return nil
    end

    local widget = first_valid_widget(result_a, result_b, result_c)
    if valid(widget) then
        debug_log("Created common button through " .. tostring(description))
        return widget
    end

    debug_log("WidgetBlueprintLibrary.Create returned no widget for " ..
        tostring(description))
    return nil
end

local function create_common_button(owner, label, action)
    owner = unwrap(owner)
    if not valid(owner) then return nil end

    local library = get_widget_blueprint_library()
    local class = get_common_button_class(owner)
    if not valid(library) then
        debug_log("WidgetBlueprintLibrary default object was not found")
        return nil
    end
    if not valid(class) then
        debug_log("Common button class was not found")
        return nil
    end

    local player = unwrap(safe_call(nil, function()
        return owner:GetOwningPlayer()
    end))
    local world = unwrap(safe_call(nil, function()
        return owner:GetWorld()
    end))

    local attempts = {
        { context = owner, description = "Palbox world context" },
        { context = world, description = "Palbox UWorld context" },
        { context = player, description = "Owning PlayerController context" },
        { context = Ui.box_list, description = "WBP_BoxPalList context" },
    }

    local button = nil
    local seen = {}
    for _, attempt in ipairs(attempts) do
        local context = unwrap(attempt.context)
        local key = valid(context) and object_key(context) or nil
        if valid(context) and (key == nil or seen[key] ~= true) then
            if key ~= nil then seen[key] = true end
            button = call_widget_create(
                library,
                context,
                class,
                player,
                attempt.description
            )
            if valid(button) then break end
        end
    end

    -- Last-resort UE4SS construction. Initialize is called explicitly because
    -- StaticConstructObject does not run UWidgetBlueprintLibrary's helper path.
    if not valid(button) then
        button = unwrap(safe_call(nil, function()
            return StaticConstructObject(class, owner)
        end))
        if valid(button) then
            safe_call(nil, function() button:Initialize() end)
            debug_log("Created common button through StaticConstructObject fallback")
        end
    end

    if not valid(button) then return nil end

    safe_call(nil, function() button:Setup(false) end)
    set_button_text(button, label)
    local key = object_key(button)
    if key ~= nil then Ui.button_actions[key] = action end
    Retained.ui_widgets = Retained.ui_widgets or {}
    Retained.ui_widgets[#Retained.ui_widgets + 1] = button
    return button
end

local function find_named_widget(user_widget, widget_name)
    user_widget = unwrap(user_widget)
    if not valid(user_widget) then return nil end

    -- UE4SS can resolve widget names differently between native and generated
    -- widgets, so try the plain Lua string before converting it to FName.
    local result = safe_call(nil, function()
        return user_widget:GetWidgetFromName(tostring(widget_name))
    end)
    if valid(result) then return unwrap(result) end

    result = safe_call(nil, function()
        return user_widget:GetWidgetFromName(make_fname(widget_name))
    end)
    if valid(result) then return unwrap(result) end

    local tree = unwrap(safe_call(nil, function() return user_widget.WidgetTree end))
    if valid(tree) then
        result = safe_call(nil, function()
            return tree:FindWidget(tostring(widget_name))
        end)
        if valid(result) then return unwrap(result) end
        result = safe_call(nil, function()
            return tree:FindWidget(make_fname(widget_name))
        end)
        if valid(result) then return unwrap(result) end
    end
    return nil
end

local function find_runtime_widget(class_name, widget_name, required_full_name_text)
    local objects = safe_call({}, function() return FindAllOf(class_name) end) or {}
    local best = nil
    for _, object in ipairs(objects) do
        object = unwrap(object)
        if valid(object) then
            local object_name = value_to_string(safe_call(nil, function()
                return object:GetFName()
            end), "")
            if object_name == "" then
                object_name = value_to_string(safe_call(nil, function()
                    return object:GetName()
                end), "")
            end
            local full_name = object_key(object) or ""
            if object_name == tostring(widget_name)
                and string.find(full_name, "Default__", 1, true) == nil
                and (required_full_name_text == nil
                    or string.find(full_name, required_full_name_text, 1, true) ~= nil) then
                best = object
            end
        end
    end
    return best
end

local function widget_visibility_score(widget)
    widget = unwrap(widget)
    if not valid(widget) then return -1000 end
    local score = 0
    local visibility = value_to_string(safe_call(nil, function()
        return widget:GetVisibility()
    end), "")
    if string.find(visibility, "Collapsed", 1, true) ~= nil
        or string.find(visibility, "Hidden", 1, true) ~= nil then
        score = score - 50
    else
        score = score + 20
    end
    local in_viewport = safe_call(false, function() return widget:IsInViewport() end)
    if in_viewport == true then score = score + 100 end
    local parent = unwrap(safe_call(nil, function() return widget:GetParent() end))
    if valid(parent) then score = score + 30 end
    return score
end

local function widget_is_visible(widget)
    widget = unwrap(widget)
    if not valid(widget) then return false end
    local visibility = value_to_string(safe_call(nil, function()
        return widget:GetVisibility()
    end), "")
    if string.find(visibility, "Collapsed", 1, true) ~= nil
        or string.find(visibility, "Hidden", 1, true) ~= nil then
        return false
    end
    return true
end

-- Palworld keeps the same Palbox widget alive after the menu closes. Its UMG
-- Visibility can therefore stay visible even while the root canvas is faded out.
-- Use the stock root animation opacity as the primary open/closed signal.
local function palbox_appears_open(widget)
    widget = unwrap(widget)
    if not widget_is_visible(widget) then return false end

    local root = find_named_widget(widget, "CanvasPanel_0")
    if valid(root) then
        local opacity = to_number(safe_call(nil, function()
            return root:GetRenderOpacity()
        end), nil)
        if opacity == nil then
            opacity = to_number(safe_call(nil, function()
                return root.RenderOpacity
            end), nil)
        end
        if opacity ~= nil then return opacity > 0.05 end
    end

    return safe_call(false, function() return widget:IsVisible() end) == true
end

local function get_widget_local_width(widget)
    widget = unwrap(widget)
    if not valid(widget) then return nil end
    local geometry = safe_call(nil, function() return widget:GetCachedGeometry() end)
    if geometry == nil then return nil end
    local size = safe_call(nil, function() return geometry:GetLocalSize() end)
    if size == nil then return nil end
    local width = to_number(safe_call(nil, function() return size.X end), nil)
    if width ~= nil and width > 100 then return width end
    return nil
end

CG.get_widget_local_size = function(widget)
    widget = unwrap(widget)
    if not valid(widget) then return nil, nil end
    local geometry = safe_call(nil, function() return widget:GetCachedGeometry() end)
    if geometry == nil then return nil, nil end
    local size = safe_call(nil, function() return geometry:GetLocalSize() end)
    if size == nil then return nil, nil end
    local width = to_number(safe_call(nil, function() return size.X end), nil)
    local height = to_number(safe_call(nil, function() return size.Y end), nil)
    if width ~= nil and width <= 0 then width = nil end
    if height ~= nil and height <= 0 then height = nil end
    return width, height
end

local function same_owning_player(a, b)
    a = unwrap(a)
    b = unwrap(b)
    if not valid(a) or not valid(b) then return false end
    local pa = unwrap(safe_call(nil, function() return a:GetOwningPlayer() end))
    local pb = unwrap(safe_call(nil, function() return b:GetOwningPlayer() end))
    if not valid(pa) or not valid(pb) then return false end
    return object_key(pa) == object_key(pb)
end

local function find_best_runtime_widget(class_name, exact_name, owner_hint)
    local objects = safe_call({}, function() return FindAllOf(class_name) end) or {}
    local best = nil
    local best_score = -100000
    for _, candidate in ipairs(objects) do
        candidate = unwrap(candidate)
        if valid(candidate) then
            local full_name = object_key(candidate) or ""
            if string.find(full_name, "Default__", 1, true) == nil then
                local candidate_name = value_to_string(safe_call(nil, function()
                    return candidate:GetFName()
                end), "")
                if candidate_name == "" then
                    candidate_name = value_to_string(safe_call(nil, function()
                        return candidate:GetName()
                    end), "")
                end
                if exact_name == nil or candidate_name == tostring(exact_name) then
                    local score = widget_visibility_score(candidate)
                    if valid(owner_hint) and same_owning_player(candidate, owner_hint) then
                        score = score + 60
                    end
                    if score > best_score then
                        best = candidate
                        best_score = score
                    end
                end
            end
        end
    end
    return best, best_score
end

local function resolve_box_list(palbox)
    palbox = unwrap(palbox)
    local box_list = unwrap(safe_call(nil, function() return palbox.WBP_BoxPalList end))
    if not valid(box_list) then box_list = find_named_widget(palbox, "WBP_BoxPalList") end
    if not valid(box_list) then
        box_list = select(1, find_best_runtime_widget(
            "WBP_BoxPalList_C", "WBP_BoxPalList", palbox
        ))
    end
    return unwrap(box_list)
end

local function resolve_canvas(palbox, box_list)
    palbox = unwrap(palbox)
    box_list = unwrap(box_list)
    local canvas = unwrap(safe_call(nil, function() return palbox.Canvas_PalBox end))
    if not valid(canvas) then canvas = find_named_widget(palbox, "Canvas_PalBox") end
    if not valid(canvas) and valid(box_list) then
        canvas = unwrap(safe_call(nil, function() return box_list:GetParent() end))
    end
    if not valid(canvas) and valid(box_list) then
        local slot = unwrap(safe_call(nil, function() return box_list.Slot end))
        canvas = unwrap(safe_call(nil, function() return slot.Parent end))
    end
    if not valid(canvas) then
        canvas = select(1, find_best_runtime_widget(
            "CanvasPanel", "Canvas_PalBox", palbox
        ))
    end
    return unwrap(canvas)
end

local function resolve_box_base(box_list, palbox)
    box_list = unwrap(box_list)
    local box_base = nil
    if valid(box_list) then
        box_base = unwrap(safe_call(nil, function() return box_list.WBP_BoxPalListBase end))
        if not valid(box_base) then
            box_base = find_named_widget(box_list, "WBP_BoxPalListBase")
        end
    end
    if not valid(box_base) then
        box_base = select(1, find_best_runtime_widget(
            "WBP_BoxPalListBase_C", "WBP_BoxPalListBase", palbox
        ))
    end
    return unwrap(box_base)
end

local function log_resolver_failure(palbox, canvas, box_list, box_base)
    local key = object_key(palbox) or "unknown"
    local now = os.clock()
    local previous = tonumber(ResolverFailureLogAt[key]) or -1000
    if now - previous < 4.0 then return end
    ResolverFailureLogAt[key] = now
    log(string.format(
        "UI resolver waiting | palbox=%s canvas=%s boxList=%s boxBase=%s",
        tostring(valid(palbox)), tostring(valid(canvas)),
        tostring(valid(box_list)), tostring(valid(box_base))
    ))
    debug_log("Palbox object: " .. tostring(object_key(palbox)))
    debug_log("Resolved Canvas_PalBox: " .. tostring(object_key(canvas)))
    debug_log("Resolved WBP_BoxPalList: " .. tostring(object_key(box_list)))
    debug_log("Resolved WBP_BoxPalListBase: " .. tostring(object_key(box_base)))
end

local function selected_count()
    rebuild_selection_order()
    return #MultiSelectionOrder
end

local function group_badge_text(pal_id)
    local memberships = Memberships[pal_id] or {}
    local primary = nil
    local total = 0
    for _, group in ipairs(Config.Groups or {}) do
        if memberships[tostring(group.Id)] == true then
            total = total + 1
            if primary == nil then
                primary = tostring(group.Badge or group.Name or group.Id)
            end
        end
    end
    if primary == nil then return "" end
    if total > 1 then return primary .. "+" end
    return primary
end

local function palbox_badge_text(pal_id)
    local label = ""
    if CG.config_boolean("ShowBadgesInPalbox", true)
        and Config.ShowGroupBadges ~= false then
        label = group_badge_text(pal_id)
    end
    if CG.config_boolean("ShowProtectionLockIcon", true)
        and CG.get_any_pal_protection(pal_id).IsProtected then
        if label ~= "" then label = label .. " " end
        label = label .. "[L]"
    end
    return label
end

CG.external_badge_text = function(pal_id)
    local mode = CG.external_badge_mode()
    if mode == "Hidden" or type(pal_id) ~= "string" then return "" end
    local memberships = Memberships[pal_id] or {}
    local badges = {}
    for _, group in ipairs(Config.Groups or {}) do
        if memberships[tostring(group.Id)] == true then
            badges[#badges + 1] = tostring(group.Badge or group.Name or group.Id)
        end
    end
    if #badges == 0 then return "" end
    if mode == "PrimaryOnly" then return badges[1] end
    if mode == "UpToTwo" then
        if #badges > 1 then return badges[1] .. " " .. badges[2] end
        return badges[1]
    end
    if #badges > 1 then return badges[1] .. " +" .. tostring(#badges - 1) end
    return badges[1]
end

local refresh_visible_slots
local start_group_sort

local function update_header_labels()
    if valid(Ui.groups_button) then
        set_button_text(
            Ui.groups_button,
            tostring(Config.HeaderGroupsText or "Sort Groups")
        )
    end
    if valid(Ui.assign_button) then
        local count = selected_count()
        local label = tostring(Config.HeaderAssignText or "Add to Group")
        if count > 0 then label = label .. " (" .. tostring(count) .. ")" end
        set_button_text(Ui.assign_button, label)
    end
end

CG.resolve_editor_storage_menu = function()
    local palbox = unwrap(Ui.palbox)
    if not valid(palbox) then return nil end

    local widget_tree = unwrap(safe_call(nil, function()
        return palbox:GetOuter()
    end))
    if not valid(widget_tree) then return nil end

    local storage_menu = unwrap(safe_call(nil, function()
        return widget_tree:GetOuter()
    end))
    if not valid(storage_menu) then return nil end

    local full_name = object_key(storage_menu) or ""
    if not tostring(full_name):find("WBP_PalStorageMenu_C", 1, true) then
        return nil
    end
    return storage_menu
end

CG.register_cancel_reset_guard_hook = function()
    if CG.editor_cancel.hook_registered == true then return true end

    Retained.storage_cancel_reset_pre = Retained.storage_cancel_reset_pre or function(context)
    end
    Retained.storage_cancel_reset_post = Retained.storage_cancel_reset_post or function(context)
        if CG.editor.active ~= true or CG.editor.inline_input ~= true
            or CG.editor_cancel.suppress_reclear == true then
            return
        end
        local storage_menu = unwrap(context)
        if not valid(storage_menu) then return end
        local current_key = CG.editor_cancel.storage_key
        local context_key = object_key(storage_menu)
        if current_key ~= nil and context_key ~= current_key then return end
        safe_call(nil, function() storage_menu:ClearCancelAction() end)
        CG.editor_cancel.active = true
        CG.editor_cancel.storage_menu = storage_menu
        CG.editor_cancel.storage_key = context_key
    end

    local ok, pre_id, post_id = pcall(function()
        return RegisterHook(
            PAL_STORAGE_RESET_CANCEL_FUNCTION,
            Retained.storage_cancel_reset_pre,
            Retained.storage_cancel_reset_post
        )
    end)
    if ok and pre_id ~= nil and post_id ~= nil then
        CG.editor_cancel.hook_registered = true
        debug_log("Palbox cancel reset guard hook registered")
        return true
    end
    return false
end

CG.suspend_editor_cancel_action = function(reason)
    if CG.editor.active ~= true or CG.editor.inline_input ~= true then
        return false
    end

    local storage_menu = CG.resolve_editor_storage_menu()
    if not valid(storage_menu) then return false end

    -- The PalStorage Blueprint may not be loaded during early startup. Retry
    -- the ResetCancelAction hook here, when the live storage menu is guaranteed.
    CG.register_cancel_reset_guard_hook()

    local cleared = safe_call(false, function()
        storage_menu:ClearCancelAction()
        return true
    end) == true
    if not cleared then return false end

    CG.editor_cancel.active = true
    CG.editor_cancel.storage_menu = storage_menu
    CG.editor_cancel.storage_key = object_key(storage_menu)
    debug_log("Suspended Palbox cancel action for group-name typing: " ..
        tostring(reason or "active editor"))
    return true
end

CG.restore_editor_cancel_action = function(reason)
    local storage_menu = unwrap(CG.editor_cancel.storage_menu)
    if not valid(storage_menu) then
        storage_menu = CG.resolve_editor_storage_menu()
    end

    CG.editor_cancel.active = false
    CG.editor_cancel.storage_menu = nil
    CG.editor_cancel.storage_key = nil
    CG.editor_cancel.suppress_reclear = true

    local restored = false
    if valid(storage_menu) then
        restored = safe_call(false, function()
            storage_menu:ResetCancelAction()
            return true
        end) == true
    end

    CG.editor_cancel.suppress_reclear = false
    if restored then
        debug_log("Restored Palbox cancel action after group-name typing: " ..
            tostring(reason or "editor closed"))
    end
    return restored
end

local function close_popup()
    local editor_input = unwrap(CG.editor.input_widget)
    local editor_background = unwrap(CG.editor.input_background)
    CG.editor.active = false
    CG.editor.focus_requested = false
    CG.editor.inline_input = false
    if valid(editor_input) then
        safe_call(nil, function() editor_input:SetIsReadOnly(true) end)
        safe_call(nil, function() editor_input:SetIsEnabled(false) end)
        safe_call(nil, function() editor_input:SetRenderOpacity(0.0) end)
    end
    if valid(editor_background) then
        safe_call(nil, function() editor_background:SetIsEnabled(false) end)
        safe_call(nil, function() editor_background:SetRenderOpacity(0.0) end)
    end
    if CG.editor_cancel.active == true then
        CG.restore_editor_cancel_action("popup closed")
    end
    local parent = unwrap(Ui.popup_parent)
    for index, button in ipairs(Ui.popup_buttons or {}) do
        if valid(parent) and valid(button) then
            safe_call(nil, function() parent:RemoveChild(button) end)
        end
        local key = Ui.popup_button_keys[index]
        if key ~= nil then Ui.button_actions[key] = nil end
    end
    Ui.popup_buttons = {}
    Ui.popup_button_keys = {}
    Ui.popup_member_counts = {}
    Ui.popup_parent = nil
    Ui.popup_mode = nil
    Ui.popup_total_buttons = 0
    CG.editor.mode = nil
    CG.editor.group_id = nil
    CG.editor.text = ""
    CG.editor.assign_selected = false
    CG.editor.preview_button = nil
    CG.editor.input_widget = nil
    CG.editor.input_background = nil
end

local function add_popup_button(label, action, index)
    local parent = unwrap(Ui.canvas)
    if not valid(parent) then return false end
    local button = create_common_button(Ui.palbox, label, action)
    if not valid(button) then return false end
    local slot = safe_call(nil, function() return parent:AddChildToCanvas(button) end)
    slot = unwrap(slot)
    if valid(slot) then
        local columns = math.max(1, math.min(2, math.floor(tonumber(Config.PopupColumns) or 2)))
        local col = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local width = tonumber(Config.PopupButtonWidth) or 196
        local height = CG.config_number("GroupMenuRowHeight", 38, 34, 42)
        local column_gap = tonumber(Config.PopupColumnGap) or 6
        local row_gap = tonumber(Config.PopupRowGap) or 4
        local x = (tonumber(Config.PopupOriginX) or 30)
            + col * (width + column_gap)
        local y
        if Config.PopupGrowUp ~= false then
            local total = math.max(index, tonumber(Ui.popup_total_buttons) or index)
            local total_rows = math.max(1, math.ceil(total / columns))
            local anchor_y = tonumber(Config.PopupAnchorY) or 305
            y = anchor_y - (total_rows - 1 - row) * (height + row_gap)
        else
            y = (tonumber(Config.PopupOriginY) or 108)
                + row * (height + row_gap)
        end
        safe_call(nil, function() slot:SetPosition(make_vector2d(x, y)) end)
        safe_call(nil, function() slot:SetSize(make_vector2d(width, height)) end)
        safe_call(nil, function() slot:SetZOrder(900 + index) end)
    end
    Ui.popup_parent = parent
    Ui.popup_buttons[#Ui.popup_buttons + 1] = button
    Ui.popup_button_keys[#Ui.popup_button_keys + 1] = object_key(button)
    return true
end


CG.add_positioned_popup_button = function(label, action, x, y, width, height, z_order)
    local parent = unwrap(Ui.canvas)
    if not valid(parent) then return nil end
    local button = create_common_button(Ui.palbox, label, action)
    if not valid(button) then return nil end
    local slot = unwrap(safe_call(nil, function() return parent:AddChildToCanvas(button) end))
    if valid(slot) then
        safe_call(nil, function() slot:SetPosition(make_vector2d(x, y)) end)
        safe_call(nil, function() slot:SetSize(make_vector2d(width, height)) end)
        safe_call(nil, function() slot:SetZOrder(z_order or 900) end)
    end
    Ui.popup_parent = parent
    Ui.popup_buttons[#Ui.popup_buttons + 1] = button
    Ui.popup_button_keys[#Ui.popup_button_keys + 1] = object_key(button)
    return button
end

CG.utf8_length = function(text)
    text = tostring(text or "")
    if utf8 ~= nil and utf8.len ~= nil then
        local ok, length = pcall(utf8.len, text)
        if ok and length ~= nil then return length end
    end
    return #text
end

CG.ellipsize = function(text, maximum_characters)
    text = tostring(text or "")
    maximum_characters = math.max(4, math.floor(tonumber(maximum_characters) or 4))
    if CG.utf8_length(text) <= maximum_characters then return text end
    if utf8 ~= nil and utf8.offset ~= nil then
        local ok, byte_index = pcall(utf8.offset, text, maximum_characters - 2)
        if ok and byte_index ~= nil then return text:sub(1, byte_index - 1) .. "..." end
    end
    return text:sub(1, maximum_characters - 3) .. "..."
end

CG.group_row_state = function(group, style)
    local group_id = tostring(group.Id or "")
    if style == "assign" then
        local coverage = CG.selected_group_coverage(group_id)
        if coverage == "all" then return "[-] " end
        if coverage == "some" then return "[~] " end
        return "[+] "
    end
    if Ui.active_group_id ~= nil and tostring(Ui.active_group_id) == group_id then
        return "[Active] "
    end
    local coverage = CG.selected_group_coverage(group_id)
    if coverage == "all" then return "[All] " end
    if coverage == "some" then return "[Some] " end
    return ""
end

CG.rebuild_popup_member_counts = function(groups)
    local counts = {}
    for _, group in ipairs(groups or {}) do
        counts[tostring(group.Id)] = 0
    end
    for _, memberships in pairs(Memberships) do
        for group_id, active in pairs(memberships or {}) do
            if active == true and counts[tostring(group_id)] ~= nil then
                counts[tostring(group_id)] = counts[tostring(group_id)] + 1
            end
        end
    end
    Ui.popup_member_counts = counts
end

CG.visible_menu_definitions = function(definitions)
    local visible = {}
    for _, definition in ipairs(definitions or {}) do
        if type(definition) == "table"
            and definition.enabled ~= false
            and tostring(definition.label or "") ~= "" then
            visible[#visible + 1] = definition
        end
    end
    return visible
end

CG.visible_group_rows = function(groups, options)
    local visible = {}
    options = options or {}
    for _, group in ipairs(groups or {}) do
        local include = type(group) == "table"
        if include and options.disable_empty == true then
            include = (Ui.popup_member_counts[tostring(group.Id)] or 0) > 0
        end
        if include then visible[#visible + 1] = group end
    end
    return visible
end

CG.build_paging_definitions = function(mode, page, page_count)
    local definitions = {}
    if page > 1 then
        definitions[#definitions + 1] = {
            label = string.format("Previous Groups (%d/%d)", page, page_count),
            action = {
                kind = "group_page",
                mode = mode,
                page = page - 1,
            },
        }
    end
    if page < page_count then
        definitions[#definitions + 1] = {
            label = string.format("Next Groups (%d/%d)", page, page_count),
            action = {
                kind = "group_page",
                mode = mode,
                page = page + 1,
            },
        }
    end
    return definitions
end

CG.group_row_label = function(group, width, style)
    local state = CG.group_row_state(group, style)
    local badge = tostring(group.Badge or "")
    local prefix = state
    if badge ~= "" then prefix = prefix .. "[" .. badge .. "] " end
    local suffix = ""
    if CG.config_boolean("ShowGroupMemberCounts", true) then
        local count = Ui.popup_member_counts[tostring(group.Id)]
        if count == nil then count = count_group_members(group.Id) end
        suffix = " (" .. tostring(count) .. ")"
    end
    if CG.group_has_any_protection(group) then suffix = suffix .. " [L]" end
    local total_characters = math.max(12, math.floor((tonumber(width) or 220) / 7.0))
    local name_characters = math.max(
        6,
        total_characters - CG.utf8_length(prefix) - CG.utf8_length(suffix) - 2
    )
    return prefix
        .. CG.ellipsize(tostring(group.Name or group.Id), name_characters)
        .. suffix
end

CG.calculate_group_menu_metrics = function(groups, footer_count)
    local row_height = CG.config_number("GroupMenuRowHeight", 38, 34, 42)
    local row_gap = CG.config_number("PopupRowGap", 4, 3, 12)
    local minimum_width = CG.config_number("GroupMenuMinimumWidth", 260, 220, 700)
    local maximum_width = CG.config_number("GroupMenuMaximumWidth", 520, minimum_width, 900)
    local maximum_rows = math.floor(CG.config_number(
        "GroupMenuMaximumVisibleRows", 9, 2, 20
    ))
    local origin_x = tonumber(Config.PopupOriginX) or 50
    local origin_y = tonumber(Config.PopupOriginY) or 96
    local canvas_width, canvas_height = CG.get_widget_local_size(Ui.canvas)
    canvas_width = canvas_width or 620
    canvas_height = canvas_height or 560
    local available_width = math.max(220, canvas_width - origin_x - 12)
    maximum_width = math.min(maximum_width, available_width)
    minimum_width = math.min(minimum_width, maximum_width)

    local longest = 0
    for _, group in ipairs(groups or {}) do
        longest = math.max(longest, CG.utf8_length(tostring(group.Name or group.Id)))
    end
    local count_area = CG.config_boolean("ShowGroupMemberCounts", true) and 54 or 0
    local desired_column_width = math.max(
        190,
        longest * 7.0 + 64 + count_area
    )
    local column_gap = CG.config_number("PopupColumnGap", 6, 4, 20)
    local two_column_width = desired_column_width * 2 + column_gap
    local mode = CG.group_menu_column_mode()
    local columns = 1
    local enough_width = two_column_width <= maximum_width
    if mode == "TwoColumns" and enough_width then
        columns = 2
    elseif mode == "Auto"
        and #(groups or {}) > maximum_rows
        and enough_width
        and longest <= 24 then
        columns = 2
    end

    local menu_width
    if columns == 2 then
        menu_width = math.max(minimum_width, two_column_width)
    else
        menu_width = math.max(minimum_width, desired_column_width)
    end
    menu_width = math.min(maximum_width, menu_width)
    origin_x = math.max(8, math.min(origin_x, canvas_width - menu_width - 8))

    footer_count = math.max(0, math.floor(tonumber(footer_count) or 0))
    local group_count = #(groups or {})
    local group_rows = group_count > 0 and math.ceil(group_count / columns) or 0
    local footer_columns = menu_width >= 430 and footer_count > 1 and 2 or 1
    local footer_rows = footer_count > 0 and math.ceil(footer_count / footer_columns) or 0
    local stride = row_height + row_gap
    local title_height = 0
    local footer_gap = footer_rows > 0 and row_gap or 0
    local available_height = math.max(
        stride,
        canvas_height - origin_y - footer_rows * stride - footer_gap - 12
    )
    local visible_rows = group_rows > 0 and math.max(
        1, math.min(group_rows, maximum_rows, math.floor(available_height / stride))
    ) or 0
    local list_height = visible_rows > 0 and visible_rows * stride - row_gap or 0
    local list_footer_gap = visible_rows > 0 and footer_rows > 0 and row_gap or 0
    local footer_y = origin_y + list_height + list_footer_gap

    return {
        x = origin_x,
        y = origin_y,
        width = menu_width,
        column_width = (menu_width - (columns - 1) * column_gap) / columns,
        columns = columns,
        column_gap = column_gap,
        row_height = row_height,
        row_gap = row_gap,
        stride = stride,
        group_rows = group_rows,
        visible_rows = visible_rows,
        list_height = list_height,
        title_height = title_height,
        footer_columns = footer_columns,
        footer_rows = footer_rows,
        footer_y = footer_y,
    }
end

CG.build_group_menu = function(_title, groups, action_kind, footer, options)
    groups = groups or {}
    footer = footer or {}
    options = options or {}
    local parent = unwrap(Ui.canvas)
    if not valid(parent) then return false end
    CG.rebuild_popup_member_counts(groups)
    local visible_groups = CG.visible_group_rows(groups, options)
    local base_footer = CG.visible_menu_definitions(footer)
    local mode = tostring(Ui.popup_mode or "groups")
    local requested_page = math.max(1, math.floor(tonumber(Ui.popup_pages[mode]) or 1))
    local metrics = CG.calculate_group_menu_metrics(visible_groups, #base_footer)
    local page_capacity = math.max(1, metrics.visible_rows * metrics.columns)
    local page_count = 1
    if #visible_groups > page_capacity then
        -- Use the two-direction footprint only to keep page capacity stable
        -- across first, middle and last pages. Only valid directions render.
        metrics = CG.calculate_group_menu_metrics(
            visible_groups, #base_footer + 2
        )
        page_capacity = math.max(1, metrics.visible_rows * metrics.columns)
        page_count = math.max(1, math.ceil(#visible_groups / page_capacity))
    end
    local page = math.min(requested_page, page_count)
    Ui.popup_pages[mode] = page

    local first_group = (page - 1) * page_capacity + 1
    local last_group = math.min(#visible_groups, first_group + page_capacity - 1)
    local list_y = metrics.y
    for group_index = first_group, last_group do
        local display_index = group_index - first_group
        local column = display_index % metrics.columns
        local row = math.floor(display_index / metrics.columns)
        local group = visible_groups[group_index]
        local action = {
            kind = action_kind,
            group_id = tostring(group.Id),
        }
        CG.add_positioned_popup_button(
            CG.group_row_label(group, metrics.column_width, options.style),
            action,
            metrics.x + column * (metrics.column_width + metrics.column_gap),
            list_y + row * metrics.stride,
            metrics.column_width,
            metrics.row_height,
            972 + display_index
        )
    end

    local displayed_footer = CG.build_paging_definitions(mode, page, page_count)
    for _, definition in ipairs(base_footer) do
        displayed_footer[#displayed_footer + 1] = definition
    end
    local page_group_count = math.max(0, last_group - first_group + 1)
    local page_rows = page_group_count > 0
        and math.ceil(page_group_count / metrics.columns) or 0
    local page_list_height = page_rows > 0
        and page_rows * metrics.stride - metrics.row_gap or 0
    local footer_y = metrics.y + page_list_height
    if page_rows > 0 and #displayed_footer > 0 then
        footer_y = footer_y + metrics.row_gap
    end

    local footer_width = (
        metrics.width - (metrics.footer_columns - 1) * metrics.column_gap
    ) / metrics.footer_columns
    for index, definition in ipairs(displayed_footer) do
        local column = (index - 1) % metrics.footer_columns
        local row = math.floor((index - 1) / metrics.footer_columns)
        CG.add_positioned_popup_button(
            tostring(definition.label),
            definition.action,
            metrics.x + column * (footer_width + metrics.column_gap),
            footer_y + row * metrics.stride,
            footer_width,
            metrics.row_height,
            980 + index
        )
    end
    Ui.popup_parent = parent
    return true
end

CG.build_action_menu = function(_title, actions)
    local visible_actions = CG.visible_menu_definitions(actions)
    local width_samples = {}
    for index, definition in ipairs(visible_actions) do
        width_samples[index] = {
            Id = tostring(index),
            Name = tostring(definition.label or ""),
            Badge = "",
        }
    end
    local metrics = CG.calculate_group_menu_metrics(width_samples, 0)
    local action_y = metrics.y
    for index, definition in ipairs(visible_actions) do
        CG.add_positioned_popup_button(
            tostring(definition.label),
            definition.action,
            metrics.x,
            action_y + (index - 1) * metrics.stride,
            metrics.width,
            metrics.row_height,
            980 + index
        )
    end
    return true
end

CG.update_group_editor_preview = function()
    if not CG.editor.active or not valid(CG.editor.preview_button) then return end
    local prefix = CG.editor.mode == "rename" and "Rename: " or "Create: "
    local text = CG.editor.text or ""
    local input = unwrap(CG.editor.input_widget)
    if valid(input) then
        text = value_to_string(safe_call(nil, function()
            return input:GetText()
        end), text)
        CG.editor.text = text
    end
    set_button_text(
        CG.editor.preview_button,
        prefix .. (text ~= "" and text or "_")
    )
end

CG.focus_inline_group_editor = function()
    if CG.editor.active ~= true or CG.editor.inline_input ~= true then return false end
    local input = unwrap(CG.editor.input_widget)
    if not valid(input) then return false end

    local parent = unwrap(Ui.popup_parent)
    if valid(parent) then
        safe_call(nil, function() parent:ForceLayoutPrepass() end)
    end

    local controller = unwrap(safe_call(nil, function()
        return Ui.palbox:GetOwningPlayer()
    end))
    if valid(controller) then
        safe_call(nil, function() input:SetUserFocus(controller) end)
    end
    safe_call(nil, function() input:SetKeyboardFocus() end)
    safe_call(nil, function() input:SetFocus() end)

    local focused = safe_call(false, function()
        return input:HasKeyboardFocus()
    end) == true
    if focused then CG.editor.focus_requested = false end
    return focused
end

CG.resolve_inline_text_style_source = function()
    local source = unwrap(safe_call(nil, function()
        return StaticFindObject(PAL_EDITABLE_STYLE_TEMPLATE_PATH)
    end))
    if valid(source) then return source end

    local assets = {
        PAL_EDITABLE_STYLE_CLASS_PATH,
        PAL_EDITABLE_STYLE_OBJECT_PATH,
        PAL_EDITABLE_STYLE_ASSET_PATH,
    }
    for _, asset_path in ipairs(assets) do
        safe_call(nil, function()
            LoadAsset(asset_path)
            return true
        end)
        source = unwrap(safe_call(nil, function()
            return StaticFindObject(PAL_EDITABLE_STYLE_TEMPLATE_PATH)
        end))
        if valid(source) then return source end
    end
    return nil
end

CG.create_inline_group_editor = function(x, y, total_width)
    if CG.editor.active ~= true or Ui.popup_mode ~= "group_editor" then
        return false
    end
    local parent = unwrap(Ui.canvas)
    local owner = unwrap(Ui.palbox)
    if not valid(parent) or not valid(owner) then return false end

    if not valid(EditableTextBoxClass) then
        EditableTextBoxClass = find_class(PAL_EDITABLE_TEXT_BOX_CLASS_PATH)
    end
    if not valid(EditableTextBoxClass) then
        EditableTextBoxClass = find_class("/Script/UMG.EditableTextBox")
    end
    if not valid(EditableTextBoxClass) then
        log("Inline editable text box class was unavailable")
        return false
    end

    -- Construct inside the live WidgetTree, matching Palworld's own search
    -- input. This gives the text field normal Slate focus and rendering.
    local outer = unwrap(safe_call(nil, function() return owner:GetOuter() end))
    if not valid(outer) then outer = owner end
    local input = unwrap(safe_call(nil, function()
        return StaticConstructObject(EditableTextBoxClass, outer)
    end))
    if not valid(input) then
        log("Inline editable text box could not be created")
        return false
    end

    local slot = unwrap(safe_call(nil, function()
        return parent:AddChildToCanvas(input)
    end))
    if not valid(slot) then
        log("Inline editable text box could not be added to the Palbox")
        return false
    end

    safe_call(nil, function() slot:SetPosition(make_vector2d(x, y + 35)) end)
    safe_call(nil, function() slot:SetSize(make_vector2d(total_width, 36)) end)
    safe_call(nil, function() slot:SetZOrder(985) end)
    safe_call(nil, function() input:SetIsEnabled(true) end)
    safe_call(nil, function() input:SetRenderOpacity(1.0) end)
    safe_call(nil, function() input:SetIsReadOnly(false) end)
    safe_call(nil, function()
        input:SetHintText(make_ftext("Type the group name here"))
    end)
    safe_call(nil, function() input:SetText(make_ftext(CG.editor.text or "")) end)
    safe_call(nil, function() input.MinimumDesiredWidth = total_width end)
    safe_call(nil, function() input.IsCaretMovedWhenGainFocus = true end)
    safe_call(nil, function() input.SelectAllTextWhenFocused = false end)
    safe_call(nil, function() input.RevertTextOnEscape = false end)
    safe_call(nil, function() input.ClearKeyboardFocusOnCommit = false end)
    safe_call(nil, function() input.SelectAllTextOnCommit = false end)
    safe_call(nil, function() input.AllowContextMenu = true end)

    -- Put a verified opaque Palworld common-button panel behind the editable
    -- field. PalEditableTextBox itself renders a transparent background in the
    -- Palbox, so bright Pals underneath could hide the typed white text.
    local input_background = CG.add_positioned_popup_button(
        "", nil, x, y + 35, total_width, 36, 984
    )
    if valid(input_background) then
        safe_call(nil, function() input_background:SetRenderOpacity(1.0) end)
        CG.editor.input_background = input_background
    else
        debug_log("Solid group-name input background could not be created")
    end

    -- Keep Palworld's own Technology search-box text/caret style on top of
    -- the solid panel so typing remains native and readable.
    local style_source = CG.resolve_inline_text_style_source()
    if valid(style_source) then
        safe_call(nil, function() input.WidgetStyle = style_source.WidgetStyle end)
    else
        debug_log("Palworld editable-text style source was unavailable")
    end

    Ui.popup_parent = parent
    Ui.popup_buttons[#Ui.popup_buttons + 1] = input
    Ui.popup_button_keys[#Ui.popup_button_keys + 1] = object_key(input)
    CG.editor.input_widget = input
    CG.editor.inline_input = true
    CG.editor.focus_requested = true

    local gap = 4
    local button_width = (total_width - gap * 2) / 3
    local controls_y = y + 76
    CG.add_positioned_popup_button(
        "Clear", { kind = "editor_clear" },
        x, controls_y, button_width, 30, 1010
    )
    CG.add_positioned_popup_button(
        "Save", { kind = "editor_save" },
        x + button_width + gap, controls_y, button_width, 30, 1011
    )
    CG.add_positioned_popup_button(
        "Cancel", { kind = "editor_cancel" },
        x + (button_width + gap) * 2, controls_y, button_width, 30, 1012
    )

    CG.update_group_editor_preview()
    CG.focus_inline_group_editor()
    CG.suspend_editor_cancel_action("inline editor opened")
    debug_log("Opened styled Palworld group-name text box with cancel guard")
    return true
end

CG.open_group_editor = function(mode, group_id, assign_selected)
    if Config.UseNativeKeyboardInput ~= false
        and type(CG.try_open_native_group_editor) == "function" then
        local ok, handled = pcall(
            CG.try_open_native_group_editor,
            mode,
            group_id,
            assign_selected == true
        )
        if ok and handled == true then return end
        if not ok then
            log("Native group-name input failed before opening: " .. tostring(handled))
        else
            debug_log("Native group-name input unavailable; using button keyboard fallback")
        end
    end

    local initial_text = ""
    if mode == "rename" then
        local group = get_group_by_id(group_id)
        if group == nil or group.UserCreated ~= true then
            notify("Only in-game custom groups can be renamed")
            return
        end
        initial_text = tostring(group.Name or "")
    elseif #CG.groups >= math.max(1, math.floor(tonumber(Config.MaxCustomGroups) or 12)) then
        notify("The maximum number of custom groups has been reached")
        return
    end

    close_popup()
    Ui.popup_mode = "group_editor"
    CG.editor.active = true
    CG.editor.mode = mode
    CG.editor.group_id = group_id
    CG.editor.text = initial_text
    CG.editor.assign_selected = assign_selected == true

    local x = tonumber(Config.PopupOriginX) or 50
    local y = tonumber(Config.PopupOriginY) or 96
    local total_width = 360
    local preview_prefix = mode == "rename" and "Rename: " or "Create: "
    CG.editor.preview_button = CG.add_positioned_popup_button(
        preview_prefix .. (initial_text ~= "" and initial_text or "_"),
        nil, x, y, total_width, 30, 970
    )
    CG.update_group_editor_preview()

    if Config.UseInlineTextInput ~= false
        and CG.create_inline_group_editor(x, y, total_width) == true then
        return
    end
    debug_log("Inline text box unavailable; using button keyboard fallback")

    local keys = {
        "A", "B", "C", "D", "E", "F", "G",
        "H", "I", "J", "K", "L", "M", "N",
        "O", "P", "Q", "R", "S", "T", "U",
        "V", "W", "X", "Y", "Z",
    }
    local columns = 7
    local gap = 3
    local key_width = (total_width - gap * (columns - 1)) / columns
    local key_height = 27
    local keyboard_y = y + 34
    for index, character in ipairs(keys) do
        local column = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        CG.add_positioned_popup_button(
            character,
            { kind = "editor_char", character = character },
            x + column * (key_width + gap),
            keyboard_y + row * (key_height + gap),
            key_width,
            key_height,
            971 + index
        )
    end

    local control_y = keyboard_y + 4 * (key_height + gap)
    local control_gap = 3
    local control_width = (total_width - control_gap * 4) / 5
    local controls = {
        { "Space", { kind = "editor_space" } },
        { "Back", { kind = "editor_backspace" } },
        { "Clear", { kind = "editor_clear" } },
        { "Save", { kind = "editor_save" } },
        { "Cancel", { kind = "editor_cancel" } },
    }
    for index, definition in ipairs(controls) do
        CG.add_positioned_popup_button(
            definition[1], definition[2],
            x + (index - 1) * (control_width + control_gap),
            control_y,
            control_width,
            29,
            1010 + index
        )
    end
    debug_log("Opened in-game custom group name editor")
end

CG.append_group_editor_character = function(character)
    if not CG.editor.active then return end
    local maximum = math.max(3, math.floor(tonumber(Config.CustomGroupMaxNameLength) or 20))
    if #CG.editor.text >= maximum then
        notify("Group names are limited to " .. tostring(maximum) .. " characters")
        return
    end
    CG.editor.text = CG.editor.text .. tostring(character or "")
    CG.update_group_editor_preview()
end

CG.save_group_editor = function(records_override)
    if not CG.editor.active then return end
    local input = unwrap(CG.editor.input_widget)
    if valid(input) then
        CG.editor.text = value_to_string(safe_call(nil, function()
            return input:GetText()
        end), CG.editor.text or "")
    end
    local mode = CG.editor.mode
    local group_id = CG.editor.group_id
    local text = CG.editor.text
    local assign_selected = CG.editor.assign_selected

    if mode == "rename" then
        local ok, error_message = CG.rename_custom_group(group_id, text)
        if not ok then notify(error_message or "Unable to rename group") return end
        local group = get_group_by_id(group_id)
        close_popup()
        notify("Renamed custom group to " .. tostring(group and group.Name or text))
    else
        local group, error_message = CG.create_custom_group(text)
        if group == nil then notify(error_message or "Unable to create group") return end
        close_popup()
        if assign_selected then
            local records = type(records_override) == "table"
                and records_override or selected_records()
            for _, record in ipairs(records) do
                Memberships[record.id] = Memberships[record.id] or {}
                Memberships[record.id][tostring(group.Id)] = true
                Metadata[record.id] = {
                    species = record.species,
                    level = record.level,
                }
            end
            save_data()
            notify(string.format(
                "Created %s and added %d Pal%s",
                tostring(group.Name), #records, #records == 1 and "" or "s"
            ))
        else
            notify("Created custom group: " .. tostring(group.Name))
        end
    end
    update_header_labels()
    Ui.refresh_requested = true
    if refresh_visible_slots ~= nil then refresh_visible_slots() end
end

CG.open_manage_groups_popup = function()
    close_popup()
    Ui.popup_mode = "manage_groups"
    local deleted_count = CG.deleted_default_count()
    local footer = {
        { label = "Create Group", action = { kind = "open_create_group" } },
    }
    if deleted_count > 0 then
        footer[#footer + 1] = {
            label = "Restore Deleted Default Groups",
            action = { kind = "restore_default_groups" },
        }
    end
    footer[#footer + 1] = { label = "Back", action = { kind = "open_sort" } }
    CG.build_group_menu(
        "Manage Groups",
        Config.Groups or {},
        "open_group_actions",
        footer,
        { style = "manage" }
    )
end

CG.open_custom_group_list = function(mode)
    local groups = mode == "rename" and CG.groups or (Config.Groups or {})
    if #groups == 0 then
        notify(mode == "rename"
            and "No in-game custom groups exist yet"
            or "No visible groups are available to delete")
        return
    end
    close_popup()
    Ui.popup_mode = mode == "rename" and "rename_groups" or "delete_groups"
    CG.build_group_menu(
        mode == "rename" and "Rename Custom Group" or "Delete Group",
        groups,
        mode == "rename" and "edit_group_name" or "delete_group_prompt",
        {
            { label = "Back", action = { kind = "open_manage" } },
        },
        { style = "manage" }
    )
end

CG.open_delete_group_confirmation = function(group_id)
    local group = get_group_by_id(group_id)
    if group == nil then
        notify("The selected group is not available")
        return
    end
    close_popup()
    Ui.popup_mode = "confirm_delete_group"
    notify(
        "Delete " .. tostring(group.Name) .. "?",
        "Saved memberships in this group will be removed"
    )
    CG.build_action_menu("Delete " .. tostring(group.Name) .. "?", {
        {
            label = "Confirm Delete",
            action = { kind = "delete_group_confirm", group_id = tostring(group.Id) },
        },
        {
            label = "Cancel",
            action = { kind = "open_manage" },
        },
    })
end

CG.open_group_actions_popup = function(group_id)
    local group = get_group_by_id(group_id)
    if group == nil then
        notify("The selected group is not available")
        return
    end
    close_popup()
    Ui.popup_mode = "group_actions"
    local member_count = count_group_members(group.Id)
    local actions = {
        {
            label = "Select Group",
            action = { kind = "select_group", group_id = tostring(group.Id) },
            enabled = member_count > 0,
        },
        {
            label = "Remove Selected from Group",
            action = { kind = "remove_selected_group", group_id = tostring(group.Id) },
            enabled = selected_count() > 0,
        },
        {
            label = "Protection Settings",
            action = { kind = "open_protection_settings", group_id = tostring(group.Id) },
        },
    }
    if group.UserCreated == true then
        actions[#actions + 1] = {
            label = "Rename Group",
            action = { kind = "edit_group_name", group_id = tostring(group.Id) },
        }
    end
    actions[#actions + 1] = {
        label = "Delete Group",
        action = { kind = "delete_group_prompt", group_id = tostring(group.Id) },
    }
    actions[#actions + 1] = {
        label = "Back",
        action = { kind = "open_manage" },
    }
    CG.build_action_menu(
        tostring(group.Name) .. " (" .. tostring(member_count) .. ")",
        actions
    )
end

CG.set_group_protection = function(group_id, action_value, enabled)
    local group = get_group_by_id(group_id)
    local field, definition = CG.protection_field_for_action(action_value)
    if group == nil or field == nil then
        return false, "The requested protection setting is unavailable"
    end
    CG.normalize_group_protection(group, false)
    local previous = group[field] == true
    group[field] = enabled == true
    if not CG.save_custom_groups() then
        group[field] = previous
        return false, "The protection setting could not be saved"
    end
    Ui.refresh_requested = true
    if refresh_visible_slots ~= nil then refresh_visible_slots() end
    return true, string.format(
        "%s protection %s",
        definition.label,
        group[field] and "enabled" or "disabled"
    )
end

CG.set_all_group_protections = function(group_id, enabled)
    local group = get_group_by_id(group_id)
    if group == nil then return false, "The selected group is not available" end
    CG.normalize_group_protection(group, false)
    local previous = {}
    for _, definition in ipairs(CG.protection_actions) do
        previous[definition.field] = group[definition.field] == true
        group[definition.field] = enabled == true
    end
    if not CG.save_custom_groups() then
        for _, definition in ipairs(CG.protection_actions) do
            group[definition.field] = previous[definition.field]
        end
        return false, "The protection preset could not be saved"
    end
    Ui.refresh_requested = true
    if refresh_visible_slots ~= nil then refresh_visible_slots() end
    return true, enabled == true and "Full Protection enabled" or "No Protection enabled"
end

CG.open_protection_settings = function(group_id)
    local group = get_group_by_id(group_id)
    if group == nil then
        notify("The selected group is not available")
        return
    end
    CG.normalize_group_protection(group, false)
    close_popup()
    Ui.popup_mode = "protection_settings"
    local actions = {}
    for _, definition in ipairs(CG.protection_actions) do
        local enabled = group[definition.field] == true
        actions[#actions + 1] = {
            label = (enabled and "[ON] " or "[OFF] ") .. definition.label,
            action = {
                kind = "toggle_group_protection",
                group_id = tostring(group.Id),
                action_type = definition.key,
                enabled = not enabled,
            },
        }
    end
    actions[#actions + 1] = {
        label = "Full Protection",
        action = {
            kind = "set_all_group_protection",
            group_id = tostring(group.Id),
            enabled = true,
        },
    }
    actions[#actions + 1] = {
        label = "No Protection",
        action = {
            kind = "set_all_group_protection",
            group_id = tostring(group.Id),
            enabled = false,
        },
    }
    actions[#actions + 1] = {
        label = "Back",
        action = { kind = "open_group_actions", group_id = tostring(group.Id) },
    }
    CG.build_action_menu(tostring(group.Name) .. " Protection", actions)
end

CG.open_select_group_popup = function()
    close_popup()
    Ui.popup_mode = "select_group"
    CG.build_group_menu(
        "Select Group",
        Config.Groups or {},
        "select_group",
        {
            { label = "Back", action = { kind = "open_sort" } },
        },
        { style = "select", disable_empty = true }
    )
end

CG.open_remove_group_popup = function()
    if selected_count() == 0 then
        notify("Select one or more Pals inside the Palbox first")
        return
    end
    close_popup()
    Ui.popup_mode = "remove_selected_group"
    CG.build_group_menu(
        "Remove Selected from Group",
        Config.Groups or {},
        "remove_selected_group",
        {
            { label = "Back", action = { kind = "open_assign" } },
        },
        { style = "remove" }
    )
end

CG.open_remove_all_confirmation = function()
    local count = selected_count()
    if count == 0 then
        notify("Select one or more Pals inside the Palbox first")
        return
    end
    if not CG.config_boolean("ConfirmRemoveFromAllGroups", true) then
        remove_all_groups_from_selected()
        update_header_labels()
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
        CG.open_assign_popup()
        return
    end
    close_popup()
    Ui.popup_mode = "confirm_remove_all_groups"
    notify(string.format(
        "Remove %d selected Pal%s from all groups?",
        count,
        count == 1 and "" or "s"
    ))
    CG.build_action_menu(
        string.format("Remove %d selected Pal%s from all groups?", count, count == 1 and "" or "s"),
        {
            {
                label = "Confirm Remove from All Groups",
                action = { kind = "remove_all_confirmed" },
            },
            {
                label = "Cancel",
                action = { kind = "open_assign" },
            },
        }
    )
end

CG.open_sort_popup = function()
    if start_group_sort == nil then
        notify("Group sorting backend is not ready")
        return
    end
    close_popup()
    Ui.popup_mode = "sort"
    CG.build_group_menu(
        "Sort / View Groups",
        Config.Groups or {},
        "sort_group",
        {
            { label = "Select Group...", action = { kind = "open_select_group" } },
            { label = "Manage Groups", action = { kind = "open_manage" } },
            { label = "Close", action = { kind = "close_popup" } },
        },
        { style = "sort" }
    )
    debug_log("Opened physical Sort Groups popup")
end

CG.open_assign_popup = function()
    local records = selected_records()
    if #records == 0 then
        notify("Hold CTRL and click one or more Pals first")
        return
    end
    close_popup()
    Ui.popup_mode = "assign"
    CG.build_group_menu(
        "Add to Group",
        Config.Groups or {},
        "assign_group",
        {
            {
                label = "Create New Group",
                action = { kind = "open_create_group", assign_selected = true },
            },
            {
                label = "Remove Selected from Group...",
                action = { kind = "open_remove_group" },
            },
            {
                label = "Remove Selected from All Groups",
                action = { kind = "remove_all" },
            },
            {
                label = "Clear Selection",
                action = { kind = "clear_selection" },
            },
            { label = "Close", action = { kind = "close_popup" } },
        },
        { style = "assign" }
    )
    debug_log(string.format("Opened Add Group popup for %d selected Pal(s)", #records))
end

local function button_action_for(button)
    local key = object_key(button)
    if key == nil then return nil end
    return Ui.button_actions[key]
end

local function handle_button_action(action)
    if action == nil then return end
    if action.kind == "group_page" then
        local mode = tostring(action.mode or Ui.popup_mode or "")
        Ui.popup_pages[mode] = math.max(1, math.floor(tonumber(action.page) or 1))
        if mode == "sort" then
            CG.open_sort_popup()
        elseif mode == "assign" then
            CG.open_assign_popup()
        elseif mode == "manage_groups" then
            CG.open_manage_groups_popup()
        elseif mode == "rename_groups" then
            CG.open_custom_group_list("rename")
        elseif mode == "delete_groups" then
            CG.open_custom_group_list("delete")
        elseif mode == "select_group" then
            CG.open_select_group_popup()
        elseif mode == "remove_selected_group" then
            CG.open_remove_group_popup()
        else
            close_popup()
        end
    elseif action.kind == "open_sort" then
        if Ui.popup_mode == "sort" then close_popup() else CG.open_sort_popup() end
    elseif action.kind == "open_assign" then
        if Ui.popup_mode == "assign" then close_popup() else CG.open_assign_popup() end
    elseif action.kind == "open_manage" then
        CG.open_manage_groups_popup()
    elseif action.kind == "open_group_actions" then
        CG.open_group_actions_popup(action.group_id)
    elseif action.kind == "open_protection_settings" then
        CG.open_protection_settings(action.group_id)
    elseif action.kind == "toggle_group_protection" then
        local ok, message = CG.set_group_protection(
            action.group_id,
            action.action_type,
            action.enabled == true
        )
        if ok then
            CG.open_protection_settings(action.group_id)
            CG.notify_group_action(message)
        else
            notify(message)
        end
    elseif action.kind == "set_all_group_protection" then
        local ok, message = CG.set_all_group_protections(
            action.group_id,
            action.enabled == true
        )
        if ok then
            CG.open_protection_settings(action.group_id)
            CG.notify_group_action(message)
        else
            notify(message)
        end
    elseif action.kind == "open_select_group" then
        CG.open_select_group_popup()
    elseif action.kind == "open_remove_group" then
        CG.open_remove_group_popup()
    elseif action.kind == "open_create_group" then
        CG.open_group_editor("create", nil, action.assign_selected == true)
    elseif action.kind == "open_rename_groups" then
        CG.open_custom_group_list("rename")
    elseif action.kind == "open_delete_groups" then
        CG.open_custom_group_list("delete")
    elseif action.kind == "edit_group_name" then
        CG.open_group_editor("rename", action.group_id, false)
    elseif action.kind == "delete_group_prompt" then
        CG.open_delete_group_confirmation(action.group_id)
    elseif action.kind == "delete_group_confirm" then
        local ok, group_name, group_kind, removed = CG.delete_group(action.group_id)
        close_popup()
        if ok then
            if tostring(Ui.active_group_id or "") == tostring(action.group_id or "") then
                Ui.active_group_id = nil
            end
            CG.open_manage_groups_popup()
            notify(
                "Deleted " .. tostring(group_kind) .. " group: " .. tostring(group_name),
                string.format(
                    "Removed %d saved membership%s",
                    tonumber(removed) or 0,
                    tonumber(removed) == 1 and "" or "s"
                )
            )
            update_header_labels()
            Ui.refresh_requested = true
            if refresh_visible_slots ~= nil then refresh_visible_slots() end
        else
            notify(group_name or "Unable to delete group")
        end
    elseif action.kind == "restore_default_groups" then
        local ok, restored = CG.restore_deleted_default_groups()
        if ok then
            CG.open_manage_groups_popup()
            notify(string.format(
                "Restored %d default group%s",
                restored,
                restored == 1 and "" or "s"
            ), "Restored groups are empty")
            update_header_labels()
            Ui.refresh_requested = true
            if refresh_visible_slots ~= nil then refresh_visible_slots() end
        else
            notify(restored or "Unable to restore default groups")
        end
    elseif action.kind == "editor_char" then
        CG.append_group_editor_character(action.character)
    elseif action.kind == "editor_space" then
        if CG.editor.text ~= "" and CG.editor.text:sub(-1) ~= " " then
            CG.append_group_editor_character(" ")
        end
    elseif action.kind == "editor_backspace" then
        if CG.editor.active and #CG.editor.text > 0 then
            CG.editor.text = CG.editor.text:sub(1, -2)
            CG.update_group_editor_preview()
        end
    elseif action.kind == "editor_clear" then
        if CG.editor.active then
            CG.editor.text = ""
            local input = unwrap(CG.editor.input_widget)
            if valid(input) then
                safe_call(nil, function() input:SetText(make_ftext("")) end)
                CG.editor.focus_requested = true
                CG.focus_inline_group_editor()
            end
            CG.update_group_editor_preview()
        end
    elseif action.kind == "editor_save" then
        CG.save_group_editor()
    elseif action.kind == "editor_cancel" then
        close_popup()
    elseif action.kind == "sort_group" then
        local group_id = tostring(action.group_id or "")
        close_popup()
        clear_multi_selection(true)
        Ui.active_group_id = group_id
        update_header_labels()
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
        if start_group_sort ~= nil then start_group_sort(group_id) end
    elseif action.kind == "assign_group" then
        local group = get_group_by_id(action.group_id)
        if group ~= nil then toggle_selected_in_group(group) end
        update_header_labels()
        Ui.refresh_requested = true
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
        CG.open_assign_popup()
    elseif action.kind == "select_group" then
        local group_id = tostring(action.group_id or "")
        close_popup()
        if CG.select_group_members ~= nil then CG.select_group_members(group_id) end
        update_header_labels()
        Ui.refresh_requested = true
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
    elseif action.kind == "remove_selected_group" then
        local group = get_group_by_id(action.group_id)
        if group ~= nil then CG.remove_selected_from_group(group) end
        update_header_labels()
        Ui.refresh_requested = true
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
        CG.open_remove_group_popup()
    elseif action.kind == "remove_all" then
        CG.open_remove_all_confirmation()
    elseif action.kind == "remove_all_confirmed" then
        remove_all_groups_from_selected()
        close_popup()
        update_header_labels()
        Ui.refresh_requested = true
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
    elseif action.kind == "clear_selection" then
        clear_multi_selection(false)
        close_popup()
        update_header_labels()
        if refresh_visible_slots ~= nil then refresh_visible_slots() end
    elseif action.kind == "close_popup" then
        close_popup()
    end
end

local function create_badge_widget(slot_button)
    slot_button = unwrap(slot_button)
    if not valid(slot_button) then return nil end
    local button_key = object_key(slot_button)
    if button_key == nil then return nil end
    local existing = Ui.badge_widgets[button_key]
    if existing ~= nil and valid(existing.widget) then return existing.widget end

    -- CurrentPalBoxSlotMap stores WBP_PalCommonCharacterSlotButton_C values.
    -- Its generated type exposes CanvasPanel_36, which is the correct overlay
    -- surface for compact group badges.
    local canvas = unwrap(safe_call(nil, function() return slot_button.CanvasPanel_36 end))
    if not valid(canvas) then
        canvas = find_named_widget(slot_button, "CanvasPanel_36")
    end
    if not valid(canvas) then
        debug_log("Badge canvas was not found for " .. tostring(button_key))
        return nil
    end
    if not valid(PalTextClass) then PalTextClass = find_class(PAL_TEXT_CLASS_PATH) end
    if not valid(NativeTextClass) then NativeTextClass = find_class("/Script/UMG.TextBlock") end
    local class = valid(PalTextClass) and PalTextClass or NativeTextClass
    if not valid(class) then return nil end

    local text_widget = safe_call(nil, function()
        return StaticConstructObject(class, slot_button)
    end)
    text_widget = unwrap(text_widget)
    if not valid(text_widget) then return nil end
    local canvas_slot = safe_call(nil, function() return canvas:AddChildToCanvas(text_widget) end)
    canvas_slot = unwrap(canvas_slot)
    if valid(canvas_slot) then
        safe_call(nil, function()
            canvas_slot:SetPosition(make_vector2d(
                tonumber(Config.BadgeOffsetX) or 49,
                tonumber(Config.BadgeOffsetY) or 1
            ))
        end)
        safe_call(nil, function()
            canvas_slot:SetSize(make_vector2d(
                tonumber(Config.BadgeWidth) or 28,
                tonumber(Config.BadgeHeight) or 14
            ))
        end)
        safe_call(nil, function() canvas_slot:SetZOrder(500) end)
    end
    local badge_scale = tonumber(Config.BadgeScale) or 0.52
    safe_call(nil, function()
        text_widget:SetRenderScale(make_vector2d(badge_scale, badge_scale))
    end)
    safe_call(nil, function() text_widget:SetRenderOpacity(0.88) end)
    safe_call(nil, function() text_widget:SetJustification(2) end)
    safe_call(nil, function() text_widget:SetVisibility(1) end)
    Ui.badge_widgets[button_key] = { widget = text_widget, text = nil }
    Retained.ui_widgets = Retained.ui_widgets or {}
    Retained.ui_widgets[#Retained.ui_widgets + 1] = text_widget
    return text_widget
end

local function set_badge(slot_button, label)
    local key = object_key(slot_button)
    if key == nil then return end
    label = tostring(label or "")
    if label == "" then
        local existing = Ui.badge_widgets[key]
        if existing ~= nil and valid(existing.widget) then
            safe_call(nil, function() existing.widget:SetVisibility(1) end)
            existing.text = ""
        end
        return
    end
    local badge = create_badge_widget(slot_button)
    if not valid(badge) then return end
    local state = Ui.badge_widgets[key]
    if state == nil or state.text ~= label then
        safe_call(nil, function() badge:SetText(make_ftext(label)) end)
        if state ~= nil then state.text = label end
    end
    safe_call(nil, function() badge:SetVisibility(0) end)
end

local function apply_slot_visual(slot, button)
    slot = unwrap(slot)
    button = unwrap(button)
    if not valid(slot) or not valid(button) then return end
    local record = build_selected_record(slot)
    local button_key = object_key(button)
    if record == nil or button_key == nil then
        safe_call(nil, function() button:SetRenderOpacity(1.0) end)
        set_badge(button, "")
        return
    end

    local is_selected = MultiSelected[record.id] ~= nil
    local state = Ui.button_state[button_key] or {}
    if state.selected ~= is_selected or state.pal_id ~= record.id then
        if is_selected then
            safe_call(nil, function() button:AnmEvent_Check(true) end)
        else
            safe_call(nil, function() button:AnmEvent_ForceUncheck() end)
        end
        state.selected = is_selected
        state.pal_id = record.id
    end

    if state.opacity ~= 1.0 then
        safe_call(nil, function() button:SetRenderOpacity(1.0) end)
        state.opacity = 1.0
    end
    Ui.button_state[button_key] = state
    set_badge(button, palbox_badge_text(record.id))
end

refresh_visible_slots = function()
    if not valid(Ui.box_base) then return false end
    local slot_map = safe_call(nil, function() return Ui.box_base.CurrentPalBoxSlotMap end)
    if slot_map == nil then return false end
    local count = 0
    local ok, error_message = pcall(function()
        slot_map:ForEach(function(slot_ref, button_ref)
            local slot = unwrap(slot_ref)
            local button = unwrap(button_ref)
            apply_slot_visual(slot, button)
            count = count + 1
        end)
    end)
    if not ok then
        debug_log("CurrentPalBoxSlotMap refresh failed: " .. tostring(error_message))
        return false
    end
    update_header_labels()
    return count > 0
end

local function get_pal_utility()
    if valid(PalUtility) then return PalUtility end
    PalUtility = safe_call(nil, function() return StaticFindObject(PAL_UTILITY_PATH) end)
    return PalUtility
end

local function get_character_database(context)
    if valid(CharacterDatabase) then return CharacterDatabase end
    local utility = get_pal_utility()
    if not valid(utility) then return nil end
    CharacterDatabase = unwrap(safe_call(nil, function()
        return utility:GetDatabaseCharacterParameter(context)
    end))
    return CharacterDatabase
end

local function tarray_num(array)
    if array == nil then return 0 end
    return math.max(0, math.floor(to_number(safe_call(0, function()
        return array:GetArrayNum()
    end), 0) or 0))
end

local function get_first_slot_from_array(array)
    local count = tarray_num(array)
    for index = 1, count do
        local slot = unwrap(safe_call(nil, function() return array[index] end))
        if valid(slot) then return slot end
    end
    return nil
end

local function get_paldex_index(record, database)
    if record == nil or not valid(record.parameter) or not valid(database) then
        return 999999
    end
    local character_id = safe_call(nil, function()
        return record.parameter:GetCharacterID()
    end)
    if character_id == nil then return 999999 end
    local index = to_number(safe_call(999999, function()
        return database:GetZukanIndex(character_id)
    end), 999999) or 999999
    if index < 0 then return 999999 end
    return math.floor(index)
end

local function clear_transient_palbox_state(reason)
    close_popup()
    clear_multi_selection(true)
    Ui.active_group_id = nil
    Ui.popup_pages = {}
    Ui.refresh_requested = true
    if refresh_visible_slots ~= nil then refresh_visible_slots() end
    update_header_labels()
    debug_log("Palbox transient state cleared: " .. tostring(reason or "unknown"))
end

local function set_horizontal_fill(slot)
    slot = unwrap(slot)
    if not valid(slot) then return end
    local size = safe_call(nil, function()
        local result = FSlateChildSize()
        result.Value = 1.0
        result.SizeRule = 1
        return result
    end)
    if size ~= nil then safe_call(nil, function() slot:SetSize(size) end) end
    safe_call(nil, function() slot:SetHorizontalAlignment(3) end)
    safe_call(nil, function() slot:SetVerticalAlignment(3) end)
end

local function inject_palbox_ui(palbox)
    palbox = unwrap(palbox)
    if not valid(palbox) then return false end
    local key = object_key(palbox)
    if key == nil then return false end
    if Ui.injected_key == key and valid(Ui.groups_button) and valid(Ui.assign_button) then
        return true
    end

    -- Runtime properties on nested Blueprint widgets are not always exposed
    -- through direct Lua field access. Resolve the stock list first, then use
    -- its real runtime parent as Canvas_PalBox. WBP_BoxPalListBase is optional
    -- for header injection and is resolved separately for badges/filtering.
    local box_list = resolve_box_list(palbox)
    local canvas = resolve_canvas(palbox, box_list)
    local box_base = resolve_box_base(box_list, palbox)
    if not valid(canvas) or not valid(box_list) then
        log_resolver_failure(palbox, canvas, box_list, box_base)
        return false
    end

    close_popup()
    Ui.palbox = palbox
    Ui.canvas = canvas
    Ui.box_list = box_list
    Ui.box_base = box_base
    Ui.box_list_slot = unwrap(safe_call(nil, function() return box_list.Slot end))
    Ui.button_actions = {}
    Ui.button_state = {}
    Ui.badge_widgets = {}

    local groups_button = create_common_button(
        palbox,
        tostring(Config.HeaderGroupsText or "Sort Groups"),
        { kind = "open_sort" }
    )
    local assign_button = create_common_button(
        palbox,
        tostring(Config.HeaderAssignText or "Add to Group"),
        { kind = "open_assign" }
    )
    if not valid(groups_button) or not valid(assign_button) then
        debug_log(string.format(
            "Failed to create header buttons | groups=%s assign=%s library=%s class=%s",
            tostring(valid(groups_button)),
            tostring(valid(assign_button)),
            tostring(valid(get_widget_blueprint_library())),
            tostring(valid(get_common_button_class(palbox)))
        ))
        return false
    end

    local origin_x = tonumber(Config.HeaderOriginX) or 50
    local origin_y = tonumber(Config.HeaderOriginY) or 20
    if Config.InstantPalboxSearchCompatibility == true then
        origin_y = origin_y
            + (tonumber(Config.InstantPalboxSearchHeaderYOffset) or -36)
    end
    local button_width = tonumber(Config.HeaderButtonWidth) or 180
    local button_height = tonumber(Config.HeaderButtonHeight) or 32
    local button_gap = tonumber(Config.HeaderButtonGap) or 4
    local list_width = get_widget_local_width(box_list)
    if list_width ~= nil then
        local fitted = math.floor((list_width - button_gap - 14) / 2)
        button_width = math.max(150, math.min(button_width, fitted))
        debug_log(string.format(
            "Header fitted to live Palbox width %.1f -> button width %d",
            list_width,
            button_width
        ))
    end

    local groups_slot = unwrap(safe_call(nil, function()
        return canvas:AddChildToCanvas(groups_button)
    end))
    local assign_slot = unwrap(safe_call(nil, function()
        return canvas:AddChildToCanvas(assign_button)
    end))
    if not valid(groups_slot) or not valid(assign_slot) then
        debug_log("Failed to add the Palbox Teams buttons to Canvas_PalBox")
        return false
    end

    safe_call(nil, function() groups_slot:SetPosition(make_vector2d(origin_x, origin_y)) end)
    safe_call(nil, function() groups_slot:SetSize(make_vector2d(button_width, button_height)) end)
    safe_call(nil, function() groups_slot:SetZOrder(950) end)

    safe_call(nil, function()
        assign_slot:SetPosition(make_vector2d(
            origin_x + button_width + button_gap,
            origin_y
        ))
    end)
    safe_call(nil, function() assign_slot:SetSize(make_vector2d(button_width, button_height)) end)
    safe_call(nil, function() assign_slot:SetZOrder(951) end)

    -- Make room above Palworld's original Box/Search/Sort row. FModel confirms
    -- WBP_BoxPalList is a direct child of Canvas_PalBox and its stock slot uses
    -- Left=30, Top=20, Right=30, Height=484.05716.
    if valid(Ui.box_list_slot) and Config.MoveOriginalPalboxDown ~= false then
        local offset = tonumber(Config.OriginalPalboxVerticalOffset) or 44
        -- The stock slot is horizontally stretched. SetPosition safely changes
        -- its left/top offsets, while SetSize would incorrectly replace its right
        -- margin with a width and can collapse the stock Palbox list.
        safe_call(nil, function()
            Ui.box_list_slot:SetPosition(make_vector2d(30, 20 + offset))
        end)
    end

    Ui.groups_button = groups_button
    Ui.assign_button = assign_button
    Ui.injected_key = key
    update_header_labels()
    refresh_visible_slots()
    log("Integrated Palbox UI injected with Sort Groups, Add to Group and custom group management")
    return true
end

local function find_active_palbox()
    if valid(Ui.palbox) and widget_visibility_score(Ui.palbox) >= 0 then
        return Ui.palbox
    end
    local objects = safe_call({}, function() return FindAllOf(PALBOX_CLASS_SHORT) end) or {}
    local found = nil
    local best_score = -100000
    for _, object in ipairs(objects) do
        object = unwrap(object)
        if valid(object) then
            local full_name = object_key(object) or ""
            if string.find(full_name, "Default__", 1, true) == nil then
                local score = widget_visibility_score(object)
                if score > best_score then
                    found = object
                    best_score = score
                end
            end
        end
    end
    return found
end

local function reset_ui_state()
    close_popup()
    Ui.palbox = nil
    Ui.canvas = nil
    Ui.box_list = nil
    Ui.box_base = nil
    Ui.box_list_slot = nil
    Ui.groups_button = nil
    Ui.assign_button = nil
    Ui.popup_parent = nil
    Ui.popup_buttons = {}
    Ui.popup_button_keys = {}
    Ui.popup_pages = {}
    Ui.active_group_id = nil
    Ui.button_actions = {}
    Ui.button_state = {}
    Ui.badge_widgets = {}
    Ui.injected_key = nil
    Ui.popup_total_buttons = 0
    Ui.was_visible = false
    Ui.refresh_requested = false
    Ui.pending_palbox = nil
    Ui.scan_requested = false
    -- Keep initial_discovery_done true after destruction. Any future Palbox
    -- instance is delivered by NotifyOnNewObject or the Construct hook, so a
    -- repeated global UObject search is unnecessary.
    clear_multi_selection(true)
end

local function try_register_ui_hooks()
    if UiHooksRegistered then return true end
    Retained.common_button_click = Retained.common_button_click or function(context)
        local button = unwrap(context)
        local action = button_action_for(button)
        if action == nil then return end
        local ok, error_message = pcall(function() handle_button_action(action) end)
        if not ok then log("Integrated button action failed: " .. tostring(error_message)) end
    end
    local click_ok, click_pre = pcall(function()
        return RegisterHook(COMMON_BUTTON_CLICK_FUNCTION, Retained.common_button_click)
    end)
    if not click_ok or click_pre == nil then return false end

    Retained.palbox_construct = Retained.palbox_construct or function(context)
        Ui.pending_palbox = unwrap(context)
        Ui.scan_requested = true
    end
    local palbox_construct_ok = pcall(function()
        RegisterHook(PALBOX_CONSTRUCT_FUNCTION, Retained.palbox_construct)
    end)
    debug_log("Palbox Construct hook: " .. tostring(palbox_construct_ok))

    Retained.box_list_construct = Retained.box_list_construct or function(context)
        Ui.scan_requested = true
    end
    local box_construct_ok = pcall(function()
        RegisterHook(BOX_LIST_CONSTRUCT_FUNCTION, Retained.box_list_construct)
    end)
    debug_log("WBP_BoxPalList Construct hook: " .. tostring(box_construct_ok))

    Retained.palbox_open = Retained.palbox_open or function(context)
        local palbox = unwrap(context)
        if valid(Ui.palbox) and object_key(palbox) ~= object_key(Ui.palbox) then return end
        clear_transient_palbox_state("AnmEvent_Open")
    end
    Retained.palbox_close = Retained.palbox_close or function(context)
        local palbox = unwrap(context)
        if valid(Ui.palbox) and object_key(palbox) ~= object_key(Ui.palbox) then return end
        clear_transient_palbox_state("AnmEvent_Close")
    end
    Retained.palbox_return_click = Retained.palbox_return_click or function(context)
        clear_transient_palbox_state("Return button")
    end
    pcall(function() RegisterHook(PALBOX_OPEN_FUNCTION, Retained.palbox_open) end)
    pcall(function() RegisterHook(PALBOX_CLOSE_FUNCTION, Retained.palbox_close) end)
    pcall(function() RegisterHook(PALBOX_RETURN_CLICK_FUNCTION, Retained.palbox_return_click) end)

    -- Try once during startup, then retry when the live group editor opens.
    -- The lazy retry matters because PalStorage can be unloaded at this point.
    CG.register_cancel_reset_guard_hook()

    Retained.palbox_destruct = Retained.palbox_destruct or function(context)
        local palbox = unwrap(context)
        if valid(Ui.palbox) and object_key(palbox) == object_key(Ui.palbox) then
            clear_transient_palbox_state("Destruct")
            reset_ui_state()
        end
    end
    pcall(function() RegisterHook(PALBOX_DESTRUCT_FUNCTION, Retained.palbox_destruct) end)

    Retained.palbox_slot_created = Retained.palbox_slot_created or function(context, button_param)
        Ui.refresh_requested = true
    end
    pcall(function()
        RegisterHook(PALBOX_SLOT_CREATED_FUNCTION, Retained.palbox_slot_created)
    end)

    Retained.palbox_slot_updated = Retained.palbox_slot_updated or function(context, button_param)
        local button = unwrap(button_param)
        local slot = find_slot_from_button(button)
        if valid(slot) and valid(button) then apply_slot_visual(slot, button) end
    end
    pcall(function()
        RegisterHook(PALBOX_SLOT_UPDATED_FUNCTION, Retained.palbox_slot_updated)
    end)

    UiHooksRegistered = true
    log("Integrated Palbox button hook registered")
    return true
end

local function register_ui_new_object_notification()
    if UiNotifyRegistered then return true end
    Retained.palbox_new_object = Retained.palbox_new_object or function(object)
        Ui.pending_palbox = unwrap(object)
        Ui.scan_requested = true
    end
    local ok, error_message = pcall(function()
        NotifyOnNewObject(PALBOX_CLASS_PATH, Retained.palbox_new_object)
    end)
    if ok then
        UiNotifyRegistered = true
        debug_log("Palbox new-object notification registered")
        return true
    end
    debug_log("Palbox new-object notification failed: " .. tostring(error_message))
    return false
end

local function start_ui_scan_loop()
    if UiLoopStarted then return end
    UiLoopStarted = true

    -- Retain the exact callback passed to ExecuteInGameThread. The previous
    -- build created a new anonymous callback every scan; UE4SS could collect
    -- that reference and remove the hook with "Ref was not function".
    Retained.ui_scan_game_thread = Retained.ui_scan_game_thread or function()
        local ok, error_message = pcall(function()
            try_register_ui_hooks()

            local palbox = nil
            if valid(Ui.pending_palbox) then
                palbox = Ui.pending_palbox
                Ui.pending_palbox = nil
                Ui.initial_discovery_done = true
            elseif valid(Ui.palbox) then
                -- After the first successful discovery, reuse the cached widget.
                -- This avoids a full FindAllOf scan every 350 ms.
                palbox = Ui.palbox
            elseif Ui.scan_requested == true or Ui.initial_discovery_done ~= true then
                -- One fallback discovery covers the rare case where the widget
                -- already existed before the notification and Construct hooks
                -- became available. Never poll globally while no Palbox exists.
                palbox = find_active_palbox()
                Ui.initial_discovery_done = true
            end

            if valid(palbox) then
                local visible = palbox_appears_open(palbox)
                if not visible then
                    if Ui.was_visible == true then
                        clear_transient_palbox_state("Palbox opacity closed")
                    end
                    Ui.was_visible = false
                else
                    if Ui.was_visible ~= true then
                        clear_transient_palbox_state("Palbox opacity opened")
                    end
                    Ui.was_visible = true
                    inject_palbox_ui(palbox)
                    if CG.editor.active == true and CG.editor.inline_input == true then
                        CG.update_group_editor_preview()
                        if CG.editor.focus_requested == true then
                            CG.focus_inline_group_editor()
                        end
                        -- Other Palbox UI mods may restore the native cancel
                        -- action when their own search field loses focus. Keep
                        -- Backspace reserved for this text field while editing.
                        CG.suspend_editor_cancel_action("editor active scan")
                    end
                    if Ui.refresh_requested == true or valid(Ui.groups_button) then
                        refresh_visible_slots()
                        Ui.refresh_requested = false
                    end
                end
            elseif Ui.palbox ~= nil then
                reset_ui_state()
            end
            Ui.scan_requested = false
        end)
        if not ok then debug_log("UI scan error: " .. tostring(error_message)) end
    end

    Retained.ui_scan_loop = Retained.ui_scan_loop or function()
        -- Before the first Palbox is created, stay fully idle after the hooks
        -- have registered. NotifyOnNewObject or Construct sets scan_requested
        -- and wakes the next scan. Do not touch UObjects from this async callback.
        local should_run = UiHooksRegistered ~= true
            or Ui.scan_requested == true
            or Ui.pending_palbox ~= nil
            or Ui.palbox ~= nil
        if should_run then
            ExecuteInGameThread(Retained.ui_scan_game_thread)
        end
        return false
    end
    LoopAsync(350, Retained.ui_scan_loop)
    debug_log("Event-woken Palbox UI scan loop started")
end

-- v0.2.20 has no delayed callback helper in its active code. F7 cooldown is
-- clock-based, and fast sorting is still sent as an immediate minimal burst.

-- Physical group sorting backend adapted from the user-provided PalboxSorter.
-- It does not retain slot IDs or Pal slot UObjects across replication updates.
-- Every swap freshly re-reads both slots, obtains fresh slot IDs, sends one native
-- RequestSwap_ToServer_Rep request, and verifies replication before continuing.
local GROUP_SORT_VERIFY_POLL_MS = 10
local GROUP_SORT_VERIFY_TIMEOUT_MS = 3000
local GROUP_SORT_NEXT_SWAP_MS = 100
local GROUP_SORT_FINAL_SETTLE_MS = 500
local GROUP_SORT_FULL_AUDIT_EVERY = 25
local GROUP_SORT_OPEN_CHECK_EVERY = 5
local GROUP_SORT_MAX_SWAPS = 2000

local GroupSortState = {
    running = false,
    token = 0,
}

local function group_sort_call(object, method, ...)
    object = unwrap(object)
    if object == nil then return false, "object is nil" end
    local args = { ... }
    return pcall(function()
        return object[method](object, table.unpack(args))
    end)
end

local function group_sort_find_all(class_name)
    local ok, result = pcall(function() return FindAllOf(class_name) end)
    if not ok then
        debug_log("FindAllOf failed for " .. tostring(class_name) .. ": " .. tostring(result))
        return {}
    end
    return result or {}
end

local function group_sort_collect_visible_slots()
    if not valid(Ui.box_base) then
        return nil, "The active Palbox list is not available."
    end
    local slot_map = safe_call(nil, function() return Ui.box_base.CurrentPalBoxSlotMap end)
    if slot_map == nil then
        return nil, "The active Palbox current slot map is unavailable."
    end

    local slots = {}
    local seen = {}
    local ok, error_message = pcall(function()
        slot_map:ForEach(function(slot_ref, button_ref)
            local slot = unwrap(slot_ref)
            if valid(slot) then
                local index = math.floor(to_number(safe_call(-1, function()
                    return slot:GetSlotIndex()
                end), -1) or -1)
                local name = object_key(slot)
                if index >= 0 and name ~= nil and seen[name] ~= true then
                    seen[name] = true
                    slots[#slots + 1] = { object = slot, index = index, name = name }
                end
            end
        end)
    end)
    if not ok then
        return nil, "Could not iterate the active Palbox slot map: " .. tostring(error_message)
    end
    if #slots == 0 then return nil, "The active Palbox page exposed no slots." end
    return slots, nil
end

local function group_sort_match_container(container, ui_slots)
    container = unwrap(container)
    if not valid(container) then return nil, nil end
    local ok_num, capacity = group_sort_call(container, "Num")
    capacity = ok_num and tonumber(unwrap(capacity)) or nil
    if capacity == nil or capacity < #ui_slots then return nil, nil end

    local score = 0
    for _, ui_slot in ipairs(ui_slots) do
        if ui_slot.index >= 0 and ui_slot.index < capacity then
            local ok_get, candidate = group_sort_call(container, "Get", ui_slot.index)
            candidate = unwrap(candidate)
            if ok_get and valid(candidate) and object_key(candidate) == ui_slot.name then
                score = score + 1
            end
        end
    end
    return score, capacity
end

local function group_sort_resolve_active_container(verbose)
    local ui_slots, slot_error = group_sort_collect_visible_slots()
    if ui_slots == nil then return nil, nil, slot_error end

    local matches = {}
    for number, container in ipairs(group_sort_find_all("PalIndividualCharacterContainer")) do
        container = unwrap(container)
        local score, capacity = group_sort_match_container(container, ui_slots)
        if score ~= nil and score > 0 then
            if verbose then
                debug_log(string.format(
                    "Group sort container candidate C%d capacity=%d matches=%d/%d",
                    number, capacity, score, #ui_slots
                ))
            end
            matches[#matches + 1] = {
                object = container,
                number = number,
                capacity = capacity,
                score = score,
            }
        end
    end

    table.sort(matches, function(a, b) return a.score > b.score end)
    if matches[1] == nil then
        return nil, nil, "No complete character container matched the visible Palbox."
    end
    if matches[2] ~= nil and matches[1].score == matches[2].score then
        return nil, nil, string.format(
            "The active Palbox container is ambiguous between C%d and C%d.",
            matches[1].number, matches[2].number
        )
    end
    if matches[1].score ~= #ui_slots then
        return nil, nil, string.format(
            "Active Palbox validation matched only %d of %d visible slots.",
            matches[1].score, #ui_slots
        )
    end

    log(string.format(
        "Physical group sort active Palbox confirmed: C%d capacity=%d matches=%d/%d",
        matches[1].number, matches[1].capacity, matches[1].score, #ui_slots
    ))
    return matches[1].object, matches[1].number, nil
end

local function group_sort_active_container_is_bound(expected_container)
    local ui_slots, slot_error = group_sort_collect_visible_slots()
    if ui_slots == nil then return false, slot_error end
    local score = group_sort_match_container(expected_container, ui_slots)
    if score ~= #ui_slots then
        return false, string.format(
            "active Palbox binding changed: matched %s/%d visible slots",
            tostring(score), #ui_slots
        )
    end
    return true, nil
end

local function group_sort_database()
    local contexts = { Ui.box_base, Ui.box_list, Ui.palbox }
    local utility = get_pal_utility()
    if not valid(utility) then return nil end
    for _, context in ipairs(contexts) do
        if valid(context) then
            local database = unwrap(safe_call(nil, function()
                return utility:GetDatabaseCharacterParameter(context)
            end))
            if valid(database) then return database end
        end
    end
    return nil
end

local function group_sort_inspect_container(container, container_number)
    container = unwrap(container)
    local ok_num, count = group_sort_call(container, "Num")
    count = ok_num and tonumber(unwrap(count)) or nil
    if count == nil or count <= 0 then return nil, "The Palbox capacity could not be read." end

    local database = group_sort_database()
    if not valid(database) then
        return nil, "The Palpedia database could not be resolved for Palpedia-number ordering."
    end

    local records = {}
    local slots = {}
    local tokens = {}
    local seen_ids = {}

    for index = 0, count - 1 do
        local ok_slot, slot = group_sort_call(container, "Get", index)
        slot = unwrap(slot)
        if not ok_slot or not valid(slot) then
            return nil, string.format("Palbox slot %d could not be read.", index)
        end
        slots[index] = slot

        local ok_empty, is_empty = group_sort_call(slot, "IsEmpty")
        if not ok_empty then
            return nil, string.format("Palbox slot %d could not be checked for emptiness.", index)
        end
        if not is_empty then
            local record = build_selected_record(slot)
            if record == nil or record.id == nil then
                return nil, string.format("Occupied Palbox slot %d has no stable individual ID.", index)
            end
            if seen_ids[record.id] == true then
                return nil, "Two occupied Palbox slots resolved to the same individual ID."
            end
            seen_ids[record.id] = true
            record.index = index
            record.paldex = get_paldex_index(record, database)
            records[#records + 1] = record
            tokens[index] = record.id
        end
    end

    return {
        object = container,
        number = container_number,
        capacity = count,
        records = records,
        slots = slots,
        tokens = tokens,
    }, nil
end

CG.collect_accessible_pal_records = function(container)
    container = unwrap(container)
    local ok_num, count = group_sort_call(container, "Num")
    count = ok_num and tonumber(unwrap(count)) or nil
    if count == nil or count <= 0 then
        return nil, "The active Palbox capacity could not be read."
    end

    local records = {}
    local seen = {}
    for index = 0, count - 1 do
        local ok_slot, slot = group_sort_call(container, "Get", index)
        slot = unwrap(slot)
        if ok_slot and valid(slot) then
            local ok_empty, is_empty = group_sort_call(slot, "IsEmpty")
            if ok_empty and not is_empty then
                local record = build_selected_record(slot)
                if record ~= nil and record.id ~= nil and seen[record.id] ~= true then
                    seen[record.id] = true
                    records[#records + 1] = {
                        id = tostring(record.id),
                        species = tostring(record.species or "Unknown Pal"),
                        level = math.floor(tonumber(record.level) or 0),
                        slot_index = index,
                    }
                end
            end
        end
    end
    return records, nil
end

CG.select_group_members = function(group_id)
    local group = get_group_by_id(group_id)
    if group == nil then
        notify("The selected group is not available")
        return false
    end
    local group_name = tostring(group.Name or group.Id)
    local total = count_group_members(group.Id)
    local container, _, resolve_error = group_sort_resolve_active_container(true)
    if not valid(container) then
        notify("Select Group could not read the active Palbox", resolve_error)
        return false
    end
    local accessible, inspect_error = CG.collect_accessible_pal_records(container)
    if accessible == nil then
        notify("Select Group could not read the active Palbox", inspect_error)
        return false
    end

    if CG.config_boolean("SelectGroupReplacesCurrentSelection", true) then
        clear_multi_selection(true)
    else
        rebuild_selection_order()
    end

    local found = 0
    local last = nil
    for _, record in ipairs(accessible) do
        local groups = Memberships[record.id]
        if groups ~= nil and groups[tostring(group.Id)] == true then
            found = found + 1
            Metadata[record.id] = {
                species = record.species,
                level = record.level,
            }
            if MultiSelected[record.id] == nil then
                MultiSelected[record.id] = record
                MultiSelectionOrder[#MultiSelectionOrder + 1] = record.id
            end
            last = MultiSelected[record.id]
        end
    end
    if last ~= nil then Selected = last end
    Ui.active_group_id = tostring(group.Id)
    Ui.refresh_requested = true

    if found == total then
        CG.notify_group_action(string.format(
            "Selected %d Pal%s from %s",
            found,
            found == 1 and "" or "s",
            group_name
        ))
    else
        CG.notify_group_action(string.format(
            "Selected %d of %d Pal%s from %s",
            found,
            total,
            total == 1 and "" or "s",
            group_name
        ))
    end
    return true
end

local function group_sort_build_desired(info, group_id)
    local group_records = {}
    local other_records = {}
    for _, record in ipairs(info.records) do
        local memberships = Memberships[record.id]
        if memberships ~= nil and memberships[tostring(group_id)] == true then
            group_records[#group_records + 1] = record
        else
            other_records[#other_records + 1] = record
        end
    end
    if #group_records == 0 then
        return nil, nil, "The selected group has no Pals in this Palbox."
    end

    local function less(a, b)
        if a.paldex ~= b.paldex then return a.paldex < b.paldex end
        if a.species ~= b.species then return tostring(a.species) < tostring(b.species) end
        return tostring(a.id) < tostring(b.id)
    end
    table.sort(group_records, less)
    table.sort(other_records, less)

    local ordered = {}
    for _, record in ipairs(group_records) do ordered[#ordered + 1] = record end
    for _, record in ipairs(other_records) do ordered[#ordered + 1] = record end

    local desired = {}
    local desired_by_target = {}
    for position, record in ipairs(ordered) do
        local target = position - 1
        desired[#desired + 1] = {
            target = target,
            token = record.id,
            label = record.species,
        }
        desired_by_target[target] = record.id
    end
    return desired, desired_by_target, nil, #group_records
end

local function group_sort_slot_token(slot)
    slot = unwrap(slot)
    if not valid(slot) then return "<INVALID>" end
    local ok_empty, is_empty = group_sort_call(slot, "IsEmpty")
    if ok_empty and is_empty then return "<EMPTY>" end
    local record = build_selected_record(slot)
    return record and record.id or "<INVALID>"
end

local function group_sort_slot_locked(slot)
    local ok, locked = group_sort_call(slot, "IsLocked")
    return ok and locked == true or false
end

local function group_sort_network_component()
    local seen = {}
    for _, class_name in ipairs({ "PalPlayerController", "BP_PalPlayerController_C" }) do
        for _, controller in ipairs(group_sort_find_all(class_name)) do
            controller = unwrap(controller)
            local name = object_key(controller) or tostring(controller)
            if valid(controller) and seen[name] ~= true then
                seen[name] = true
                local local_controller = safe_call(false, function()
                    return controller:IsLocalController()
                end)
                if local_controller ~= true then
                    local_controller = safe_call(false, function()
                        return controller:IsLocalPlayerController()
                    end)
                end
                if local_controller == true then
                    local transmitter = unwrap(safe_call(nil, function()
                        return controller.Transmitter
                    end))
                    if valid(transmitter) then
                        local component = unwrap(safe_call(nil, function()
                            return transmitter:GetCharacterContainer()
                        end))
                        if not valid(component) then
                            component = unwrap(safe_call(nil, function()
                                return transmitter.CharacterContainer
                            end))
                        end
                        if valid(component) then
                            log("Physical group sort network component confirmed")
                            return component
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function group_sort_copy_tokens(source, capacity)
    local result = {}
    for index = 0, capacity - 1 do result[index] = source[index] end
    return result
end

local function group_sort_count_mismatches(tokens, desired)
    local mismatches = 0
    for _, item in ipairs(desired) do
        if (tokens[item.target] or "<EMPTY>") ~= item.token then
            mismatches = mismatches + 1
        end
    end
    return mismatches
end

local function group_sort_build_lock_cache(slots, records, desired)
    local involved = {}
    for _, record in ipairs(records) do involved[record.index] = true end
    for _, item in ipairs(desired) do involved[item.target] = true end
    local locked = {}
    for index in pairs(involved) do
        local slot = slots[index]
        if not valid(slot) then
            return nil, string.format("Required Palbox slot %d is unavailable.", index)
        end
        locked[index] = group_sort_slot_locked(slot)
    end
    return locked, nil
end

local function group_sort_find_next_swap(tokens, slots, locked, capacity, desired, desired_by_target)
    for _, item in ipairs(desired) do
        local target = item.target
        local expected = item.token
        local target_now = tokens[target] or "<EMPTY>"
        if target_now ~= expected then
            if not valid(slots[target]) then
                return nil, string.format("Target Palbox slot %d is unavailable.", target)
            end
            if locked[target] then
                return nil, string.format("Target Palbox slot %d is locked.", target)
            end

            local source = nil
            local locked_source = nil
            for index = 0, capacity - 1 do
                if index ~= target and tokens[index] == expected then
                    local already_correct = desired_by_target[index] == expected
                    if not already_correct and valid(slots[index]) then
                        if locked[index] then
                            locked_source = locked_source or index
                        else
                            source = index
                            break
                        end
                    end
                end
            end
            if source == nil then
                if locked_source ~= nil then
                    return nil, string.format(
                        "The required source Pal is locked in slot %d.", locked_source
                    )
                end
                return nil, string.format("Could not locate the required Pal for target slot %d.", target)
            end

            return {
                source_index = source,
                target_index = target,
                source_before = tokens[source] or "<EMPTY>",
                target_before = target_now,
            }, nil
        end
    end
    return nil, nil
end

local function group_sort_preflight(tokens, slots, locked, capacity, desired, desired_by_target)
    local simulated = group_sort_copy_tokens(tokens, capacity)
    local swaps = 0
    while swaps < GROUP_SORT_MAX_SWAPS do
        local move, error_message = group_sort_find_next_swap(
            simulated, slots, locked, capacity, desired, desired_by_target
        )
        if move == nil then
            if error_message ~= nil then return false, error_message end
            return true, swaps
        end
        local source_before = simulated[move.source_index]
        simulated[move.source_index] = simulated[move.target_index]
        simulated[move.target_index] = source_before
        swaps = swaps + 1
    end
    return false, "The group sort exceeded its maximum safe swap plan."
end

local function group_sort_compare_state(live, expected_tokens)
    for index = 0, live.capacity - 1 do
        local actual = live.tokens[index] or "<EMPTY>"
        local expected = expected_tokens[index] or "<EMPTY>"
        if actual ~= expected then
            return false, string.format(
                "Palbox slot %03d changed unexpectedly during sorting.", index
            )
        end
    end
    return true, nil
end

local function group_sort_stop(message)
    if message ~= nil then log("Physical group sort stopped: " .. tostring(message)) end
    if message ~= nil then notify("Group sort stopped: " .. tostring(message)) end
    GroupSortState.running = false
end

local function group_sort_finish(group_name, swaps)
    GroupSortState.running = false
    Ui.refresh_requested = true
    refresh_visible_slots()
    notify(string.format("Sorted %s first (%d moves)", group_name, swaps))
    log(string.format("Physical group sort completed: %s first, %d verified moves", group_name, swaps))
end

start_group_sort = function(group_id)
    local now = os.clock()
    if Ui.sort_running == true then
        notify("A group sort is already running")
        return false
    end
    if GroupSortState.cooldown_until ~= nil and now < GroupSortState.cooldown_until then
        notify("Wait a moment before sorting again")
        return false
    end

    local group = get_group_by_id(group_id)
    if group == nil then
        notify("The selected group is not valid")
        return false
    end
    local group_name = tostring(group.Name or group.Id)

    Ui.sort_running = true
    local ok, error_message = pcall(function()
        log("Fast group-front sort requested: " .. group_name)

        local container, container_number, resolve_error = group_sort_resolve_active_container(true)
        if not valid(container) then
            error(resolve_error or "The active Palbox container could not be resolved.")
        end

        local initial, inspect_error = group_sort_inspect_container(container, container_number)
        if initial == nil then error(inspect_error) end

        local members = {}
        for _, record in ipairs(initial.records or {}) do
            local membership = Memberships[record.id]
            if membership ~= nil and membership[tostring(group_id)] == true then
                members[#members + 1] = record
            end
        end
        if #members == 0 then
            error("No Pals from " .. group_name .. " are present in this Palbox.")
        end

        table.sort(members, function(a, b)
            local ap = tonumber(a.paldex) or 2147483647
            local bp = tonumber(b.paldex) or 2147483647
            if ap ~= bp then return ap < bp end
            local an = tostring(a.species or a.name or "")
            local bn = tostring(b.species or b.name or "")
            if an ~= bn then return an < bn end
            return tostring(a.id) < tostring(b.id)
        end)

        -- Fast mode intentionally changes only the minimum number of positions
        -- needed to place group members at the front. It does not re-sort every
        -- non-group Pal, which is why a seven-member group normally needs no more
        -- than seven native swaps instead of hundreds.
        local current_tokens = group_sort_copy_tokens(initial.tokens, initial.capacity)
        local position_by_id = {}
        for index = 0, initial.capacity - 1 do
            local token = current_tokens[index]
            if token ~= nil then position_by_id[token] = index end
        end

        local plan = {}
        for target_index = 0, #members - 1 do
            local desired_id = members[target_index + 1].id
            local source_index = position_by_id[desired_id]
            if source_index == nil then
                error("A group member disappeared while the fast plan was being built.")
            end
            if source_index ~= target_index then
                local source_slot = initial.slots[source_index]
                local target_slot = initial.slots[target_index]
                if not valid(source_slot) or not valid(target_slot) then
                    error("A required source or target slot is unavailable.")
                end
                if group_sort_slot_locked(source_slot) or group_sort_slot_locked(target_slot) then
                    error(string.format(
                        "A required slot is locked (source %03d, target %03d).",
                        source_index, target_index
                    ))
                end

                plan[#plan + 1] = {
                    source_index = source_index,
                    target_index = target_index,
                }

                local displaced_id = current_tokens[target_index]
                current_tokens[target_index] = desired_id
                current_tokens[source_index] = displaced_id
                position_by_id[desired_id] = target_index
                if displaced_id ~= nil then position_by_id[displaced_id] = source_index end
            end
        end

        local max_moves = math.max(1, math.floor(tonumber(Config.FastBurstMaxMoves) or 64))
        if #plan > max_moves then
            error(string.format(
                "Fast sort needs %d swaps, above the configured safety limit of %d.",
                #plan, max_moves
            ))
        end
        if #plan == 0 then
            notify(group_name .. " is already at the front")
            log("Fast group-front sort: already sorted")
            return
        end

        local bound, binding_error = group_sort_active_container_is_bound(container)
        if not bound then error(binding_error) end

        local network = group_sort_network_component()
        if not valid(network) then
            error("The local character-container network component was not found.")
        end

        log(string.format(
            "Fast group-front burst plan: group=%s members=%d swaps=%d capacity=%d",
            group_name, #members, #plan, initial.capacity
        ))

        local sent = 0
        for _, move in ipairs(plan) do
            -- Slot IDs identify positions. Each ID is obtained immediately before
            -- its single use and is never retained by a delayed callback.
            local source_ok, source_slot = group_sort_call(container, "Get", move.source_index)
            local target_ok, target_slot = group_sort_call(container, "Get", move.target_index)
            source_slot = unwrap(source_slot)
            target_slot = unwrap(target_slot)
            if not source_ok or not target_ok or not valid(source_slot) or not valid(target_slot) then
                error("A planned slot could not be freshly read before the burst.")
            end
            if group_sort_slot_locked(source_slot) or group_sort_slot_locked(target_slot) then
                error("A planned source or target slot became locked before the burst.")
            end

            local source_id_ok, source_slot_id = group_sort_call(source_slot, "GetSlotId")
            local target_id_ok, target_slot_id = group_sort_call(target_slot, "GetSlotId")
            if not source_id_ok or not target_id_ok
                or source_slot_id == nil or target_slot_id == nil then
                error("Fresh slot IDs could not be obtained for the fast burst.")
            end

            local rpc_ok, rpc_error = group_sort_call(
                network, "RequestSwap_ToServer_Rep", source_slot_id, target_slot_id
            )
            if not rpc_ok then
                error("Native swap request failed: " .. tostring(rpc_error))
            end
            sent = sent + 1
        end

        GroupSortState.cooldown_until = os.clock() + 2.0
        Ui.refresh_requested = true
        notify(string.format("Fast sorted %s first (%d swaps sent)", group_name, sent))
        log(string.format(
            "Fast group-front burst sent successfully: %s first, %d native swaps",
            group_name, sent
        ))
    end)

    Ui.sort_running = false
    if not ok then
        notify("Group sort stopped: " .. tostring(error_message))
        log("Fast group-front sort stopped: " .. tostring(error_message))
        return false
    end
    return true
end

local function load_class(path)
    local class = safe_call(nil, function() return StaticFindObject(path) end)
    if valid(class) then return class end
    safe_call(nil, function() LoadAsset(path); return true end)
    return unwrap(safe_call(nil, function() return StaticFindObject(path) end))
end

local function get_local_player_pawn()
    local controllers = safe_call({}, function() return FindAllOf("PlayerController") end) or {}
    for _, controller in ipairs(controllers) do
        controller = unwrap(controller)
        if valid(controller) and safe_call(false, function()
            return controller:IsLocalPlayerController()
        end) == true then
            local pawn = unwrap(safe_call(nil, function() return controller.Pawn end))
            if valid(pawn) then return pawn end
        end
    end
    return nil
end


CG.native_clear_state = function()
    CG.native.active = false
    CG.native.mode = nil
    CG.native.group_id = nil
    CG.native.initial_text = ""
    CG.native.assign_selected = false
    CG.native.selected_records = nil
    CG.native.parameter_key = nil
    CG.native.widget_key = nil
    CG.native.commit_started = false
    CG.native.committed = false
end

CG.native_context_matches = function(context)
    context = unwrap(context)
    if CG.native.active ~= true or not valid(context) then return false end

    local context_key = object_key(context)
    if CG.native.widget_key ~= nil and context_key == CG.native.widget_key then
        return true
    end

    local parameter = unwrap(safe_call(nil, function() return context:GetParam() end))
    local parameter_key = object_key(parameter)
    if CG.native.parameter_key ~= nil and parameter_key == CG.native.parameter_key then
        return true
    end

    return context_key ~= nil
        and context_key:find("WBP_Ingame_Signboard_TextInput_C", 1, true) ~= nil
end

CG.native_text_from_widget = function(context)
    context = unwrap(context)
    if not valid(context) then return "" end
    local editable = unwrap(safe_call(nil, function()
        return context.PalMultiLineEditableTextBox_48
    end))
    if not valid(editable) then
        editable = find_named_widget(context, "PalMultiLineEditableTextBox_48")
    end
    if not valid(editable) then return "" end
    return value_to_string(safe_call(nil, function() return editable:GetText() end), "")
end

CG.apply_native_editor_labels = function(context)
    context = unwrap(context)
    if not valid(context) or CG.native_context_matches(context) ~= true then return end

    CG.native.widget_key = object_key(context)
    local title = CG.native.mode == "rename" and "Rename Group" or "Create Group"
    local title_widget = find_named_widget(context, "Text_Head")
    local description_widget = find_named_widget(context, "Text_Head_1")
    local confirm_button = unwrap(safe_call(nil, function() return context.WBP_CommonButton end))
    if not valid(confirm_button) then
        confirm_button = find_named_widget(context, "WBP_CommonButton")
    end

    if valid(title_widget) then
        safe_call(nil, function() title_widget:SetText(make_ftext(title)) end)
    end
    if valid(description_widget) then
        safe_call(nil, function()
            description_widget:SetText(make_ftext("Type a group name and press Save"))
        end)
    end
    if valid(confirm_button) then set_button_text(confirm_button, "Save") end
end

CG.ensure_native_group_editor_hooks = function()
    if CG.native.hooks_registered == true then return true end

    safe_call(nil, function()
        LoadAsset(CG.native.widget_asset_path)
        return true
    end)

    -- Blueprint functions use a single after-hook callback in UE4SS. The old
    -- v0.3.1 code tried to hook the confirm-button delegate directly, but
    -- RegisterHook cannot hook delegate functions. Instead, read OutText when
    -- the native Signboard input widget closes. Confirm writes OutText; cancel
    -- leaves it empty.
    Retained.native_group_editor_setup =
        Retained.native_group_editor_setup or function(context)
            if CG.native_context_matches(context) ~= true then return end
            local widget = unwrap(context)
            safe_call(nil, function()
                widget.MaxTextLength = math.max(
                    3,
                    math.floor(tonumber(Config.CustomGroupMaxNameLength) or 20)
                )
                widget.MaxTextLineNum = 1
            end)
            CG.apply_native_editor_labels(widget)
            debug_log("Native keyboard group-name window opened")
        end

    Retained.native_group_editor_closed =
        Retained.native_group_editor_closed or function(context)
            if CG.native_context_matches(context) ~= true then return end

            local parameter = unwrap(safe_call(nil, function()
                return context:GetParam()
            end))
            local typed_text = ""
            if valid(parameter) then
                typed_text = value_to_string(safe_call("", function()
                    return parameter.OutText
                end), "")
            end

            -- OutText is written only by the native confirm action. Empty text
            -- therefore means the player cancelled or closed the window.
            if typed_text ~= "" then
                CG.editor.active = true
                CG.editor.mode = CG.native.mode
                CG.editor.group_id = CG.native.group_id
                CG.editor.text = typed_text
                CG.editor.assign_selected = CG.native.assign_selected == true
                CG.editor.preview_button = nil

                CG.save_group_editor(CG.native.selected_records)
                if CG.editor.active == false then
                    log("Native keyboard group name accepted: " .. tostring(typed_text))
                else
                    -- Validation failed. The native window is already closing,
                    -- so return to the safe button editor with the typed text.
                    local mode = CG.native.mode
                    local group_id = CG.native.group_id
                    local assign_selected = CG.native.assign_selected == true
                    close_popup()
                    CG.native_clear_state()
                    local native_setting = Config.UseNativeKeyboardInput
                    Config.UseNativeKeyboardInput = false
                    CG.open_group_editor(mode, group_id, assign_selected)
                    Config.UseNativeKeyboardInput = native_setting
                    CG.editor.text = typed_text
                    CG.update_group_editor_preview()
                    return
                end
            else
                debug_log("Native keyboard group-name window cancelled")
            end

            CG.native_clear_state()
            debug_log("Native keyboard group-name window closed")
        end

    local setup_ok, setup_id = pcall(function()
        return RegisterHook(
            CG.native.setup_function,
            Retained.native_group_editor_setup
        )
    end)
    local closed_ok, closed_id = pcall(function()
        return RegisterHook(
            CG.native.closed_function,
            Retained.native_group_editor_closed
        )
    end)

    CG.native.hooks_registered = setup_ok and setup_id ~= nil
        and closed_ok and closed_id ~= nil
    if CG.native.hooks_registered ~= true then
        log("Native keyboard hooks were unavailable; the button keyboard will be used")
        return false
    end

    debug_log("Native keyboard hooks registered")
    return true
end

CG.try_open_native_group_editor = function(mode, group_id, assign_selected)
    if Config.UseNativeKeyboardInput == false then return false end

    local initial_text = ""
    if mode == "rename" then
        local group = get_group_by_id(group_id)
        if group == nil or group.UserCreated ~= true then
            notify("Only in-game custom groups can be renamed")
            return true
        end
        initial_text = tostring(group.Name or "")
    elseif #CG.groups >= math.max(
        1,
        math.floor(tonumber(Config.MaxCustomGroups) or 12)
    ) then
        notify("The maximum number of custom groups has been reached")
        return true
    end

    if CG.ensure_native_group_editor_hooks() ~= true then return false end

    local pawn = get_local_player_pawn()
    if not valid(pawn) then
        log("Native keyboard input could not find the local player")
        return false
    end
    local utility = get_pal_utility()
    local hud = valid(utility) and unwrap(safe_call(nil, function()
        return utility:GetHUDService(pawn)
    end)) or nil
    if not valid(hud) then
        log("Native keyboard input could not find PalHUDService")
        return false
    end

    local widget_class = load_class(CG.native.widget_class_path)
    if not valid(widget_class) then
        safe_call(nil, function()
            LoadAsset(CG.native.widget_asset_path)
            return true
        end)
        widget_class = load_class(CG.native.widget_class_path)
    end
    local parameter_class = load_class(CG.native.parameter_class_path)
    if not valid(widget_class) or not valid(parameter_class) then
        log("Native keyboard widget or dispatch parameter class was unavailable")
        return false
    end

    local parameter = unwrap(safe_call(nil, function()
        return hud:CreateDispatchParameterForK2Node(pawn, parameter_class)
    end))
    if not valid(parameter) then
        log("Native keyboard dispatch parameter could not be created")
        return false
    end

    safe_call(nil, function() parameter.InText = initial_text end)
    safe_call(nil, function() parameter.OutText = "" end)

    local snapshot = {}
    if assign_selected == true then
        for _, record in ipairs(selected_records()) do
            snapshot[#snapshot + 1] = {
                id = tostring(record.id),
                species = tostring(record.species or "Unknown Pal"),
                level = math.floor(tonumber(record.level) or 0),
            }
        end
    end

    close_popup()
    CG.native.active = true
    CG.native.mode = mode
    CG.native.group_id = group_id
    CG.native.initial_text = initial_text
    CG.native.assign_selected = assign_selected == true
    CG.native.selected_records = snapshot
    CG.native.parameter_key = object_key(parameter)
    CG.native.widget_key = nil
    CG.native.commit_started = false
    CG.native.committed = false

    local pushed = safe_call(false, function()
        hud:Push(widget_class, parameter)
        return true
    end)
    if not pushed then
        CG.native_clear_state()
        log("PalHUDService.Push could not open native keyboard input")
        return false
    end

    Retained.native_group_editor_parameters =
        Retained.native_group_editor_parameters or {}
    Retained.native_group_editor_parameters[
        #Retained.native_group_editor_parameters + 1
    ] = parameter
    if #Retained.native_group_editor_parameters > 4 then
        table.remove(Retained.native_group_editor_parameters, 1)
    end

    log("Native keyboard group-name input dispatched")
    return true
end


CG.handle_physical_group_editor_key = function(action, value)
    if CG.editor.active ~= true or Ui.popup_mode ~= "group_editor" then return end

    if action == "character" then
        CG.append_group_editor_character(value)
    elseif action == "space" then
        if CG.editor.text ~= "" and CG.editor.text:sub(-1) ~= " " then
            CG.append_group_editor_character(" ")
        end
    elseif action == "backspace" then
        if #CG.editor.text > 0 then
            CG.editor.text = CG.editor.text:sub(1, -2)
            CG.update_group_editor_preview()
        end
    elseif action == "clear" then
        CG.editor.text = ""
        CG.update_group_editor_preview()
    elseif action == "save" then
        CG.save_group_editor()
    elseif action == "cancel" then
        close_popup()
    end
end

CG.register_physical_group_keyboard = function()
    if Config.UsePhysicalKeyboardInput == false then
        log("Physical keyboard group-name input disabled in config")
        return false
    end
    if CG.physical_keyboard_registered == true then return true end
    if Key == nil or RegisterKeyBind == nil then
        log("Physical keyboard group-name input is unavailable")
        return false
    end

    local bindings = {}
    for code = string.byte("A"), string.byte("Z") do
        local character = string.char(code)
        bindings[#bindings + 1] = { character, "character", character }
    end
    local digit_keys = {
        { "ZERO", "0" }, { "ONE", "1" }, { "TWO", "2" },
        { "THREE", "3" }, { "FOUR", "4" }, { "FIVE", "5" },
        { "SIX", "6" }, { "SEVEN", "7" }, { "EIGHT", "8" },
        { "NINE", "9" },
    }
    for _, definition in ipairs(digit_keys) do
        bindings[#bindings + 1] = { definition[1], "character", definition[2] }
    end
    bindings[#bindings + 1] = { "SPACE", "space" }
    bindings[#bindings + 1] = { "BACKSPACE", "backspace" }
    bindings[#bindings + 1] = { "DEL", "clear" }
    bindings[#bindings + 1] = { "RETURN", "save" }
    bindings[#bindings + 1] = { "ESCAPE", "cancel" }
    bindings[#bindings + 1] = { "OEM_MINUS", "character", "-" }

    local registered = 0
    for _, binding in ipairs(bindings) do
        local key_name = tostring(binding[1])
        local action = tostring(binding[2])
        local value = binding[3]
        local key = Key[key_name]
        if key ~= nil then
            local retained_name = "group_editor_key_" .. key_name
            local game_thread_name = retained_name .. "_game_thread"
            Retained[game_thread_name] = function()
                CG.handle_physical_group_editor_key(action, value)
            end
            Retained[retained_name] = function()
                local ok, error_message = pcall(function()
                    ExecuteInGameThread(Retained[game_thread_name])
                end)
                if not ok then
                    log("Physical keyboard input dispatch failed: " .. tostring(error_message))
                end
            end
            local ok = pcall(function()
                RegisterKeyBind(key, Retained[retained_name])
            end)
            if ok then registered = registered + 1 end
        end
    end

    CG.physical_keyboard_registered = registered >= 31
    if CG.physical_keyboard_registered then
        log(string.format(
            "Physical keyboard group-name input registered (%d keys)",
            registered
        ))
        return true
    end

    log(string.format(
        "Physical keyboard group-name input registration incomplete (%d keys)",
        registered
    ))
    return false
end

local function get_base_camp_at(manager, location)
    local camp = unwrap(safe_call(nil, function()
        return manager:GetInRangedBaseCamp(location, 0.0)
    end))
    if valid(camp) then return camp end
    local x, y, z = nil, nil, nil
    pcall(function() x, y, z = location.X, location.Y, location.Z end)
    if x ~= nil then
        camp = unwrap(safe_call(nil, function()
            return manager:GetInRangedBaseCamp({ X = x, Y = y, Z = z }, 0.0)
        end))
    end
    return valid(camp) and camp or nil
end

local function snapshot_guid(guid)
    guid = unwrap(guid)
    if guid == nil then return nil end
    local result = {}
    for _, field_name in ipairs({ "A", "B", "C", "D" }) do
        local ok, value = pcall(function() return guid[field_name] end)
        if not ok or value == nil then return nil end
        result[field_name] = value
    end
    if tostring(result.A) == "0" and tostring(result.B) == "0"
        and tostring(result.C) == "0" and tostring(result.D) == "0" then
        return nil
    end
    return result
end

local function copy_guid_property(target, property_name, source)
    if not valid(target) or type(source) ~= "table" then return false end
    local ok_target, target_guid = pcall(function() return target[property_name] end)
    if not ok_target or target_guid == nil then return false end
    target_guid = unwrap(target_guid)
    for _, field_name in ipairs({ "A", "B", "C", "D" }) do
        local value = source[field_name]
        if value == nil then return false end
        local ok_set = pcall(function() target_guid[field_name] = value end)
        if not ok_set then return false end
    end
    return true
end

local function load_pal_storage_menu_class()
    local class = unwrap(safe_call(nil, function()
        return StaticFindObject(PAL_STORAGE_WIDGET_CLASS_PATH)
    end))
    if valid(class) then return class end
    safe_call(nil, function()
        LoadAsset(PAL_STORAGE_WIDGET_ASSET_PATH)
        return true
    end)
    class = unwrap(safe_call(nil, function()
        return StaticFindObject(PAL_STORAGE_WIDGET_CLASS_PATH)
    end))
    return valid(class) and class or nil
end

local function finish_remote_open_attempt(success)
    RemoteOpenState.in_progress = false
    if success then
        local cooldown_ms = math.max(0, tonumber(Config.OpenCooldownMs) or 1200)
        RemoteOpenState.cooldown_until = os.clock() + (cooldown_ms / 1000.0)
    end
end

local function open_palbox_remotely()
    local key_name = string.upper(tostring(Config.OpenPalboxHotkey or "F7"))
    log(key_name .. " pressed: open Palbox from current base")

    local now = os.clock()
    if RemoteOpenState.in_progress
        or now < (tonumber(RemoteOpenState.cooldown_until) or 0.0) then
        log("Remote Palbox request ignored: wait a moment before reopening")
        return
    end

    local pawn = get_local_player_pawn()
    if not valid(pawn) then log("Local player pawn was not found"); return end
    local utility = get_pal_utility()
    if not valid(utility) then log("PalUtility was not found"); return end
    local hud = unwrap(safe_call(nil, function() return utility:GetHUDService(pawn) end))
    if not valid(hud) then log("HUD service was not found"); return end

    if safe_call(false, function() return hud:IsAnyOverlayUIActive() end) == true then
        log("Another menu is open. Close it before using the Palbox hotkey.")
        return
    end

    local manager = unwrap(safe_call(nil, function()
        return utility:GetBaseCampManager(pawn)
    end))
    if not valid(manager) then log("Base camp manager was not found"); return end
    local location = safe_call(nil, function() return pawn:K2_GetActorLocation() end)
    if location == nil then log("Player location was not available"); return end
    local camp = get_base_camp_at(manager, location)
    if not valid(camp) then log("You are not standing inside a base"); return end

    -- Snapshot reflected FGuid wrappers while their owning base object is live.
    local base_camp_id = snapshot_guid(safe_call(nil, function() return camp:GetId() end))
    local owner_id = snapshot_guid(safe_call(nil, function()
        return camp:GetOwnerMapObjectInstanceId()
    end))
    if base_camp_id == nil or owner_id == nil then
        log("Current base IDs could not be read")
        return
    end

    local parameter_class = load_class(PALBOX_PARAMETER_CLASS_PATH)
    if not valid(parameter_class) then log("Palbox dispatch parameter class was not found"); return end
    local parameter = unwrap(safe_call(nil, function()
        return hud:CreateDispatchParameterForK2Node(pawn, parameter_class)
    end))
    if not valid(parameter) then log("Palbox dispatch parameter could not be created"); return end

    if not copy_guid_property(parameter, "BaseCampId", base_camp_id)
        or not copy_guid_property(parameter, "OwnerMapObjectInstanceId", owner_id) then
        log("Current base information could not be copied into the Palbox request")
        return
    end

    local widget_class = load_pal_storage_menu_class()
    if not valid(widget_class) then
        log("WBP_PalStorageMenu class could not be loaded")
        return
    end

    RemoteOpenState.sequence = RemoteOpenState.sequence + 1
    local sequence = RemoteOpenState.sequence
    RemoteOpenState.in_progress = true

    local pushed = safe_call(false, function()
        hud:Push(widget_class, parameter)
        return true
    end)
    if not pushed then
        log("Remote Palbox open failed: PalHUDService.Push was unavailable")
        finish_remote_open_attempt(false)
        return
    end

    -- Keep the native dispatch object alive while Palworld asynchronously builds
    -- the storage menu. Do not retain HUD, player, camp, or widget UObjects.
    Retained.remote_parameters = Retained.remote_parameters or {}
    Retained.remote_parameters[#Retained.remote_parameters + 1] = parameter
    if #Retained.remote_parameters > 4 then table.remove(Retained.remote_parameters, 1) end

    log("Remote Palbox dispatched through WBP_PalStorageMenu")
    -- Push has returned and the parameter is retained above. Release the
    -- in-progress flag immediately and enforce only a clock-based cooldown.
    -- No delayed Lua callback is created, so F7 remains registered after close.
    finish_remote_open_attempt(true)
end

local function register_hotkey(key_name, callback_name, callback)
    if key_name == nil or key_name == false or tostring(key_name) == "" then
        log(callback_name .. " hotkey disabled")
        return false
    end
    local normalized = string.upper(tostring(key_name))
    local key = Key and Key[normalized] or nil
    if key == nil then
        log("Invalid " .. callback_name .. " hotkey: " .. normalized)
        return false
    end

    local game_thread_name = callback_name .. "_GameThread"
    Retained[game_thread_name] = function()
        local ok, callback_error = pcall(callback)
        if not ok then
            log(callback_name .. " failed: " .. tostring(callback_error))
        end
    end
    Retained[callback_name] = function()
        local dispatched, error_message = pcall(function()
            ExecuteInGameThread(Retained[game_thread_name])
        end)
        if not dispatched then
            log(callback_name .. " dispatch failed: " .. tostring(error_message))
        end
    end

    local ok, error_message = pcall(function()
        RegisterKeyBind(key, Retained[callback_name])
    end)
    if not ok then
        log(callback_name .. " registration failed: " .. tostring(error_message))
        return false
    end
    log(callback_name .. " hotkey registered: " .. normalized)
    return true
end

local function id_from_any(value)
    value = unwrap(value)
    if type(value) == "string" then return value end
    if not valid(value) then return nil end
    local direct = individual_id_key(value)
    if direct ~= nil then return direct end
    local handle = get_handle_from_slot(value)
    if valid(handle) then return individual_id_key(handle) end
    return nil
end

_G.PalboxTeamsAPI = {
    Version = VERSION,
    GetPalId = id_from_any,
    IsMember = function(value, group_id)
        local id = id_from_any(value)
        return id ~= nil and Memberships[id] ~= nil
            and Memberships[id][tostring(group_id)] == true
    end,
    GetGroups = function(value)
        local id = id_from_any(value)
        if id == nil then return {} end
        return group_names_for_pal(id)
    end,
    GetGroupIds = function(value)
        local id = id_from_any(value)
        local result = {}
        if id == nil then return result end
        for _, group in ipairs(Config.Groups or {}) do
            if Memberships[id] ~= nil
                and Memberships[id][tostring(group.Id)] == true then
                result[#result + 1] = tostring(group.Id)
            end
        end
        return result
    end,
    GetSelectedCount = function()
        return selected_count()
    end,
    RefreshUI = function()
        return refresh_visible_slots()
    end,
    GetPalProtectionStatus = function(value, action_type)
        local id = id_from_any(value)
        return CG.get_pal_protection_status(id, action_type)
    end,
    FilterProtectedPalsFromAction = function(entries, action_type, options)
        return CG.filter_protected_pals_from_action(entries, action_type, options)
    end,
    GetExternalBadgeText = function(value)
        local id = id_from_any(value)
        return id ~= nil and CG.external_badge_text(id) or ""
    end,
    NotifyProtection = function(primary, secondary)
        return CG.notify_protection(primary, secondary)
    end,
    GetProtectionConfiguration = function()
        return {
            EnableGroupProtection =
                CG.config_boolean("EnableGroupProtection", true),
            EnableProtectionOverride =
                CG.config_boolean("EnableProtectionOverride", true),
            ProtectionOverrideKey = CG.protection_override_key(),
            RequireProtectionOverrideConfirmation =
                CG.config_boolean("RequireProtectionOverrideConfirmation", true),
            ShowProtectionLockIcon =
                CG.config_boolean("ShowProtectionLockIcon", true),
            ShowProtectionReason =
                CG.config_boolean("ShowProtectionReason", true),
            ShowProtectionNotifications =
                CG.config_boolean("ShowProtectionNotifications", true),
            ExternalBadgeMode = CG.external_badge_mode(),
        }
    end,
    IsProtectedFromCondensing = function(value)
        local id = id_from_any(value)
        local status = CG.get_pal_protection_status(id, "Condensing")
        return status.IsProtected, status.PrimaryProtectingGroup
    end,
    IsProtectedFromCondensation = function(value)
        local id = id_from_any(value)
        local status = CG.get_pal_protection_status(id, "Condensing")
        return status.IsProtected, status.PrimaryProtectingGroup
    end,
}

log(string.format("Loading %s v%s", MOD_NAME, VERSION))
log("v1.3 Phase 1: per-group protection data, safe lookup/filter API and Palbox locks")
CG.load_custom_groups()
load_data()
register_selection_hooks()
register_hud_hook()
register_ui_new_object_notification()
try_register_ui_hooks()
start_ui_scan_loop()
CG.register_physical_group_keyboard()

register_hotkey(
    Config.OpenPalboxHotkey or "F7",
    "OpenPalboxFromBase",
    open_palbox_remotely
)

log("Ready. Stable CTRL selection, Q/E text focus, F7 access and Palbox-close cleanup are preserved")
