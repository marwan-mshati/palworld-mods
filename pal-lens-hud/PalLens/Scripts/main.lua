local UEHelpers = require("UEHelpers")
local TargetReader = require("target_reader")
local DataReader = require("pal_data_reader")
local Renderer = require("ui_renderer")

local VERSION = "1.0"
local MOD = "[Pal Lens v" .. VERSION .. "]"

local DEFAULTS = {
    Enabled = true,
    Display = {
        DisplayMode = "Always",
        HoldKey = "LeftAlt",
        DisplayModeCycleKey = "F6",
        PositionDiagnosticKey = "F4",
        AimKey = "RightMouseButton",
        SettingsKey = "F5",
        ShowDisplayModeNotification = true,
        RememberDisplayMode = true,
        ControllerInputEnabled = false,
        RequireAimInput = false,
        EnableADSReacquisitionDiagnostics = false,
        MaximumDetectionDistance = 3500,
        LostTargetHideDelay = 0.65,
        FadeInDuration = 0.16,
        FadeOutDuration = 0.28,
    },
    Position = {
        PanelPositionMode = "AboveTarget",
        DebugForceFixedPosition = false,
        EnableVisibilityDiagnostics = false,
        AboveTargetFallbackToFixed = true,
        AboveTargetVerticalOffset = 40,
        PositionSmoothing = true,
        PositionSmoothingSpeed = 14,
        StaticPositionX = 30 / 2560,
        StaticPositionY = 90 / 1440,
        PanelPositionX = 30,
        PanelPositionY = 90,
        TargetOffsetX = 0,
        TargetOffsetY = 0,
        InterfaceScale = 1.00,
        PanelWidth = 410,
        PanelReferenceWidth = 410,
        ScreenEdgePadding = 20,
    },
    Responsive = {
        ReferenceResolutionWidth = 2560,
        ReferenceResolutionHeight = 1440,
        AutomaticResolutionScaling = true,
        MinimumResolutionScale = 0.75,
        MaximumResolutionScale = 1.35,
    },
    Appearance = {
        BackgroundColor = { R = 0.035, G = 0.050, B = 0.075, A = 1.00 },
        BackgroundOpacity = 0.95,
        SectionBackgroundOpacity = 0.28,
        BorderColor = { R = 0.31, G = 0.39, B = 0.48, A = 0.90 },
        AccentMode = "Element",
        CustomAccentColor = { R = 0.20, G = 0.78, B = 0.92, A = 1.00 },
        PrimaryTextColor = { R = 0.96, G = 0.98, B = 1.00, A = 1.00 },
        SecondaryTextColor = { R = 0.66, G = 0.72, B = 0.79, A = 1.00 },
        HeaderFontSize = 0.95,
        BodyFontSize = 0.72,
        BodyFontScale = 1.00,
        SmallFontSize = 0.56,
        IconSize = 22,
        WorkIconSize = 20,
        SectionSpacing = 4,
        RowSpacing = 2,
        ShowPassiveRankIcons = true,
        ShowPassiveRankFrame = true,
        PassiveRankIconScale = 1.00,
        PassiveRankBadgeScale = 1.15,
        PassiveNameColorMode = "Original",
    },
    Content = {
        LayoutMode = "Detailed",
        ShowHealth = true,
        ShowStats = true,
        ShowIVs = true,
        ShowIVBonusPercent = false,
        ShowPassives = true,
        ShowActiveSkills = true,
        ShowWorkSuitability = true,
        ShowDrops = true,
        ShowCaptureProgress = true,
        ShowCaptureCount = true,
        ShowOwnedCount = true,
        ShowAlphaCount = false,
        ShowLuckyCount = true,
        AnalyzeHumanNPCs = false,
        AnalyzeBasePals = false,
        ShowPalPortrait = true,
        ShowDropIcons = false,
        DropIconFailureMode = "TextOnly",
        ShowElementIcons = true,
        ShowWorkIcons = true,
        ShowUnavailableFields = false,
        ShowGender = true,
        CompactWorkNames = false,
        WorkLayout = "Auto",
        ShowCompactFooter = true,
        HideGuaranteedDropChance = true,
        AlwaysShowZeroCounts = false,
        MaximumPassiveRows = 4,
        MaximumActiveSkillRows = 3,
        MaximumDropRows = 10,
    },
    IV = {
        BadIVMaximum = 29,
        GoodIVMinimum = 70,
        BadIVColor = { R = 0.96, G = 0.27, B = 0.25, A = 1.00 },
        NeutralIVColor = { R = 0.98, G = 0.78, B = 0.22, A = 1.00 },
        GoodIVColor = { R = 0.28, G = 0.90, B = 0.49, A = 1.00 },
        PerfectIVColor = { R = 0.25, G = 0.91, B = 1.00, A = 1.00 },
        IVSeparator = " / ",
        IVNumberFormat = "%d",
    },
    Reveal = {
        MinimumCaptureCountForIVs = 0,
        MinimumCaptureCountForPassives = 0,
        MinimumCaptureCountForActiveSkills = 0,
        MinimumCaptureCountForWorkSuitability = 0,
        MinimumCaptureCountForDrops = 0,
    },
    Performance = {
        DataRefreshInterval = 0.75,
        TargetRefreshInterval = 0.10,
        OwnershipCacheSeconds = 5.0,
        DebugLogging = false,
    },
}

_G.__PAL_LENS_RUNTIME = _G.__PAL_LENS_RUNTIME or {
    generation = 0,
    hud_hook_registered = false,
    lifecycle_hook_registered = false,
    mcm_hook_attempted = false,
    registered_keys = {},
}
local Runtime = _G.__PAL_LENS_RUNTIME
Runtime.generation = Runtime.generation + 1
local GENERATION = Runtime.generation

local function unwrap(value)
    if value == nil then return nil end
    if type(value) == "userdata" then
        local ok, resolved = pcall(function() return value:get() end)
        if ok and resolved ~= nil then return resolved end
    end
    return value
end

local function valid(object)
    object = unwrap(object)
    if object == nil then return false end
    local ok, result = pcall(function() return object:IsValid() end)
    return ok and result == true
end

local function safe(default_value, callback)
    local ok, value = pcall(callback)
    if ok and value ~= nil then return value end
    return default_value
end

local function clamp(value, fallback, minimum, maximum)
    value = tonumber(value)
    if value == nil then value = fallback end
    return math.max(minimum, math.min(maximum, value))
end

local function boolean(value, fallback)
    if type(value) == "boolean" then return value end
    return fallback
end

local function one_of(value, fallback, values)
    value = tostring(value or "")
    for _, allowed in ipairs(values) do
        if value:lower() == allowed:lower() then return allowed end
    end
    return fallback
end

local DISPLAY_MODE_ALIASES = {
    always = "Always",
    alwayson = "Always",
    toggle = "Always",
    hold = "HoldAlt",
    holdalt = "HoldAlt",
    aim = "Aim",
    rightclick = "Aim",
    ads = "Aim",
}

local function display_mode(value, fallback)
    return DISPLAY_MODE_ALIASES[tostring(value or ""):lower()] or fallback
end

local function key_name(value, fallback)
    value = tostring(value or "")
    if value:match("^[%w_]+$") then return value end
    return fallback
end

local function color(value, fallback)
    value = type(value) == "table" and value or {}
    return {
        R = clamp(value.R, fallback.R, 0, 1),
        G = clamp(value.G, fallback.G, 0, 1),
        B = clamp(value.B, fallback.B, 0, 1),
        A = clamp(value.A, fallback.A or 1, 0, 1),
    }
end

local function table_or_empty(value)
    return type(value) == "table" and value or {}
end

local function validate(raw)
    raw = table_or_empty(raw)
    local result = {}
    result.Enabled = boolean(raw.Enabled, DEFAULTS.Enabled)

    local display = table_or_empty(raw.Display)
    local hold_key = display.HoldKey
    if hold_key == nil then hold_key = display.AnalyzerKey end
    local cycle_key = display.DisplayModeCycleKey
    if cycle_key == nil then cycle_key = display.ToggleKey end
    result.Display = {
        DisplayMode = display_mode(
            display.DisplayMode, DEFAULTS.Display.DisplayMode
        ),
        HoldKey = key_name(hold_key, DEFAULTS.Display.HoldKey),
        DisplayModeCycleKey = key_name(
            cycle_key, DEFAULTS.Display.DisplayModeCycleKey
        ),
        PositionDiagnosticKey = key_name(
            display.PositionDiagnosticKey,
            DEFAULTS.Display.PositionDiagnosticKey
        ),
        AimKey = key_name(display.AimKey, DEFAULTS.Display.AimKey),
        SettingsKey = key_name(display.SettingsKey, DEFAULTS.Display.SettingsKey),
        ShowDisplayModeNotification = boolean(
            display.ShowDisplayModeNotification,
            DEFAULTS.Display.ShowDisplayModeNotification
        ),
        RememberDisplayMode = boolean(
            display.RememberDisplayMode,
            DEFAULTS.Display.RememberDisplayMode
        ),
        ControllerInputEnabled = boolean(
            display.ControllerInputEnabled,
            DEFAULTS.Display.ControllerInputEnabled
        ),
        RequireAimInput = boolean(
            display.RequireAimInput,
            DEFAULTS.Display.RequireAimInput
        ),
        EnableADSReacquisitionDiagnostics = boolean(
            display.EnableADSReacquisitionDiagnostics,
            DEFAULTS.Display.EnableADSReacquisitionDiagnostics
        ),
        MaximumDetectionDistance = clamp(
            display.MaximumDetectionDistance,
            DEFAULTS.Display.MaximumDetectionDistance, 250, 10000
        ),
        LostTargetHideDelay = clamp(
            display.LostTargetHideDelay,
            DEFAULTS.Display.LostTargetHideDelay, 0, 3
        ),
        FadeInDuration = clamp(
            display.FadeInDuration, DEFAULTS.Display.FadeInDuration, 0, 3
        ),
        FadeOutDuration = clamp(
            display.FadeOutDuration, DEFAULTS.Display.FadeOutDuration, 0, 3
        ),
    }

    local position = table_or_empty(raw.Position)
    local migrated_position_x = position.PanelPositionX
    if migrated_position_x == nil and position.StaticPositionX ~= nil then
        migrated_position_x = clamp(position.StaticPositionX, 30 / 2560, 0, 1)
            * 2560
    end
    local migrated_position_y = position.PanelPositionY
    if migrated_position_y == nil and position.StaticPositionY ~= nil then
        migrated_position_y = clamp(position.StaticPositionY, 90 / 1440, 0, 1)
            * 1440
    end
    local migrated_panel_width = position.PanelReferenceWidth
    if migrated_panel_width == nil then migrated_panel_width = position.PanelWidth end
    local position_mode = position.PanelPositionMode
    if position_mode == nil and type(position.FollowTarget) == "boolean" then
        position_mode = position.FollowTarget and "AboveTarget" or "Fixed"
    end
    result.Position = {
        PanelPositionMode = one_of(
            position_mode,
            DEFAULTS.Position.PanelPositionMode,
            { "AboveTarget", "Fixed" }
        ),
        DebugForceFixedPosition = boolean(
            position.DebugForceFixedPosition,
            DEFAULTS.Position.DebugForceFixedPosition
        ),
        EnableVisibilityDiagnostics = boolean(
            position.EnableVisibilityDiagnostics,
            DEFAULTS.Position.EnableVisibilityDiagnostics
        ),
        AboveTargetFallbackToFixed = boolean(
            position.AboveTargetFallbackToFixed,
            DEFAULTS.Position.AboveTargetFallbackToFixed
        ),
        AboveTargetVerticalOffset = clamp(
            position.AboveTargetVerticalOffset,
            DEFAULTS.Position.AboveTargetVerticalOffset, 0, 400
        ),
        PositionSmoothing = boolean(
            position.PositionSmoothing,
            DEFAULTS.Position.PositionSmoothing
        ),
        PositionSmoothingSpeed = clamp(
            position.PositionSmoothingSpeed,
            DEFAULTS.Position.PositionSmoothingSpeed, 1, 40
        ),
        StaticPositionX = clamp(
            position.StaticPositionX, DEFAULTS.Position.StaticPositionX, 0, 1
        ),
        StaticPositionY = clamp(
            position.StaticPositionY, DEFAULTS.Position.StaticPositionY, 0, 1
        ),
        TargetOffsetX = clamp(
            position.TargetOffsetX, DEFAULTS.Position.TargetOffsetX, -2000, 2000
        ),
        TargetOffsetY = clamp(
            position.TargetOffsetY, DEFAULTS.Position.TargetOffsetY, -2000, 2000
        ),
        InterfaceScale = clamp(
            position.InterfaceScale, DEFAULTS.Position.InterfaceScale, 0.40, 2.0
        ),
        PanelPositionX = clamp(
            migrated_position_x, DEFAULTS.Position.PanelPositionX, -2560, 5120
        ),
        PanelPositionY = clamp(
            migrated_position_y, DEFAULTS.Position.PanelPositionY, -1440, 2880
        ),
        PanelWidth = clamp(
            migrated_panel_width, DEFAULTS.Position.PanelWidth, 300, 820
        ),
        PanelReferenceWidth = clamp(
            migrated_panel_width, DEFAULTS.Position.PanelReferenceWidth, 300, 820
        ),
        ScreenEdgePadding = clamp(
            position.ScreenEdgePadding, DEFAULTS.Position.ScreenEdgePadding, 0, 100
        ),
    }

    local responsive = table_or_empty(raw.Responsive)
    result.Responsive = {
        ReferenceResolutionWidth = math.floor(clamp(
            responsive.ReferenceResolutionWidth,
            DEFAULTS.Responsive.ReferenceResolutionWidth, 640, 7680
        )),
        ReferenceResolutionHeight = math.floor(clamp(
            responsive.ReferenceResolutionHeight,
            DEFAULTS.Responsive.ReferenceResolutionHeight, 480, 4320
        )),
        AutomaticResolutionScaling = boolean(
            responsive.AutomaticResolutionScaling,
            DEFAULTS.Responsive.AutomaticResolutionScaling
        ),
        MinimumResolutionScale = clamp(
            responsive.MinimumResolutionScale,
            DEFAULTS.Responsive.MinimumResolutionScale, 0.25, 1.60
        ),
        MaximumResolutionScale = clamp(
            responsive.MaximumResolutionScale,
            DEFAULTS.Responsive.MaximumResolutionScale, 0.70, 3.00
        ),
    }
    if result.Responsive.MaximumResolutionScale
        < result.Responsive.MinimumResolutionScale then
        result.Responsive.MaximumResolutionScale =
            result.Responsive.MinimumResolutionScale
    end

    local appearance = table_or_empty(raw.Appearance)
    result.Appearance = {
        BackgroundColor = color(
            appearance.BackgroundColor, DEFAULTS.Appearance.BackgroundColor
        ),
        BackgroundOpacity = clamp(
            appearance.BackgroundOpacity,
            DEFAULTS.Appearance.BackgroundOpacity, 0, 1
        ),
        SectionBackgroundOpacity = clamp(
            appearance.SectionBackgroundOpacity,
            DEFAULTS.Appearance.SectionBackgroundOpacity, 0, 1
        ),
        BorderColor = color(
            appearance.BorderColor, DEFAULTS.Appearance.BorderColor
        ),
        AccentMode = one_of(
            appearance.AccentMode,
            DEFAULTS.Appearance.AccentMode,
            { "Element", "Custom" }
        ),
        CustomAccentColor = color(
            appearance.CustomAccentColor,
            DEFAULTS.Appearance.CustomAccentColor
        ),
        PrimaryTextColor = color(
            appearance.PrimaryTextColor, DEFAULTS.Appearance.PrimaryTextColor
        ),
        SecondaryTextColor = color(
            appearance.SecondaryTextColor, DEFAULTS.Appearance.SecondaryTextColor
        ),
        HeaderFontSize = clamp(
            appearance.HeaderFontSize, DEFAULTS.Appearance.HeaderFontSize, 0.55, 2
        ),
        BodyFontSize = clamp(
            appearance.BodyFontSize, DEFAULTS.Appearance.BodyFontSize, 0.45, 1.5
        ),
        BodyFontScale = clamp(
            appearance.BodyFontScale, DEFAULTS.Appearance.BodyFontScale, 0.90, 1.25
        ),
        SmallFontSize = clamp(
            appearance.SmallFontSize, DEFAULTS.Appearance.SmallFontSize, 0.35, 1.2
        ),
        IconSize = clamp(appearance.IconSize, DEFAULTS.Appearance.IconSize, 10, 64),
        WorkIconSize = clamp(
            appearance.WorkIconSize, DEFAULTS.Appearance.WorkIconSize, 10, 64
        ),
        SectionSpacing = clamp(
            appearance.SectionSpacing, DEFAULTS.Appearance.SectionSpacing, 0, 30
        ),
        RowSpacing = clamp(
            appearance.RowSpacing, DEFAULTS.Appearance.RowSpacing, 0, 20
        ),
        ShowPassiveRankIcons = boolean(
            appearance.ShowPassiveRankIcons,
            DEFAULTS.Appearance.ShowPassiveRankIcons
        ),
        ShowPassiveRankFrame = boolean(
            appearance.ShowPassiveRankFrame,
            DEFAULTS.Appearance.ShowPassiveRankFrame
        ),
        PassiveRankIconScale = clamp(
            appearance.PassiveRankIconScale,
            DEFAULTS.Appearance.PassiveRankIconScale, 0.50, 1.50
        ),
        PassiveRankBadgeScale = clamp(
            appearance.PassiveRankBadgeScale,
            DEFAULTS.Appearance.PassiveRankBadgeScale, 0.75, 1.50
        ),
        PassiveNameColorMode = one_of(
            appearance.PassiveNameColorMode,
            DEFAULTS.Appearance.PassiveNameColorMode,
            { "Effect", "Rank", "Original", "SingleColor" }
        ),
    }

    local content = table_or_empty(raw.Content)
    local layout_mode = one_of(
        content.LayoutMode,
        DEFAULTS.Content.LayoutMode,
        { "Compact", "Detailed" }
    )
    local requested_work_layout = content.WorkLayout
    if requested_work_layout == nil and layout_mode == "Compact"
        and content.CompactWorkNames == false then
        requested_work_layout = "IconsOnly"
    end
    result.Content = {
        LayoutMode = layout_mode,
        WorkLayout = one_of(
            requested_work_layout,
            DEFAULTS.Content.WorkLayout,
            { "Auto", "TwoColumns", "SingleColumn", "IconsOnly" }
        ),
    }
    for _, field in ipairs({
        "ShowHealth", "ShowStats", "ShowIVs", "ShowIVBonusPercent",
        "ShowPassives", "ShowActiveSkills", "ShowWorkSuitability", "ShowDrops",
        "ShowCaptureProgress", "ShowCaptureCount", "ShowOwnedCount",
        "ShowAlphaCount", "ShowLuckyCount", "AnalyzeHumanNPCs",
        "AnalyzeBasePals", "ShowPalPortrait",
        "ShowElementIcons", "ShowWorkIcons", "ShowUnavailableFields", "ShowGender",
        "CompactWorkNames", "ShowCompactFooter", "HideGuaranteedDropChance",
        "AlwaysShowZeroCounts",
    }) do
        result.Content[field] = boolean(content[field], DEFAULTS.Content[field])
    end
    -- Item icons remain deliberately outside the Pal Lens v1.0 release.
    -- Keep them disabled even when an older config contains ShowItemIcons=true.
    result.Content.ShowDropIcons = false
    result.Content.DropIconFailureMode = one_of(
        content.DropIconFailureMode,
        DEFAULTS.Content.DropIconFailureMode,
        { "TextOnly", "Placeholder", "HideEntryIcon" }
    )
    result.Content.MaximumPassiveRows = math.floor(clamp(
        content.MaximumPassiveRows, DEFAULTS.Content.MaximumPassiveRows, 1, 12
    ))
    result.Content.MaximumActiveSkillRows = math.floor(clamp(
        content.MaximumActiveSkillRows, DEFAULTS.Content.MaximumActiveSkillRows, 1, 8
    ))
    result.Content.MaximumDropRows = math.floor(clamp(
        content.MaximumDropRows, DEFAULTS.Content.MaximumDropRows, 1, 12
    ))

    local iv = table_or_empty(raw.IV)
    result.IV = {
        BadIVMaximum = math.floor(clamp(
            iv.BadIVMaximum, DEFAULTS.IV.BadIVMaximum, 0, 99
        )),
        GoodIVMinimum = math.floor(clamp(
            iv.GoodIVMinimum, DEFAULTS.IV.GoodIVMinimum, 1, 100
        )),
        BadIVColor = color(iv.BadIVColor, DEFAULTS.IV.BadIVColor),
        NeutralIVColor = color(iv.NeutralIVColor, DEFAULTS.IV.NeutralIVColor),
        GoodIVColor = color(iv.GoodIVColor, DEFAULTS.IV.GoodIVColor),
        PerfectIVColor = color(iv.PerfectIVColor, DEFAULTS.IV.PerfectIVColor),
        IVSeparator = tostring(iv.IVSeparator or DEFAULTS.IV.IVSeparator),
        IVNumberFormat = one_of(
            iv.IVNumberFormat,
            DEFAULTS.IV.IVNumberFormat,
            { "%d", "%02d", "%03d" }
        ),
    }
    if result.IV.GoodIVMinimum <= result.IV.BadIVMaximum then
        result.IV.GoodIVMinimum = math.min(100, result.IV.BadIVMaximum + 1)
    end

    local reveal = table_or_empty(raw.Reveal)
    result.Reveal = {}
    for _, field in ipairs({
        "MinimumCaptureCountForIVs",
        "MinimumCaptureCountForPassives",
        "MinimumCaptureCountForActiveSkills",
        "MinimumCaptureCountForWorkSuitability",
        "MinimumCaptureCountForDrops",
    }) do
        result.Reveal[field] = math.floor(clamp(
            reveal[field], DEFAULTS.Reveal[field], 0, 9999
        ))
    end

    local performance = table_or_empty(raw.Performance)
    result.Performance = {
        DataRefreshInterval = clamp(
            performance.DataRefreshInterval,
            DEFAULTS.Performance.DataRefreshInterval, 0.10, 3
        ),
        TargetRefreshInterval = clamp(
            performance.TargetRefreshInterval,
            DEFAULTS.Performance.TargetRefreshInterval, 0.05, 1
        ),
        OwnershipCacheSeconds = clamp(
            performance.OwnershipCacheSeconds,
            DEFAULTS.Performance.OwnershipCacheSeconds, 1, 60
        ),
        DebugLogging = boolean(
            performance.DebugLogging, DEFAULTS.Performance.DebugLogging
        ),
    }
    return result
end

local config = validate(DEFAULTS)
local function log(message, force)
    if force or config.Performance.DebugLogging then
        print(MOD .. " " .. tostring(message) .. "\n")
    end
end

DataReader.configure({ log = log })
Renderer.configure({ log = log })

local function path_directory(path)
    return type(path) == "string" and path:match("^(.*)[/\\][^/\\]+$") or nil
end

local function mod_directory()
    local info = debug and debug.getinfo and debug.getinfo(mod_directory, "S") or nil
    local source = info and info.source or nil
    if type(source) ~= "string" then return nil end
    if source:sub(1, 1) == "@" then source = source:sub(2) end
    local scripts = path_directory(source)
    return scripts and path_directory(scripts) or nil
end

local function config_path()
    local directory = mod_directory()
    if not directory then return nil end
    local separator = directory:find("\\", 1, true) and "\\" or "/"
    return directory .. separator .. "PalLens.userconfig.lua"
end

local function runtime_state_path()
    local directory = mod_directory()
    if not directory then return nil end
    local separator = directory:find("\\", 1, true) and "\\" or "/"
    return directory .. separator .. "PalLens.state.json"
end

local function load_runtime_display_mode()
    local path = runtime_state_path()
    if path == nil or io == nil or type(io.open) ~= "function" then return nil end
    local file = safe(nil, function() return io.open(path, "rb") end)
    if file == nil then return nil end
    local text = safe("", function() return file:read("*a") end)
    safe(nil, function() file:close() return true end)
    local value = type(text) == "string"
        and text:match('"DisplayMode"%s*:%s*"([^"]+)"') or nil
    return display_mode(value, nil)
end

local function save_runtime_display_mode(mode)
    local path = runtime_state_path()
    if path == nil or io == nil or type(io.open) ~= "function" then return false end
    local file = safe(nil, function() return io.open(path, "wb") end)
    if file == nil then return false end
    local ok = pcall(function()
        file:write('{\n  "DisplayMode": "' .. tostring(mode) .. '"\n}\n')
        file:close()
    end)
    if not ok then safe(nil, function() file:close() return true end) end
    return ok
end

local state = {
    context = nil,
    data = nil,
    target_key = nil,
    blocked_target_key = nil,
    blocked_clear_since = nil,
    pawn_key = nil,
    world_key = nil,
    last_world_check = -1000,
    last_target_scan = -1000,
    last_data_refresh = -1000,
    last_frame = os.clock(),
    lost_at = nil,
    fade = 0,
    last_error = nil,
    hud_callback_seen = false,
    activation_seen = false,
    acquisition_reasons = {},
    data_failure_seen = false,
    prepared_seen = false,
    distance_unavailable_seen = false,
    input_keys = {},
    base_assignment = nil,
    notification_text = nil,
    notification_started = -1000,
    notification_until = -1000,
    last_mode_cycle = -1000,
    last_position_cycle = -1000,
    display_requested_last = false,
    input_session_confirmed = false,
    ads_diag_once = {},
}

local function clear_target(reset_block)
    state.context = nil
    state.data = nil
    state.target_key = nil
    state.last_data_refresh = -1000
    state.lost_at = nil
    state.base_assignment = nil
    if type(Renderer.reset_position) == "function" then Renderer.reset_position() end
    if reset_block then
        state.blocked_target_key = nil
        state.blocked_clear_since = nil
        state.display_requested_last = false
        state.input_session_confirmed = false
        state.ads_diag_once = {}
    end
end

local function apply_saved_display_mode()
    if not config.Display.RememberDisplayMode then return end
    local saved = load_runtime_display_mode()
    if saved ~= nil then config.Display.DisplayMode = saved end
end

local function reset_runtime_position_mode()
    Runtime.position_test_mode = config.Position.DebugForceFixedPosition
        and "ForcedFixed" or nil
end

local function load_configuration(source_name)
    local path = config_path()
    if not path then
        log("Unable to resolve the mod directory; safe defaults remain active.", true)
        config = validate(DEFAULTS)
        apply_saved_display_mode()
        reset_runtime_position_mode()
        Runtime.config = config
        Renderer.invalidate_layout()
        return false
    end
    local chunk, load_error = loadfile(path)
    if not chunk then
        log("Configuration load failed: " .. tostring(load_error), true)
        config = validate(DEFAULTS)
        apply_saved_display_mode()
        reset_runtime_position_mode()
        Runtime.config = config
        Renderer.invalidate_layout()
        return false
    end
    local ok, raw = pcall(chunk)
    if not ok or type(raw) ~= "table" then
        log("Configuration did not return a table: " .. tostring(raw), true)
        config = validate(DEFAULTS)
        apply_saved_display_mode()
        reset_runtime_position_mode()
        Runtime.config = config
        Renderer.invalidate_layout()
        return false
    end
    config = validate(raw)
    apply_saved_display_mode()
    reset_runtime_position_mode()
    Runtime.config = config
    Renderer.invalidate_layout()
    clear_target(true)
    log((source_name or "User") .. " configuration loaded.", true)
    return true
end

local function resolve_key(name, fallback)
    local normalized = tostring(name or ""):upper()
    local key = safe(nil, function() return Key[normalized] end)
    if key == nil then key = safe(nil, function() return Key[name] end) end
    if key == nil and fallback then key = safe(nil, function() return Key[fallback] end) end
    return key
end

local function register_key(role, name, fallback, handler)
    local token = role .. ":" .. tostring(name)
    Runtime.key_handlers = Runtime.key_handlers or {}
    Runtime.key_handlers[role] = handler
    if Runtime.registered_keys[token] then return true end
    local key = resolve_key(name, fallback)
    if key == nil then
        log("Unsupported " .. role .. " key: " .. tostring(name), true)
        return false
    end
    local registered_name = tostring(name)
    local ok, error_message = pcall(function()
        RegisterKeyBind(key, function()
            local active_name = role == "mode_cycle"
                and Runtime.config.Display.DisplayModeCycleKey
                or role == "position_cycle"
                    and Runtime.config.Display.PositionDiagnosticKey
                    or Runtime.config.Display.SettingsKey
            if tostring(active_name) ~= registered_name then return end
            local active_handler = Runtime.key_handlers
                and Runtime.key_handlers[role] or nil
            if type(active_handler) == "function" then active_handler() end
        end)
    end)
    if not ok then
        log("Unable to register " .. role .. " key: " .. tostring(error_message), true)
        return false
    end
    Runtime.registered_keys[token] = true
    return true
end

local MODE_ORDER = { "Always", "HoldAlt", "Aim" }
local MODE_LABELS = {
    Always = "Always On",
    HoldAlt = "Hold Alt",
    Aim = "Aim Mode",
}

local POSITION_MODE_ORDER = { "ForcedFixed", "AboveTarget", "Fixed" }
local POSITION_MODE_LABELS = {
    ForcedFixed = "Forced Fixed",
    AboveTarget = "Above Target",
    Fixed = "Fixed Position",
}

local function cycle_display_mode()
    local now = os.clock()
    if now - state.last_mode_cycle < 0.25 then return end
    state.last_mode_cycle = now
    local current = 1
    for index, mode in ipairs(MODE_ORDER) do
        if config.Display.DisplayMode == mode then current = index; break end
    end
    local next_mode = MODE_ORDER[current % #MODE_ORDER + 1]
    config.Display.DisplayMode = next_mode
    Runtime.config = config
    clear_target(true)
    if config.Display.RememberDisplayMode then
        save_runtime_display_mode(next_mode)
    end
    if config.Display.ShowDisplayModeNotification then
        state.notification_text = "Pal Lens: " .. MODE_LABELS[next_mode]
        state.notification_started = now
        state.notification_until = now + 1.8
    end
    log("Display mode changed to " .. MODE_LABELS[next_mode] .. ".", true)
end

local function cycle_position_mode()
    local now = os.clock()
    if now - state.last_position_cycle < 0.25 then return end
    state.last_position_cycle = now
    local current_mode = Runtime.position_test_mode
    if current_mode == nil then
        current_mode = config.Position.DebugForceFixedPosition
            and "ForcedFixed" or config.Position.PanelPositionMode
    end
    local current = 1
    for index, mode in ipairs(POSITION_MODE_ORDER) do
        if current_mode == mode then current = index; break end
    end
    local next_mode = POSITION_MODE_ORDER[current % #POSITION_MODE_ORDER + 1]
    Runtime.position_test_mode = next_mode
    if type(Renderer.reset_position) == "function" then Renderer.reset_position() end
    state.notification_text = "Pal Lens Position: "
        .. POSITION_MODE_LABELS[next_mode]
    state.notification_started = now
    state.notification_until = now + 1.8
    log("Pal Lens Position: " .. POSITION_MODE_LABELS[next_mode], true)
end

local function register_configured_keys()
    register_key(
        "mode_cycle", config.Display.DisplayModeCycleKey, "F6",
        cycle_display_mode
    )
    register_key(
        "position_cycle", config.Display.PositionDiagnosticKey, "F4",
        cycle_position_mode
    )
    register_key("settings", config.Display.SettingsKey, "F5", function()
        if load_configuration("Reloaded") then
            register_configured_keys()
        end
    end)
end

local function input_key_down(controller, name, role)
    if not valid(controller) then return false end
    if name:lower():find("gamepad", 1, true)
        and not config.Display.ControllerInputEnabled then
        return false
    end
    local cache_key = tostring(role) .. "|" .. tostring(name)
    if state.input_keys[cache_key] == nil then
        state.input_keys[cache_key] = safe(nil, function()
            return { KeyName = FName(name) }
        end)
    end
    local fkey = state.input_keys[cache_key]
    if fkey == nil then return false end
    return safe(false, function()
        return controller:IsInputKeyDown(fkey)
    end) == true
end

local function display_requested(controller)
    if not config.Enabled then return false end
    if config.Display.DisplayMode == "Always" then return true end
    if config.Display.DisplayMode == "HoldAlt" then
        return input_key_down(controller, config.Display.HoldKey, "hold")
    end
    return input_key_down(controller, config.Display.AimKey, "aim")
end

local function activation_label()
    if config.Display.DisplayMode == "Aim" then return "ADS" end
    if config.Display.DisplayMode == "HoldAlt" then return "Hold Alt" end
    return "Always"
end

local function ads_diagnostic(message)
    if config.Display.EnableADSReacquisitionDiagnostics then
        log(message, true)
    end
end

local function ads_diagnostic_once(key, message)
    if not config.Display.EnableADSReacquisitionDiagnostics
        or state.ads_diag_once[key] then return end
    state.ads_diag_once[key] = true
    log(message, true)
end

local function controller_from_hud(hud)
    local controller = unwrap(safe(nil, function() return hud.PlayerOwner end))
    if valid(controller) then return controller end
    return unwrap(safe(nil, function() return UEHelpers:GetPlayerController() end))
end

local function update_world(controller, now)
    if now - state.last_world_check < 1.0 then return end
    state.last_world_check = now
    local pawn = valid(controller)
        and unwrap(safe(nil, function() return controller.Pawn end)) or nil
    local pawn_key = valid(pawn)
        and tostring(safe("", function() return pawn:GetFullName() end)) or nil
    local world = unwrap(safe(nil, function() return UEHelpers.GetWorld() end))
    local world_key = valid(world)
        and tostring(safe("", function() return world:GetFullName() end)) or nil
    if pawn_key ~= state.pawn_key or world_key ~= state.world_key then
        state.pawn_key = pawn_key
        state.world_key = world_key
        clear_target(true)
        if type(TargetReader.clear_world) == "function" then
            TargetReader.clear_world()
        end
        DataReader.clear_world(tostring(world_key) .. "|" .. tostring(pawn_key))
        Renderer.clear_world()
        log("World/player context changed; transient state cleared.")
    end
end

local function base_pal_allowed(context)
    if config.Content.AnalyzeBasePals then return true end
    local actor_key = context and context.actor_key or nil
    if actor_key == nil then return false end
    if state.base_assignment == nil
        or state.base_assignment.actor_key ~= actor_key then
        local assignment = type(TargetReader.classify_assignment) == "function"
            and TargetReader.classify_assignment(context.actor) or nil
        state.base_assignment = {
            actor_key = actor_key,
            base_assigned = type(assignment) == "table"
                and assignment.base_assigned or nil,
            source = type(assignment) == "table" and assignment.source
                or "base assignment unavailable",
        }
        if config.Performance.DebugLogging then
            log(table.concat({
                "Base Pal filter:",
                "Target: " .. tostring(actor_key),
                "Base assigned: " .. tostring(
                    state.base_assignment.base_assigned ~= nil
                        and state.base_assignment.base_assigned or "unavailable"
                ),
                "Base assignment source: " .. tostring(state.base_assignment.source),
                "AnalyzeBasePals: " .. tostring(config.Content.AnalyzeBasePals),
                "Pal Lens allowed: "
                    .. tostring(state.base_assignment.base_assigned ~= true),
            }, "\n"))
        end
    end
    return state.base_assignment.base_assigned ~= true
end

local function update_target(controller, now, force_scan)
    if not force_scan
        and now - state.last_target_scan < config.Performance.TargetRefreshInterval then
        -- UObject validity only says the old actor still exists; it does not
        -- mean the current reticle scan still confirms that actor. Treat an
        -- active lost-target timestamp as unconfirmed between throttled scans.
        ads_diagnostic_once(
            "regular_interval",
            "Target scan suppressed: regular target refresh interval during continuous hold"
        )
        return state.lost_at == nil and TargetReader.validate(state.context)
    end
    state.last_target_scan = now

    local acquire_ok, context, reason = pcall(
        TargetReader.acquire,
        controller,
        config.Display.MaximumDetectionDistance,
        config.Content.AnalyzeHumanNPCs,
        config.Display.RequireAimInput
    )
    if not acquire_ok then
        local error_message = context
        context, reason = nil, "target_reader_error"
        log("Target reader error: " .. tostring(error_message))
    end
    if context == nil then
        if force_scan then
            if reason == "range" then
                ads_diagnostic("Target rejected because of distance")
            elseif reason == "no_target" then
                ads_diagnostic("No target under reticle")
            elseif reason == "controller" or reason == "pawn"
                or reason == "parameter_component"
                or reason == "individual_parameter" then
                ads_diagnostic("Target rejected because of invalid actor: "
                    .. tostring(reason))
            else
                ads_diagnostic("Immediate target scan found no target: "
                    .. tostring(reason))
            end
        end
        if state.blocked_target_key ~= nil then
            state.blocked_clear_since = state.blocked_clear_since or now
            if now - state.blocked_clear_since >= 0.25 then
                state.blocked_target_key = nil
                state.blocked_clear_since = nil
            end
        end
        if state.context ~= nil and state.lost_at == nil then state.lost_at = now end
        state.last_error = reason
        if reason ~= nil and not state.acquisition_reasons[reason] then
            state.acquisition_reasons[reason] = true
            log("No Pal Lens target: " .. tostring(reason) .. ".", true)
        end
        return false
    end

    if state.blocked_target_key ~= nil then
        if context.actor_key == state.blocked_target_key then
            state.blocked_clear_since = nil
            state.lost_at = state.lost_at or now
            return false
        end
        state.blocked_target_key = nil
        state.blocked_clear_since = nil
    end

    if not base_pal_allowed(context) then
        if force_scan then
            ads_diagnostic("Immediate target scan rejected: base_pal_filtered")
        end
        state.context = context
        state.target_key = context.actor_key
        state.data = nil
        state.lost_at = now
        state.last_error = "base_pal_filtered"
        return false
    end

    state.lost_at = nil
    state.last_error = nil
    if context.distance_unavailable and not state.distance_unavailable_seen then
        state.distance_unavailable_seen = true
        log(
            "Target distance was unavailable; accepted the verified reticle target.",
            true
        )
    end
    local previous_target_key = state.target_key
    local same_prepared_target = context.actor_key == previous_target_key
        and state.data ~= nil
    if not same_prepared_target then
        if type(Renderer.reset_position) == "function" then
            Renderer.reset_position()
        end
        local data_ok, data = pcall(DataReader.read, context, config)
        if not data_ok then
            log("Data reader error: " .. tostring(data))
            data = nil
        end
        if data == nil then
            if not state.data_failure_seen then
                state.data_failure_seen = true
                log("Target found, but its data snapshot was unavailable.", true)
            end
            state.lost_at = now
            return false
        end
        state.context = context
        state.target_key = context.actor_key
        state.data = data
        state.last_data_refresh = now
        if config.Position.EnableVisibilityDiagnostics then
            log("Target prepared: " .. tostring(data.name), true)
        else
            log("Prepared target: " .. tostring(data.name), not state.prepared_seen)
        end
        state.prepared_seen = true
    else
        state.context = context
    end
    if force_scan then
        if same_prepared_target then
            ads_diagnostic("Same target reacquired: "
                .. tostring(state.data and state.data.name or context.actor_key))
        else
            ads_diagnostic("New target acquired: "
                .. tostring(state.data and state.data.name or context.actor_key))
        end
        ads_diagnostic("Target reacquired")
    end
    return true
end

local function fade_toward(current, target, duration, delta)
    if duration <= 0 then return target end
    local step = delta / duration
    if target > current then return math.min(target, current + step) end
    return math.max(target, current - step)
end

local function draw_frame(hud, viewport_x, viewport_y)
    local now = os.clock()
    local delta = math.max(0, math.min(0.10, now - state.last_frame))
    state.last_frame = now

    local controller = controller_from_hud(hud)
    update_world(controller, now)
    if not valid(controller) then
        state.lost_at = state.lost_at or now
    end

    local requested = valid(controller) and display_requested(controller)
    local input_gated = config.Display.DisplayMode == "Aim"
        or config.Display.DisplayMode == "HoldAlt"
    local activation_rising = input_gated and requested
        and not state.display_requested_last
    local activation_falling = input_gated and not requested
        and state.display_requested_last
    if activation_rising then
        state.ads_diag_once = {}
        state.blocked_target_key = nil
        state.blocked_clear_since = nil
        state.lost_at = nil
        state.last_error = nil
        state.last_target_scan = -1000
        state.input_session_confirmed = false
        ads_diagnostic(activation_label()
            .. " pressed, forcing target scan")
        ads_diagnostic("Immediate target scan requested")
    elseif activation_falling then
        state.fade = 0
        state.lost_at = nil
        state.blocked_target_key = nil
        state.blocked_clear_since = nil
        state.input_session_confirmed = false
        ads_diagnostic(activation_label()
            .. " released, hiding Pal Lens")
    end
    state.display_requested_last = requested
    if requested and not state.activation_seen then
        state.activation_seen = true
        log("Pal Lens display mode is active.", true)
    end
    local has_target = false
    if requested then
        has_target = update_target(controller, now, activation_rising)
    end
    if input_gated and has_target then
        state.input_session_confirmed = true
    end
    if activation_rising and has_target then
        state.fade = 1
        ads_diagnostic("Pal Lens visibility restored")
    end

    if has_target and state.context and state.data then
        if now - state.last_data_refresh >= config.Performance.DataRefreshInterval then
            local refresh_ok, refreshed = pcall(
                DataReader.refresh_dynamic, state.context, state.data, config
            )
            if refresh_ok and refreshed then
                state.last_data_refresh = now
            elseif not refresh_ok then
                log("Dynamic data refresh error: " .. tostring(refreshed))
            end
        end
    end

    -- Keep a confirmed snapshot fully visible through short reticle dropouts.
    -- Previously the opacity could start moving down and back up when the
    -- native target signal alternated, which looked like flashing.
    local retaining_target = requested
        and state.data ~= nil
        and state.context ~= nil
        and state.lost_at ~= nil
        and now - state.lost_at < config.Display.LostTargetHideDelay
    local active_position_mode = Runtime.position_test_mode
    local forced_fixed = active_position_mode == "ForcedFixed"
        or (active_position_mode == nil
            and config.Position.DebugForceFixedPosition)
    if forced_fixed and (has_target or retaining_target) then
        state.fade = 1
    elseif has_target or retaining_target then
        state.fade = fade_toward(
            state.fade, 1, config.Display.FadeInDuration, delta
        )
    else
        state.fade = fade_toward(
            state.fade, 0, config.Display.FadeOutDuration, delta
        )
    end

    local panel_bounds = nil
    local display_session_visible = not input_gated
        or (requested and state.input_session_confirmed)
    local position_path_visible = forced_fixed
        and (has_target or retaining_target) or state.fade > 0
    if display_session_visible and state.data and state.context
        and position_path_visible then
        local ok, draw_result = pcall(
            Renderer.draw,
            hud,
            unwrap(viewport_x),
            unwrap(viewport_y),
            state.context.actor,
            state.data,
            config,
            forced_fixed and 1 or state.fade,
            active_position_mode,
            state.target_key
        )
        if ok then
            panel_bounds = type(draw_result) == "table" and draw_result or nil
        elseif state.last_error ~= tostring(draw_result) then
            state.last_error = tostring(draw_result)
            log("Renderer error: " .. tostring(draw_result), true)
        end
    end
    if state.notification_text ~= nil and now < state.notification_until
        and type(Renderer.draw_notification) == "function" then
        pcall(
            Renderer.draw_notification,
            hud,
            tonumber(unwrap(viewport_x)) or 1920,
            tonumber(unwrap(viewport_y)) or 1080,
            config,
            state.notification_text,
            panel_bounds
        )
    elseif state.notification_text ~= nil and now >= state.notification_until then
        state.notification_text = nil
    end
    if state.fade <= 0 and not has_target then
        if not input_gated then
            if state.target_key ~= nil then
                state.blocked_target_key = state.target_key
                state.blocked_clear_since = nil
            end
            clear_target()
        end
    end
end

local HUD_FUNCTION =
    "/Game/Pal/Blueprint/UI/BP_PalHUD_InGame.BP_PalHUD_InGame_C:ReceiveDrawHUD"

local function ensure_hud_hook()
    if Runtime.hud_hook_registered then return true end
    Runtime.hud_callback = Runtime.hud_callback or function(context, size_x, size_y)
        if type(Runtime.on_hud) == "function" then
            Runtime.on_hud(context, size_x, size_y)
        end
    end
    local ok, pre_id, post_id = pcall(function()
        return RegisterHook(HUD_FUNCTION, Runtime.hud_callback)
    end)
    if ok and pre_id ~= nil then
        Runtime.hud_hook_registered = true
        Runtime.hud_pre_id = pre_id
        Runtime.hud_post_id = post_id
        log("ReceiveDrawHUD hook registered.", true)
        return true
    end
    return false
end

Runtime.on_hud = function(context, size_x, size_y)
    if Runtime.generation ~= GENERATION then return end
    local hud = unwrap(context)
    if not valid(hud) then return end
    if not state.hud_callback_seen then
        state.hud_callback_seen = true
        log("ReceiveDrawHUD callback activated.", true)
    end
    local ok, error_message = pcall(draw_frame, hud, size_x, size_y)
    if not ok and state.last_error ~= tostring(error_message) then
        state.last_error = tostring(error_message)
        log("HUD callback error: " .. tostring(error_message), true)
    end
end
Runtime.ensure_hud_hook = ensure_hud_hook

local function register_lifecycle_hook()
    if Runtime.lifecycle_hook_registered then return true end
    Runtime.lifecycle_callback = Runtime.lifecycle_callback or function(context)
        if Runtime.hud_hook_registered then return end
        local object = unwrap(context)
        if not valid(object) then return end
        local name = tostring(safe("", function() return object:GetFullName() end))
        if name:find("BP_PalHUD_InGame_C", 1, true)
            and type(Runtime.ensure_hud_hook) == "function" then
            Runtime.ensure_hud_hook()
        end
    end
    local ok, error_message = pcall(function()
        RegisterBeginPlayPostHook(Runtime.lifecycle_callback)
    end)
    if ok then
        Runtime.lifecycle_hook_registered = true
        return true
    end
    log("HUD lifecycle hook unavailable: " .. tostring(error_message), true)
    return false
end

local function json_live(json, key)
    if type(json) ~= "string" then return nil end
    local escaped = tostring(key):gsub("([^%w])", "%%%1")
    local block = json:match('"' .. escaped .. '"%s*:%s*(%b{})')
    if not block then return nil end
    return block:match('"live"%s*:%s*"([^"]*)"')
        or block:match('"live"%s*:%s*([^,%}%s]+)')
end

local function apply_mcm(json)
    local previous_mode = config.Display.DisplayMode
    local function set_boolean(key, object, field)
        local value = json_live(json, key)
        if value == "true" or value == "1" then object[field] = true end
        if value == "false" or value == "0" then object[field] = false end
    end
    local function set_number(key, object, field)
        local value = tonumber(json_live(json, key))
        if value ~= nil then object[field] = value end
    end

    set_boolean("EnableMod", config, "Enabled")
    local mode_index = math.floor(tonumber(json_live(json, "DisplayMode")) or 0)
    if MODE_ORDER[mode_index] ~= nil then
        config.Display.DisplayMode = MODE_ORDER[mode_index]
    end
    local cycle_key = math.floor(
        tonumber(json_live(json, "DisplayModeCycleKey")) or 0
    )
    if cycle_key >= 1 and cycle_key <= 12 then
        config.Display.DisplayModeCycleKey = "F" .. tostring(cycle_key)
    end
    local hold_keys = {
        "LeftAlt", "RightAlt", "LeftShift", "RightShift",
        "LeftControl", "RightControl",
    }
    local hold_key = math.floor(tonumber(json_live(json, "HoldKey")) or 0)
    if hold_keys[hold_key] ~= nil then config.Display.HoldKey = hold_keys[hold_key] end
    local aim_keys = {
        "RightMouseButton", "LeftMouseButton", "MiddleMouseButton", "LeftAlt",
    }
    local aim_key = math.floor(tonumber(json_live(json, "AimKey")) or 0)
    if aim_keys[aim_key] ~= nil then config.Display.AimKey = aim_keys[aim_key] end
    set_boolean(
        "ShowDisplayModeNotification",
        config.Display,
        "ShowDisplayModeNotification"
    )
    set_boolean("RememberDisplayMode", config.Display, "RememberDisplayMode")
    local position_mode = math.floor(
        tonumber(json_live(json, "PanelPositionMode")) or 0
    )
    if position_mode == 1 then config.Position.PanelPositionMode = "AboveTarget" end
    if position_mode == 2 then config.Position.PanelPositionMode = "Fixed" end
    set_boolean(
        "DebugForceFixedPosition",
        config.Position,
        "DebugForceFixedPosition"
    )
    set_boolean(
        "EnableVisibilityDiagnostics",
        config.Position,
        "EnableVisibilityDiagnostics"
    )
    set_boolean(
        "AboveTargetFallbackToFixed",
        config.Position,
        "AboveTargetFallbackToFixed"
    )
    set_number(
        "AboveTargetVerticalOffset",
        config.Position,
        "AboveTargetVerticalOffset"
    )
    set_boolean("PositionSmoothing", config.Position, "PositionSmoothing")
    set_number("PositionSmoothingSpeed", config.Position, "PositionSmoothingSpeed")
    set_boolean("RequireAimInput", config.Display, "RequireAimInput")
    set_boolean(
        "EnableADSReacquisitionDiagnostics",
        config.Display,
        "EnableADSReacquisitionDiagnostics"
    )
    set_number("MaximumDetectionDistance", config.Display, "MaximumDetectionDistance")
    set_number("LostTargetHideDelay", config.Display, "LostTargetHideDelay")
    set_number("InterfaceScale", config.Position, "InterfaceScale")
    set_number("BodyFontScale", config.Appearance, "BodyFontScale")
    set_number(
        "PassiveRankBadgeScale",
        config.Appearance,
        "PassiveRankBadgeScale"
    )
    local panel_width = tonumber(json_live(json, "PanelWidth"))
    if panel_width ~= nil then
        config.Position.PanelWidth = panel_width
        config.Position.PanelReferenceWidth = panel_width
    end
    set_number("PanelPositionX", config.Position, "PanelPositionX")
    set_number("PanelPositionY", config.Position, "PanelPositionY")
    set_boolean(
        "AutomaticResolutionScaling",
        config.Responsive,
        "AutomaticResolutionScaling"
    )
    for _, field in ipairs({
        "ShowHealth", "ShowStats", "ShowIVs", "ShowPassives", "ShowActiveSkills",
        "ShowWorkSuitability", "ShowDrops", "ShowCaptureCount", "ShowOwnedCount",
        "AnalyzeHumanNPCs", "AnalyzeBasePals", "ShowPalPortrait", "ShowDropIcons",
        "ShowUnavailableFields",
        "ShowCompactFooter", "HideGuaranteedDropChance", "AlwaysShowZeroCounts",
    }) do set_boolean(field, config.Content, field) end
    set_number("BadIVMaximum", config.IV, "BadIVMaximum")
    set_number("GoodIVMinimum", config.IV, "GoodIVMinimum")
    set_number("TargetRefreshInterval", config.Performance, "TargetRefreshInterval")
    set_number("DataRefreshInterval", config.Performance, "DataRefreshInterval")
    set_boolean("DebugLogging", config.Performance, "DebugLogging")
    config = validate(config)
    reset_runtime_position_mode()
    if config.Display.RememberDisplayMode
        and config.Display.DisplayMode ~= previous_mode then
        save_runtime_display_mode(config.Display.DisplayMode)
    end
    Runtime.config = config
    Renderer.invalidate_layout()
    clear_target(true)
    register_configured_keys()
    log("Mod Config Menu live values applied.", true)
end

local MCM_FUNCTION =
    "/Game/Mods/DekModConfigMenu_P/Widgets/WBP_ModConfigMenuUI.WBP_ModConfigMenuUI_C:AfterClickSavedButton"

local function register_mcm()
    Runtime.on_mcm = function(mod_name_param, json_param)
        local mod_name = tostring(safe("", function()
            return mod_name_param:get():ToString()
        end))
        if not mod_name:find("PalLens.modconfig.json", 1, true) then return end
        local json = tostring(safe("", function() return json_param:get() end))
        if json == "" then return end
        local ok, error_message = pcall(apply_mcm, json)
        if not ok then log("MCM apply failed: " .. tostring(error_message), true) end
    end
    if Runtime.mcm_hook_attempted then return end
    Runtime.mcm_hook_attempted = true
    Runtime.mcm_callback = Runtime.mcm_callback or function(_, mod_name_param, json_param)
        if type(Runtime.on_mcm) == "function" then
            Runtime.on_mcm(mod_name_param, json_param)
        end
    end
    local ok, pre_id, post_id = pcall(function()
        return RegisterHook(MCM_FUNCTION, Runtime.mcm_callback)
    end)
    if ok and pre_id ~= nil then
        Runtime.mcm_hook_registered = true
        Runtime.mcm_pre_id = pre_id
        Runtime.mcm_post_id = post_id
        log("Optional Mod Config Menu hook registered.")
    end
end

load_configuration("User")
register_configured_keys()
register_mcm()
register_lifecycle_hook()
ExecuteWithDelay(1000, function()
    if Runtime.generation ~= GENERATION then return end
    ExecuteInGameThread(function()
        if Runtime.generation == GENERATION then ensure_hud_hook() end
    end)
end)

log("Loaded. Mode " .. config.Display.DisplayMode
    .. "; Hold key " .. config.Display.HoldKey
    .. ", Aim key " .. config.Display.AimKey
    .. ", Mode cycle " .. config.Display.DisplayModeCycleKey
    .. ", Position cycle " .. config.Display.PositionDiagnosticKey
    .. ", Reload " .. config.Display.SettingsKey .. ".", true)
