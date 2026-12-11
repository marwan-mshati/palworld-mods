local ui_renderer = {}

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

local function to_number(value, fallback)
    value = unwrap(value)
    local result = tonumber(value)
    if result == nil then return fallback end
    return result
end

local function finite_number(value)
    local number = tonumber(unwrap(value))
    if number == nil or number ~= number
        or number == math.huge or number == -math.huge then
        return nil
    end
    return number
end

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, tonumber(value) or minimum))
end

local logger = function() end
local font = nil
local math_library = nil
local texture_cache = {}
local missing_textures = {}
local color_cache = {}
local texture_drawing = true
local texture_tested = false
local rank_drawing = true
local rank_tested = false
local rank_pivot = nil
local cached_layout = nil
local cached_layout_key = nil
local last_debug_key = nil
local text_measure_cache = {}
local text_fit_cache = {}
local canvas_measurement_supported = nil
local item_texture_cache = {}
local item_texture_failures = {}
local portrait_texture_cache = {}
local item_icon_debug_logged = {}
local last_footer_debug_key = nil
local position_state = {
    x = nil,
    y = nil,
    anchor_height = nil,
    last_time = nil,
    projection_retry_key = nil,
    projection_retry_at = nil,
    projection_failure_reason = nil,
}
local visibility_state = { once = {}, last = {} }

-- These are the visible fixed coordinates used by the confirmed v0.2.3 renderer.
local PROVEN_FIXED_X = 30
local PROVEN_FIXED_Y = 90
local PROJECTION_RETRY_SECONDS = 0.25

local function visibility_enabled(config)
    return type(config) == "table" and type(config.Position) == "table"
        and config.Position.EnableVisibilityDiagnostics == true
end

local function visibility_once(config, key, message)
    if not visibility_enabled(config) or visibility_state.once[key] then return end
    visibility_state.once[key] = true
    if type(message) == "function" then message = message() end
    logger(message, true)
end

local function visibility_change(config, key, value, message)
    if not visibility_enabled(config) or visibility_state.last[key] == value then return end
    visibility_state.last[key] = value
    logger(message, true)
end

local function ads_change(config, key, value, message)
    if type(config) ~= "table" or type(config.Display) ~= "table"
        or config.Display.EnableADSReacquisitionDiagnostics ~= true
        or visibility_state.last[key] == value then return end
    visibility_state.last[key] = value
    if message ~= nil then logger(message, true) end
end

local ELEMENT_COLORS = {
    [0] = { R = 0.45, G = 0.50, B = 0.58, A = 1.00 },
    [1] = { R = 0.76, G = 0.80, B = 0.86, A = 1.00 },
    [2] = { R = 1.00, G = 0.31, B = 0.14, A = 1.00 },
    [3] = { R = 0.18, G = 0.65, B = 1.00, A = 1.00 },
    [4] = { R = 0.31, G = 0.87, B = 0.34, A = 1.00 },
    [5] = { R = 1.00, G = 0.84, B = 0.12, A = 1.00 },
    [6] = { R = 0.31, G = 0.88, B = 1.00, A = 1.00 },
    [7] = { R = 0.70, G = 0.47, B = 0.24, A = 1.00 },
    [8] = { R = 0.66, G = 0.31, B = 0.90, A = 1.00 },
    [9] = { R = 0.95, G = 0.31, B = 0.72, A = 1.00 },
}

local ELEMENT_ICON = {
    [1] = 0, [2] = 1, [3] = 2, [4] = 4, [5] = 3,
    [6] = 8, [7] = 7, [8] = 5, [9] = 6,
}

local WORK_ICON = {
    [1] = 0, [2] = 1, [3] = 2, [4] = 3, [5] = 4,
    [6] = 5, [7] = 6, [8] = 7, [9] = 9, [10] = 8,
    [11] = 10, [12] = 11, [13] = 12,
}

local SECTION_GREEN = { R = 0.36, G = 0.90, B = 0.53, A = 1.00 }
local GOLD = { R = 1.00, G = 0.82, B = 0.35, A = 1.00 }
local CYAN = { R = 0.34, G = 0.94, B = 1.00, A = 1.00 }
local SOFT_RED = { R = 1.00, G = 0.43, B = 0.42, A = 1.00 }
-- Current exports do not expose a suitable generic inventory icon.
-- Keep this nil until a canonical generic asset is verified.
local GENERIC_ITEM_ICON_PATH = nil
local WORK_COLUMN_GAP = 8
local WORK_NAME_LEVEL_GAP = 4
local WORK_LEVEL_WIDTH = 36
local WORK_FONT_SCALE = 0.92
local WORK_MIN_FONT_SCALE = 0.80
local HEADER_ELEMENT_ICON_SCALE = 1.18
local PASSIVE_ARROW_POLISH_SCALE = 1.10
local MALE_COLOR = { R = 0.31, G = 0.69, B = 1.00, A = 1.00 }
local FEMALE_COLOR = { R = 1.00, G = 0.42, B = 0.48, A = 1.00 }
local WORK_ABBREVIATIONS = {
    ["Medicine Production"] = "Medicine Prod.",
    ["Electricity Generation"] = "Electricity Gen.",
}

local function get_font()
    if valid(font) then return font end
    for _, path in ipairs({
        "/Game/Pal/Font/Ft_PalDefaultFont.Ft_PalDefaultFont",
        "/Engine/EngineFonts/Roboto.Roboto",
        "/Engine/EngineFonts/RobotoDistanceField.RobotoDistanceField",
    }) do
        local candidate = unwrap(safe(nil, function() return StaticFindObject(path) end))
        if valid(candidate) then font = candidate; return font end
    end
    return nil
end

local function get_math_library()
    if valid(math_library) then return math_library end
    math_library = unwrap(safe(nil, function()
        return StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
    end))
    return valid(math_library) and math_library or nil
end

local function color(spec, fade, override_alpha)
    spec = type(spec) == "table" and spec or {}
    local red = clamp(spec.R or 0, 0, 1)
    local green = clamp(spec.G or 0, 0, 1)
    local blue = clamp(spec.B or 0, 0, 1)
    local alpha = clamp(
        (override_alpha ~= nil and override_alpha or tonumber(spec.A) or 1)
            * (tonumber(fade) or 1),
        0, 1
    )
    local key = string.format("%.3f|%.3f|%.3f|%.3f", red, green, blue, alpha)
    if color_cache[key] ~= nil then return color_cache[key] end
    local library = get_math_library()
    local resolved = valid(library) and safe(nil, function()
        return library:MakeColor(red, green, blue, alpha)
    end) or nil
    color_cache[key] = resolved or { R = red, G = green, B = blue, A = alpha }
    return color_cache[key]
end

local function texture(path)
    if type(path) ~= "string" or path == "" then return nil end
    if texture_cache[path] ~= nil then return texture_cache[path] end
    if missing_textures[path] then return nil end
    local object = unwrap(safe(nil, function() return StaticFindObject(path) end))
    if not valid(object) and type(LoadAsset) == "function" then
        local asset_path = path:match("^(.-)%.[^%.]+$")
        object = asset_path and unwrap(safe(nil, function()
            return LoadAsset(asset_path)
        end)) or nil
        if not valid(object) then
            object = unwrap(safe(nil, function() return StaticFindObject(path) end))
        end
    end
    if valid(object) then texture_cache[path] = object; return object end
    missing_textures[path] = true
    return nil
end

local function element_texture(element)
    local index = ELEMENT_ICON[tonumber(element)]
    if index == nil then return nil end
    local name = string.format("T_Icon_element_s_%02d", index)
    return texture("/Game/Pal/Texture/UI/InGame/" .. name .. "." .. name)
end

local function work_texture(work)
    local index = WORK_ICON[tonumber(work)]
    if index == nil then return nil end
    local name = string.format("T_icon_palwork_%02d", index)
    return texture("/Game/Pal/Texture/UI/InGame/" .. name .. "." .. name)
end

local function rank_texture(rank)
    local value = math.floor(tonumber(rank) or 0)
    if value == 0 then return nil end
    local magnitude = math.min(5, math.max(1, math.abs(value)))
    local name = string.format("T_icon_skillstatus_rank_arrow_%02d", magnitude)
    return texture("/Game/Pal/Texture/UI/Main_Menu/" .. name .. "." .. name)
end

local function draw_rect(hud, spec, fade, x, y, width, height, alpha)
    if width <= 0 or height <= 0 then return end
    hud:DrawRect(color(spec, fade, alpha), x, y, width, height)
end

local function draw_text(hud, text, spec, fade, x, y, scale)
    text = tostring(text or "")
    if text == "" then return end
    hud:DrawText(text, color(spec, fade), x, y, get_font(), scale, false)
end

local function utf8_length(text)
    text = tostring(text or "")
    local count = safe(nil, function()
        return utf8 and utf8.len and utf8.len(text) or nil
    end)
    return tonumber(count) or #text
end

local function utf8_prefix(text, count)
    text = tostring(text or "")
    count = math.max(0, math.floor(tonumber(count) or 0))
    if count == 0 then return "" end
    local prefix = safe(nil, function()
        if not utf8 or not utf8.offset then return nil end
        local next_byte = utf8.offset(text, count + 1)
        return next_byte and text:sub(1, next_byte - 1) or text
    end)
    return prefix or text:sub(1, count)
end

local function conservative_text_width(text, scale)
    text = tostring(text or "")
    return utf8_length(text) * 9.0 * math.max(0.2, tonumber(scale) or 1)
end

local function measure_text(hud, text, scale)
    text = tostring(text or "")
    scale = math.max(0.2, tonumber(scale) or 1)
    local key = text .. "|" .. string.format("%.4f", scale)
    if text_measure_cache[key] ~= nil then return text_measure_cache[key] end

    local measured = nil
    if canvas_measurement_supported ~= false and valid(hud) then
        local canvas = unwrap(safe(nil, function() return hud.Canvas end))
        local active_font = get_font()
        if valid(canvas) and valid(active_font) then
            measured = to_number(safe(nil, function()
                local size = canvas:K2_TextSize(
                    active_font, text, { X = scale, Y = scale }
                )
                return size and (size.X or size.x) or nil
            end), nil)
        end
        if measured ~= nil and measured > 0 then
            canvas_measurement_supported = true
        else
            canvas_measurement_supported = false
            measured = nil
        end
    end

    local width = measured or conservative_text_width(text, scale)
    text_measure_cache[key] = width
    return width
end

local function fit_or_ellipsize_text(
    hud, text, available_width, preferred_scale, minimum_scale
)
    text = tostring(text or "")
    available_width = math.max(0, tonumber(available_width) or 0)
    preferred_scale = math.max(0.2, tonumber(preferred_scale) or 1)
    minimum_scale = clamp(
        minimum_scale or preferred_scale, 0.2, preferred_scale
    )
    local cache_key = table.concat({
        text, string.format("%.2f", available_width),
        string.format("%.4f", preferred_scale),
        string.format("%.4f", minimum_scale),
        tostring(canvas_measurement_supported),
    }, "|")
    if text_fit_cache[cache_key] ~= nil then
        local cached = text_fit_cache[cache_key]
        return cached.text, cached.scale, cached.width
    end

    local preferred_width = measure_text(hud, text, preferred_scale)
    if preferred_width <= available_width then
        local result = {
            text = text, scale = preferred_scale, width = preferred_width,
        }
        text_fit_cache[cache_key] = result
        return result.text, result.scale, result.width
    end

    local fitted_scale = math.max(
        minimum_scale,
        preferred_scale * available_width / math.max(1, preferred_width) * 0.97
    )
    local fitted_width = measure_text(hud, text, fitted_scale)
    if fitted_width <= available_width then
        local result = {
            text = text, scale = fitted_scale, width = fitted_width,
        }
        text_fit_cache[cache_key] = result
        return result.text, result.scale, result.width
    end

    local ellipsis = "..."
    local ellipsis_width = measure_text(hud, ellipsis, minimum_scale)
    if ellipsis_width > available_width then return "", minimum_scale, 0 end
    local low = 0
    local high = utf8_length(text)
    local best = ellipsis
    local best_width = ellipsis_width
    while low <= high do
        local middle = math.floor((low + high) * 0.5)
        local candidate = utf8_prefix(text, middle) .. ellipsis
        local candidate_width = measure_text(hud, candidate, minimum_scale)
        if candidate_width <= available_width then
            best = candidate
            best_width = candidate_width
            low = middle + 1
        else
            high = middle - 1
        end
    end
    local result = {
        text = best, scale = minimum_scale, width = best_width,
    }
    text_fit_cache[cache_key] = result
    return result.text, result.scale, result.width
end

local function draw_text_inside_bounds(
    hud, text, spec, fade, left, right, y,
    preferred_scale, minimum_scale, alignment
)
    local displayed, fitted_scale, text_width = fit_or_ellipsize_text(
        hud, text, math.max(0, right - left),
        preferred_scale, minimum_scale
    )
    if displayed == "" then return displayed, fitted_scale, text_width end
    local x = left
    if alignment == "Right" then
        x = right - text_width
    elseif alignment == "Center" then
        x = left + (right - left - text_width) * 0.5
    end
    draw_text(hud, displayed, spec, fade, x, y, fitted_scale)
    return displayed, fitted_scale, text_width
end

local function draw_right_aligned_text(
    hud, text, spec, fade, left, right, y, preferred_scale, minimum_scale
)
    return draw_text_inside_bounds(
        hud, text, spec, fade, left, right, y,
        preferred_scale, minimum_scale, "Right"
    )
end

local function draw_centered_text(
    hud, text, spec, fade, left, right, y, preferred_scale, minimum_scale
)
    return draw_text_inside_bounds(
        hud, text, spec, fade, left, right, y,
        preferred_scale, minimum_scale, "Center"
    )
end

local function calculate_equal_columns(left, right, count, gap)
    local columns = {}
    count = math.max(1, math.floor(tonumber(count) or 1))
    gap = math.max(0, tonumber(gap) or 0)
    local total_width = math.max(0, right - left)
    local column_width = math.max(0, (total_width - gap * (count - 1)) / count)
    for index = 1, count do
        local column_left = left + (index - 1) * (column_width + gap)
        columns[index] = {
            left = column_left,
            right = column_left + column_width,
            width = column_width,
        }
    end
    return columns
end

local function draw_icon(hud, icon, x, y, size)
    if not texture_drawing or not valid(icon) then return false end
    local width = to_number(safe(64, function() return icon:GetSizeX() end), 64)
    local height = to_number(safe(64, function() return icon:GetSizeY() end), 64)
    local icon_scale = size / math.max(1, width, height)
    local function draw()
        hud:DrawTextureSimple(icon, x, y, icon_scale, false)
    end
    if not texture_tested then
        local ok, error_message = pcall(draw)
        texture_tested = true
        if not ok then
            texture_drawing = false
            logger("Texture drawing disabled after DrawTextureSimple failure: "
                .. tostring(error_message))
            return false
        end
        return true
    end
    draw()
    return true
end

local function texture_class_name(object)
    if not valid(object) then return "unavailable" end
    local class = unwrap(safe(nil, function() return object:GetClass() end))
    return tostring(safe("unavailable", function() return class:GetName() end))
end

local function load_texture_object(path)
    if type(path) ~= "string" or path:sub(1, 6) ~= "/Game/" then return nil end
    local object = unwrap(safe(nil, function() return StaticFindObject(path) end))
    if not valid(object) and type(LoadAsset) == "function" then
        local asset_path = path:match("^(.-)%.[^%.]+$")
        object = asset_path and unwrap(safe(nil, function()
            return LoadAsset(asset_path)
        end)) or nil
        if not valid(object) then
            object = unwrap(safe(nil, function() return StaticFindObject(path) end))
        end
    end
    return valid(object) and object or nil
end

local function log_item_icon_lookup(config, metadata, loaded, class_name, compatible, reason)
    if not config.Performance.DebugLogging then return end
    local item_id = tostring(metadata.item_id or "unavailable")
    local outcome = compatible and "success" or "failure"
    local key = item_id:lower() .. "|" .. outcome
    if item_icon_debug_logged[key] then return end
    item_icon_debug_logged[key] = true
    logger(table.concat({
        "Item icon lookup:",
        "ItemId: " .. item_id,
        "Static data found: " .. tostring(metadata.static_data_found == true),
        "Icon property: " .. tostring(metadata.icon_property or "unavailable"),
        "Icon path: " .. tostring(metadata.icon_path or "unavailable"),
        "Texture loaded: " .. tostring(loaded == true),
        "Texture object class: " .. tostring(class_name or "unavailable"),
        "Canvas-compatible: " .. tostring(compatible == true),
        "Failure reason: " .. tostring(reason or "none"),
    }, "\n"))
end

local function draw_resolved_item_icon(hud, drop, config, x, y, size)
    local metadata = type(drop.icon_resolution) == "table"
        and drop.icon_resolution or {
            item_id = drop.id,
            static_data_found = drop.icon_path ~= nil,
            icon_property = drop.icon_path and "IconTexture.AssetPathName"
                or "unavailable",
            icon_path = drop.icon_path,
            failure_reason = drop.icon_path and nil or "icon path unavailable",
        }
    local cache_key = tostring(metadata.item_id or drop.id or ""):lower()
    local path = metadata.icon_path
    local cached = item_texture_cache[cache_key]
    if type(cached) == "table"
        and cached.path == path and valid(cached.object) then
        local ok, drawn = pcall(draw_icon, hud, cached.object, x, y, size)
        if ok and drawn then
            log_item_icon_lookup(
                config,
                metadata,
                true,
                texture_class_name(cached.object),
                true,
                nil
            )
            return true
        end
        item_texture_cache[cache_key] = nil
    end

    local failure = item_texture_failures[cache_key]
    if type(failure) == "table" and failure.path == path then
        return false
    end

    if type(path) ~= "string" or path == "" then
        local reason = metadata.failure_reason or "icon path unavailable"
        item_texture_failures[cache_key] = { path = path, reason = reason }
        log_item_icon_lookup(
            config, metadata, false, "unavailable", false, reason
        )
        return false
    end

    local object = load_texture_object(path)
    local loaded = valid(object)
    local class_name = texture_class_name(object)
    local ok, drawn = false, false
    if loaded then ok, drawn = pcall(draw_icon, hud, object, x, y, size) end
    local compatible = ok and drawn == true
    if compatible then
        item_texture_cache[cache_key] = { path = path, object = object }
        item_texture_failures[cache_key] = nil
        log_item_icon_lookup(
            config, metadata, true, class_name, true, nil
        )
        return true
    end

    local reason = not loaded and "texture load failed"
        or not ok and ("Canvas draw failed: " .. tostring(drawn))
        or "texture rejected by Canvas drawing"
    item_texture_failures[cache_key] = { path = path, reason = reason }
    log_item_icon_lookup(
        config, metadata, loaded, class_name, false, reason
    )
    return false
end

local function draw_resident_portrait(hud, data, x, y, size)
    local species = tostring(data.species_id or ""):lower()
    local path = data.portrait_path
    if species == "" or type(path) ~= "string" then return false end
    local cached = portrait_texture_cache[species]
    if cached == false then return false end
    local object = type(cached) == "table" and cached.object or nil
    if not valid(object) then
        object = unwrap(safe(nil, function() return StaticFindObject(path) end))
        if not valid(object) then
            portrait_texture_cache[species] = false
            return false
        end
        portrait_texture_cache[species] = { path = path, object = object }
    end
    local ok, drawn = pcall(draw_icon, hud, object, x, y, size)
    return ok and drawn == true
end

local function draw_element_icon(hud, element, config, accent, fade, x, y, size)
    if config.Content.ShowElementIcons
        and draw_icon(hud, element_texture(element), x, y, size) then
        return true
    end
    draw_rect(hud, ELEMENT_COLORS[element] or accent, fade, x, y, size, size)
    local labels = {
        [1] = "N", [2] = "F", [3] = "W", [4] = "G", [5] = "E",
        [6] = "I", [7] = "R", [8] = "D", [9] = "Dr",
    }
    draw_text(hud, labels[element] or "?", config.Appearance.PrimaryTextColor,
        fade, x + size * 0.23, y + size * 0.05, 0.48 * size / 24)
    return false
end

local function rank_color(rank, polarity)
    local value = math.floor(tonumber(rank) or 0)
    if polarity == "negative" then return SOFT_RED end
    if polarity == "positive" then return SECTION_GREEN end
    if polarity == "mixed" then return GOLD end
    if value < 0 then return SOFT_RED end
    if value > 0 then return SECTION_GREEN end
    return { R = 0.90, G = 0.92, B = 0.95, A = 1.00 }
end

local function passive_name_color(passive, config)
    local mode = config.Appearance.PassiveNameColorMode
    if mode == "Original" or mode == "SingleColor" then
        return config.Appearance.PrimaryTextColor
    end
    if mode == "Rank" then
        return rank_color(passive.rank, passive.polarity)
    end
    local rank = tonumber(passive.rank) or 0
    if passive.polarity == "negative" then return SOFT_RED end
    if passive.polarity == "mixed" or rank >= 4 then return GOLD end
    if passive.polarity == "positive" then return SECTION_GREEN end
    return config.Appearance.PrimaryTextColor
end

local function draw_rank_texture(hud, icon, spec, fade, x, y, width, height, rank)
    if not rank_drawing or not valid(icon) then return false end
    if rank_pivot == nil then
        local library = get_math_library()
        if valid(library) then
            rank_pivot = safe(nil, function()
                return library:MakeVector2D(0.5, 0.5)
            end)
        end
    end
    if rank_pivot == nil then return false end
    local rotation = (tonumber(rank) or 0) < 0 and 180.0 or 0.0
    local function draw()
        hud:DrawTexture(
            icon, x, y, width, height,
            0.0, 0.0, 1.0, 1.0,
            color(spec, fade), 2, 1.0, false, rotation, rank_pivot
        )
    end
    if not rank_tested then
        local ok, error_message = pcall(draw)
        rank_tested = true
        if not ok then
            rank_drawing = false
            logger("Passive rank texture drawing disabled: " .. tostring(error_message))
            return false
        end
        return true
    end
    draw()
    return true
end

local function passive_direction_rank(passive)
    local magnitude = math.max(1, math.abs(math.floor(tonumber(passive.rank) or 1)))
    if passive.polarity == "positive" then return magnitude end
    if passive.polarity == "negative" then return -magnitude end
    return 0
end

local function fallback_rank_marker(polarity)
    if polarity == "positive" then return "^" end
    if polarity == "negative" then return "v" end
    return "-"
end

local function draw_rank_badge(hud, passive, config, fade, x, y, width, height, scale)
    local tint = rank_color(passive.rank, passive.polarity)
    local direction_rank = passive_direction_rank(passive)
    if config.Appearance.ShowPassiveRankFrame then
        draw_rect(hud, { R = 0.02, G = 0.03, B = 0.05, A = 0.90 }, fade,
            x, y, width, height)
        local border = math.max(1, scale)
        draw_rect(hud, config.Appearance.BorderColor, fade, x, y, width, border)
        draw_rect(hud, config.Appearance.BorderColor, fade,
            x, y + height - border, width, border)
    end
    local inset = 1.5 * scale
    local icon_scale = config.Appearance.PassiveRankIconScale
        * config.Appearance.PassiveRankBadgeScale
        * PASSIVE_ARROW_POLISH_SCALE
    local icon_width = math.min(width - inset * 2, 28 * scale * icon_scale)
    local icon_height = math.min(height - inset * 2, 14 * scale * icon_scale)
    local icon_x = x + (width - icon_width) * 0.5
    local icon_y = y + (height - icon_height) * 0.5
    local drawn = false
    if config.Appearance.ShowPassiveRankIcons and direction_rank ~= 0 then
        drawn = draw_rank_texture(
            hud, rank_texture(direction_rank), tint, fade,
            icon_x, icon_y, icon_width, icon_height, direction_rank
        )
    end
    if not drawn then
        local marker = fallback_rank_marker(passive.polarity)
        local marker_scale = config.Appearance.SmallFontSize * scale
        draw_centered_text(
            hud, marker, tint, fade, x, x + width, y + 1 * scale,
            marker_scale, marker_scale
        )
    end
end

local function draw_neutral_item_marker(hud, spec, fade, x, y, size)
    local unit = math.max(1, size / 9)
    local center_x = x + size * 0.5
    local center_y = y + size * 0.5
    for row = -4, 4 do
        local half_units = 4 - math.abs(row)
        local width = (half_units * 2 + 1) * unit
        draw_rect(
            hud, spec, fade,
            center_x - width * 0.5,
            center_y + row * unit - unit * 0.5,
            width, unit, 0.72
        )
    end
    return true
end

local function iv_color(value, config)
    if value == nil then return config.Appearance.SecondaryTextColor end
    if value >= 100 then return config.IV.PerfectIVColor end
    if value <= config.IV.BadIVMaximum then return config.IV.BadIVColor end
    if value >= config.IV.GoodIVMinimum then return config.IV.GoodIVColor end
    return config.IV.NeutralIVColor
end

local function projected_anchor(hud, actor, config, target_key)
    local diagnostic_key = tostring(target_key or actor)
    local now = os.clock()
    if position_state.projection_retry_key == diagnostic_key
        and position_state.projection_retry_at ~= nil
        and now < position_state.projection_retry_at then
        return nil, position_state.projection_failure_reason
            or "projection retry cooldown"
    end
    local function reject(reason)
        position_state.projection_retry_key = diagnostic_key
        position_state.projection_retry_at = now + PROJECTION_RETRY_SECONDS
        position_state.projection_failure_reason = reason
        return nil, reason
    end
    if not valid(actor) then return reject("target actor is invalid") end
    local location = safe(nil, function() return actor:K2_GetActorLocation() end)
    if location == nil then return reject("K2_GetActorLocation returned nil") end
    local z = finite_number(safe(nil, function() return location.Z end))
    if z ~= nil then
        if position_state.anchor_height == nil then
            local half_height = 110
            local capsule = unwrap(safe(nil, function()
                return actor:GetCapsuleComponent()
            end))
            if valid(capsule) then
                half_height = finite_number(safe(half_height, function()
                    return capsule:GetScaledCapsuleHalfHeight()
                end)) or half_height
            end
            position_state.anchor_height = half_height + 12
        end
        safe(nil, function()
            location.Z = z + (position_state.anchor_height or 122)
        end)
    end
    local function pack(...)
        return { n = select("#", ...), ... }
    end
    local ok, returned = pcall(function()
        return pack(hud:Project(location, true))
    end)
    if not ok then return reject("AHUD:Project raised a Lua error") end
    local projected = returned and returned[1] or nil
    local x = finite_number(safe(nil, function() return projected.X end))
    local y = finite_number(safe(nil, function() return projected.Y end))
    local depth = finite_number(safe(nil, function() return projected.Z end))
    visibility_once(config, "project_raw:" .. diagnostic_key, function()
        return string.format(
            "AHUD:Project raw result: returns=%d type=%s X=%s Y=%s Z=%s",
            returned and returned.n or 0, type(projected), tostring(x),
            tostring(y), tostring(depth))
    end)
    visibility_once(config, "project_z_policy", 
        "AHUD:Project Z is not used as camera depth because its runtime meaning is unverified")
    if projected == nil then return reject("AHUD:Project returned nil") end
    if x == nil or y == nil then
        return reject("AHUD:Project did not return finite screen X/Y")
    end
    position_state.projection_retry_key = nil
    position_state.projection_retry_at = nil
    position_state.projection_failure_reason = nil
    return { x = x, y = y, z = depth }, nil
end

local function smooth_position(target_x, target_y, config)
    target_x = finite_number(target_x)
    target_y = finite_number(target_y)
    if target_x == nil or target_y == nil then
        position_state.x, position_state.y, position_state.last_time = nil, nil, nil
        return nil, nil
    end
    local now = os.clock()
    if not config.Position.PositionSmoothing
        or position_state.x == nil or position_state.y == nil then
        position_state.x, position_state.y = target_x, target_y
        position_state.last_time = now
        return target_x, target_y
    end
    local delta = math.max(0, math.min(0.10, now - (position_state.last_time or now)))
    position_state.last_time = now
    local speed = tonumber(config.Position.PositionSmoothingSpeed) or 14
    local alpha = 1 - math.exp(-speed * delta)
    position_state.x = position_state.x + (target_x - position_state.x) * alpha
    position_state.y = position_state.y + (target_y - position_state.y) * alpha
    if finite_number(position_state.x) == nil or finite_number(position_state.y) == nil then
        position_state.x, position_state.y, position_state.last_time = nil, nil, nil
        return nil, nil
    end
    return position_state.x, position_state.y
end

local function has_value(value)
    return value ~= nil
end

local function footer_pieces(data, config)
    local content = config.Content
    local pieces = {}
    local capture = data.capture_count
    if content.ShowCaptureProgress and has_value(capture) then
        pieces[#pieces + 1] = {
            label = "Capture",
            value = tostring(capture) .. "/" .. tostring(data.capture_goal or 5),
        }
    elseif content.ShowCaptureCount and has_value(capture) then
        pieces[#pieces + 1] = {
            label = "Captured", value = tostring(capture),
        }
    elseif (content.ShowCaptureProgress or content.ShowCaptureCount)
        and content.ShowUnavailableFields then
        pieces[#pieces + 1] = { label = "Capture", value = "N/A" }
    end

    if content.ShowOwnedCount and has_value(data.owned_count) then
        pieces[#pieces + 1] = {
            label = "Owned", value = tostring(data.owned_count),
        }
    elseif content.ShowOwnedCount and content.ShowUnavailableFields then
        pieces[#pieces + 1] = { label = "Owned", value = "N/A" }
    end

    local show_zero = content.AlwaysShowZeroCounts
    if content.ShowAlphaCount and has_value(data.alpha_owned_count)
        and (data.alpha_owned_count > 0 or show_zero) then
        pieces[#pieces + 1] = {
            label = "Alpha", value = tostring(data.alpha_owned_count),
        }
    elseif content.ShowAlphaCount and show_zero and content.ShowUnavailableFields then
        pieces[#pieces + 1] = { label = "Alpha", value = "N/A" }
    end
    if content.ShowLuckyCount and has_value(data.lucky_owned_count)
        and (data.lucky_owned_count > 0 or show_zero) then
        pieces[#pieces + 1] = {
            label = "Lucky", value = tostring(data.lucky_owned_count),
        }
    elseif content.ShowLuckyCount and show_zero and content.ShowUnavailableFields then
        pieces[#pieces + 1] = { label = "Lucky", value = "N/A" }
    end
    return pieces
end

local function footer_debug_state(data, config, compact, pieces)
    local enabled = not compact or config.Content.ShowCompactFooter
    local capture = data.capture_count ~= nil
        and (tostring(data.capture_count) .. "/"
            .. tostring(data.capture_goal or 5)) or "unavailable"
    local owned = data.owned_count ~= nil
        and tostring(data.owned_count) or "unavailable"
    local rendered = enabled and #pieces > 0
    local reason = nil
    if not rendered then
        if not enabled then
            reason = "ShowCompactFooter is disabled in Compact mode"
        elseif not config.Content.ShowCaptureProgress
            and not config.Content.ShowCaptureCount
            and not config.Content.ShowOwnedCount
            and not config.Content.ShowAlphaCount
            and not config.Content.ShowLuckyCount then
            reason = "all footer fields are disabled"
        else
            reason = "no valid footer values are available"
        end
    end
    return {
        enabled = enabled,
        capture = capture,
        owned = owned,
        rendered = rendered,
        hidden_reason = reason,
    }
end

local function resolve_work_layout(data, config)
    local requested = config.Content.WorkLayout
    if requested == "IconsOnly" then return "IconsOnly", 4 end
    if requested == "SingleColumn" then return "SingleColumn", 1 end
    if requested == "TwoColumns" then return "TwoColumns", 2 end

    local content_width = config.Position.PanelReferenceWidth - 22 - 14
    local cell_width = (content_width - WORK_COLUMN_GAP) / 2
    local name_width = cell_width - 28 - WORK_LEVEL_WIDTH - WORK_NAME_LEVEL_GAP
    if name_width <= 0 then return "SingleColumn", 1 end
    -- Auto keeps the compact two-column grid. Each row performs measured fitting
    -- with a smaller work-only font and intentional abbreviations before ellipsis.
    return "TwoColumns", 2
end

local function structure(data, config)
    local content = config.Content
    local compact = content.LayoutMode == "Compact"
    local work_layout, work_columns = resolve_work_layout(data, config)
    local footer_enabled = not compact or content.ShowCompactFooter
    local footer = footer_enabled and footer_pieces(data, config) or {}
    local result = {
        compact = compact,
        passive_rows = math.min(
            #data.passives,
            compact and math.min(2, content.MaximumPassiveRows)
                or content.MaximumPassiveRows
        ),
        active_rows = compact and 0
            or math.min(#data.active_skills, content.MaximumActiveSkillRows),
        work_items = #data.works,
        work_layout = work_layout,
        work_columns = work_columns,
        drop_rows = compact and 0
            or math.min(#data.drops, content.MaximumDropRows),
        footer = footer,
        footer_debug = footer_debug_state(data, config, compact, footer),
    }
    result.health = content.ShowHealth and (
        data.hp ~= nil or data.max_hp ~= nil or content.ShowUnavailableFields
    )
    result.stats = content.ShowStats and (
        data.attack ~= nil or data.defense ~= nil or data.work_speed ~= nil
            or content.ShowUnavailableFields
    )
    result.ivs = content.ShowIVs and (
        data.iv ~= nil or content.ShowUnavailableFields
    )
    result.passives = content.ShowPassives and (
        result.passive_rows > 0 or content.ShowUnavailableFields
    )
    result.active = not compact and content.ShowActiveSkills and (
        result.active_rows > 0 or content.ShowUnavailableFields
    )
    result.work = content.ShowWorkSuitability and (
        result.work_items > 0 or content.ShowUnavailableFields
    )
    result.drops = not compact and content.ShowDrops and (
        result.drop_rows > 0 or content.ShowUnavailableFields
    )
    return result
end

local function calculate_reference_height(layout, config)
    local blocks = { 36 }
    if layout.health then blocks[#blocks + 1] = 42 end
    if layout.stats then blocks[#blocks + 1] = 30 end
    if layout.ivs then blocks[#blocks + 1] = 65 end
    if layout.passives then
        blocks[#blocks + 1] = 16
            + math.max(1, layout.passive_rows) * (24 + config.Appearance.RowSpacing)
    end
    if layout.active then
        blocks[#blocks + 1] = 16
            + math.max(1, layout.active_rows) * (21 + config.Appearance.RowSpacing)
    end
    if layout.work then
        blocks[#blocks + 1] = 16
            + math.max(1, math.ceil(layout.work_items / layout.work_columns))
                * (23 + config.Appearance.RowSpacing)
    end
    if layout.drops then
        blocks[#blocks + 1] = 16
            + math.max(1, layout.drop_rows) * (21 + config.Appearance.RowSpacing)
    end
    if #layout.footer > 0 then blocks[#blocks + 1] = 24 end
    local height = 16
    for index, block_height in ipairs(blocks) do
        height = height + block_height
        if index < #blocks then height = height + config.Appearance.SectionSpacing end
    end
    return height
end

local function layout_key(viewport_x, viewport_y, data, config)
    local c = config.Content
    local p = config.Position
    local r = config.Responsive
    local a = config.Appearance
    local work_signature = {}
    for _, work in ipairs(data.works) do
        work_signature[#work_signature + 1] = tostring(work.name or "")
    end
    return table.concat({
        viewport_x, viewport_y, p.InterfaceScale, p.PanelReferenceWidth,
        p.ScreenEdgePadding, r.ReferenceResolutionHeight,
        tostring(r.AutomaticResolutionScaling), r.MinimumResolutionScale,
        r.MaximumResolutionScale, c.LayoutMode, #data.passives,
        #data.active_skills, #data.works, #data.drops,
        tostring(c.ShowHealth), tostring(c.ShowStats), tostring(c.ShowIVs),
        tostring(c.ShowPassives), tostring(c.ShowActiveSkills),
        tostring(c.ShowWorkSuitability), tostring(c.ShowDrops),
        tostring(c.ShowCaptureProgress), tostring(c.ShowCaptureCount),
        tostring(c.ShowOwnedCount), tostring(c.ShowAlphaCount),
        tostring(c.ShowLuckyCount), tostring(c.AlwaysShowZeroCounts),
        tostring(c.ShowCompactFooter),
        tostring(c.ShowUnavailableFields), c.MaximumPassiveRows,
        c.MaximumActiveSkillRows, c.MaximumDropRows,
        tostring(c.CompactWorkNames), c.WorkLayout,
        table.concat(work_signature, "\31"),
        a.SectionSpacing, a.RowSpacing, a.BodyFontSize, a.BodyFontScale,
        a.SmallFontSize, a.PassiveRankBadgeScale,
        tostring(data.hp ~= nil), tostring(data.max_hp ~= nil),
        tostring(data.attack ~= nil), tostring(data.defense ~= nil),
        tostring(data.work_speed ~= nil), tostring(data.iv ~= nil),
        tostring(data.capture_count), tostring(data.owned_count),
        tostring(data.alpha_owned_count), tostring(data.lucky_owned_count),
    }, "|")
end

local function calculate_layout(viewport_x, viewport_y, data, config)
    local key = layout_key(viewport_x, viewport_y, data, config)
    if cached_layout_key == key and cached_layout ~= nil then return cached_layout end

    local responsive = config.Responsive
    local automatic = 1.0
    if responsive.AutomaticResolutionScaling then
        automatic = clamp(
            viewport_y / responsive.ReferenceResolutionHeight,
            responsive.MinimumResolutionScale,
            responsive.MaximumResolutionScale
        )
    end
    local user_scale = config.Position.InterfaceScale
    local formula_scale = automatic * user_scale
    local contents = structure(data, config)
    local reference_height = calculate_reference_height(contents, config)
    local reference_width = config.Position.PanelReferenceWidth
    local edge_at_formula = config.Position.ScreenEdgePadding * formula_scale
    local available_width = math.max(1, viewport_x - edge_at_formula * 2)
    local available_height = math.max(1, viewport_y - edge_at_formula * 2)
    local fit = math.min(
        1.0,
        available_width / math.max(1, reference_width * formula_scale),
        available_height / math.max(1, reference_height * formula_scale)
    )
    local final_scale = formula_scale * fit

    cached_layout = {
        key = key,
        automatic_scale = automatic,
        user_scale = user_scale,
        formula_scale = formula_scale,
        final_scale = final_scale,
        width = reference_width * final_scale,
        height = reference_height * final_scale,
        reference_width = reference_width,
        reference_height = reference_height,
        contents = contents,
    }
    cached_layout_key = key
    return cached_layout
end

local function section_background(hud, spec, fade, x, y, width, height)
    draw_rect(hud, spec, fade, x, y, width, height, spec.A)
end

function ui_renderer.configure(options)
    if type(options) == "table" and type(options.log) == "function" then
        logger = options.log
    end
end

function ui_renderer.invalidate_layout()
    cached_layout = nil
    cached_layout_key = nil
    last_debug_key = nil
end

function ui_renderer.reset_position(preserve_projection_failure)
    position_state.x = nil
    position_state.y = nil
    position_state.anchor_height = nil
    position_state.last_time = nil
    if preserve_projection_failure ~= true then
        position_state.projection_retry_key = nil
        position_state.projection_retry_at = nil
        position_state.projection_failure_reason = nil
    end
end

function ui_renderer.clear_world()
    texture_cache = {}
    missing_textures = {}
    color_cache = {}
    font = nil
    math_library = nil
    texture_drawing = true
    texture_tested = false
    rank_drawing = true
    rank_tested = false
    rank_pivot = nil
    text_measure_cache = {}
    text_fit_cache = {}
    canvas_measurement_supported = nil
    item_texture_cache = {}
    item_texture_failures = {}
    portrait_texture_cache = {}
    item_icon_debug_logged = {}
    last_footer_debug_key = nil
    visibility_state = { once = {}, last = {} }
    ui_renderer.reset_position()
    ui_renderer.invalidate_layout()
end

function ui_renderer.calculate_layout(viewport_x, viewport_y, data, config)
    return calculate_layout(
        math.max(320, tonumber(viewport_x) or 1920),
        math.max(240, tonumber(viewport_y) or 1080),
        type(data) == "table" and data or {
            passives = {}, active_skills = {}, works = {}, drops = {},
        },
        config
    )
end

function ui_renderer.draw(
    hud, viewport_x, viewport_y, actor, data, config, fade,
    position_override, target_key
)
    if not valid(hud) or type(data) ~= "table" or type(config) ~= "table" then
        return false
    end
    data.passives = type(data.passives) == "table" and data.passives or {}
    data.active_skills = type(data.active_skills) == "table"
        and data.active_skills or {}
    data.works = type(data.works) == "table" and data.works or {}
    data.drops = type(data.drops) == "table" and data.drops or {}
    local mode = position_override
    if mode ~= "ForcedFixed" and mode ~= "AboveTarget" and mode ~= "Fixed" then
        mode = config.Position.DebugForceFixedPosition == true
            and "ForcedFixed" or config.Position.PanelPositionMode
    end
    if mode ~= "ForcedFixed" and mode ~= "AboveTarget" and mode ~= "Fixed" then
        mode = "ForcedFixed"
    end
    fade = mode == "ForcedFixed" and 1 or clamp(fade or 1, 0, 1)
    if fade <= 0 then return false end

    local callback_x = finite_number(viewport_x)
    local callback_y = finite_number(viewport_y)
    local canvas = unwrap(safe(nil, function() return hud.Canvas end))
    local clip_x = finite_number(safe(nil, function() return canvas.ClipX end))
    local clip_y = finite_number(safe(nil, function() return canvas.ClipY end))
    viewport_x = callback_x
    viewport_y = callback_y
    if viewport_x == nil or viewport_x <= 0 then viewport_x = clip_x end
    if viewport_y == nil or viewport_y <= 0 then viewport_y = clip_y end
    if viewport_x == nil or viewport_x <= 0 then viewport_x = 1920 end
    if viewport_y == nil or viewport_y <= 0 then viewport_y = 1080 end
    visibility_once(config, "viewport", function()
        return string.format(
            "Canvas/viewport: ClipX=%s ClipY=%s callback=%gx%g final=%gx%g",
            tostring(clip_x), tostring(clip_y),
            callback_x or -1, callback_y or -1,
            viewport_x, viewport_y)
    end)

    local layout = calculate_layout(viewport_x, viewport_y, data, config)
    local scale = layout.final_scale
    local width = layout.width
    local height = layout.height
    local edge = config.Position.ScreenEdgePadding * scale

    if finite_number(scale) == nil or scale <= 0
        or finite_number(width) == nil or width <= 0
        or finite_number(height) == nil or height <= 0 then
        visibility_change(config, "layout_rejection", "invalid",
            "Renderer rejected invalid card dimensions")
        return false
    end

    local x, y, desired_x, desired_y, draw_path
    local fixed_x = PROVEN_FIXED_X * scale
    local fixed_y = PROVEN_FIXED_Y * scale
    if mode == "ForcedFixed" then
        ui_renderer.reset_position()
        desired_x, desired_y = fixed_x, fixed_y
        x, y = desired_x, desired_y
        draw_path = "forced_fixed"
    elseif mode == "AboveTarget" then
        local projected, projection_reason = projected_anchor(
            hud, actor, config, target_key)
        if projected ~= nil then
            desired_x = projected.x - width * 0.5
                + config.Position.TargetOffsetX * scale
            desired_y = projected.y - height
                - config.Position.AboveTargetVerticalOffset * scale
                + config.Position.TargetOffsetY * scale
            x, y = smooth_position(desired_x, desired_y, config)
        end
        if projected ~= nil and x ~= nil and y ~= nil then
            draw_path = "above_target"
            visibility_change(config, "projection_status", "accepted",
                "Above-target projection accepted")
            ads_change(config, "ads_projection_status", "accepted", nil)
        elseif config.Position.AboveTargetFallbackToFixed ~= false then
            local reason = projection_reason or "smoothed position was not finite"
            visibility_change(config, "projection_status", "fallback:" .. reason,
                "Above-target projection rejected; using fixed_fallback: " .. reason)
            ads_change(config, "ads_projection_status", "fallback:" .. reason,
                "Projection fallback used: " .. reason)
            -- Keep the short failure cooldown while clearing only the numeric
            -- smoothing state. This prevents a rejected UObject call from
            -- being repeated on every ReceiveDrawHUD callback.
            ui_renderer.reset_position(true)
            desired_x, desired_y = fixed_x, fixed_y
            x, y = desired_x, desired_y
            draw_path = "fixed_fallback"
        else
            visibility_change(config, "projection_status", "rejected",
                "Above-target projection rejected with fallback disabled: "
                    .. tostring(projection_reason))
            return false
        end
    else
        ui_renderer.reset_position()
        desired_x = config.Position.PanelPositionX * scale
        desired_y = config.Position.PanelPositionY * scale
        x, y = desired_x, desired_y
        draw_path = "fixed"
    end

    if finite_number(x) == nil or finite_number(y) == nil then
        if mode == "AboveTarget" and config.Position.AboveTargetFallbackToFixed ~= false then
            ui_renderer.reset_position()
            desired_x, desired_y = fixed_x, fixed_y
            x, y = desired_x, desired_y
            draw_path = "fixed_fallback"
        else
            visibility_change(config, "final_position", "invalid",
                "Renderer rejected a non-finite final card position")
            return false
        end
    end

    local maximum_x = math.max(edge, viewport_x - width - edge)
    local maximum_y = math.max(edge, viewport_y - height - edge)
    x = clamp(x, edge, maximum_x)
    y = clamp(y, edge, maximum_y)
    visibility_change(config, "draw_path", draw_path,
        "Draw path: " .. draw_path)
    local diagnostic_target = tostring(target_key or actor or "unknown")
    visibility_once(config, "card:" .. diagnostic_target .. ":" .. draw_path,
        function() return string.format(
            "Card geometry: target=%s path=%s size=%.1fx%.1f desired=%.1f,%.1f final=%.1f,%.1f alpha=%.3f",
            diagnostic_target, draw_path, width, height,
            desired_x or -1, desired_y or -1, x, y, fade) end)

    if config.Performance.DebugLogging and last_debug_key ~= layout.key
        .. "|" .. draw_path .. "|" .. string.format("%.1f|%.1f", x, y) then
        last_debug_key = layout.key .. "|" .. draw_path
            .. "|" .. string.format("%.1f|%.1f", x, y)
        logger(string.format("Viewport: %dx%d", viewport_x, viewport_y))
        logger(string.format(
            "AutomaticResolutionScale: %.3f", layout.automatic_scale))
        logger(string.format("UserInterfaceScale: %.3f", layout.user_scale))
        logger(string.format("FinalScale: %.3f", layout.final_scale))
        logger(string.format("PanelPosition: %d,%d",
            math.floor(x + 0.5), math.floor(y + 0.5)))
        logger(string.format("PanelSize: %dx%d",
            math.floor(width + 0.5), math.floor(height + 0.5)))
    end

    local appearance = config.Appearance
    local content = config.Content
    local blocks = layout.contents
    if config.Performance.DebugLogging and blocks.footer_debug then
        local footer_debug = blocks.footer_debug
        local debug_key = table.concat({
            tostring(footer_debug.enabled),
            footer_debug.capture,
            footer_debug.owned,
            tostring(footer_debug.rendered),
            tostring(footer_debug.hidden_reason),
        }, "|")
        if last_footer_debug_key ~= debug_key then
            last_footer_debug_key = debug_key
            local lines = {
                "Footer enabled: " .. tostring(footer_debug.enabled),
                "Capture progress: " .. footer_debug.capture,
                "Owned count: " .. footer_debug.owned,
                "Footer rendered: " .. tostring(footer_debug.rendered),
            }
            if not footer_debug.rendered then
                lines[#lines + 1] =
                    "Footer hidden reason: " .. footer_debug.hidden_reason
            end
            logger(table.concat(lines, "\n"))
        end
    end
    local accent = appearance.AccentMode == "Element"
        and (ELEMENT_COLORS[data.elements and data.elements[1]]
            or appearance.CustomAccentColor)
        or appearance.CustomAccentColor
    local primary = appearance.PrimaryTextColor
    local secondary = appearance.SecondaryTextColor
    local background = appearance.BackgroundColor
    local section = {
        R = background.R, G = background.G, B = background.B,
        A = appearance.SectionBackgroundOpacity,
    }
    local header_font = appearance.HeaderFontSize
        * appearance.BodyFontScale * scale
    local body_font = appearance.BodyFontSize
        * appearance.BodyFontScale * scale
    local small_font = appearance.SmallFontSize * scale
    local label_font = appearance.SmallFontSize
        * appearance.BodyFontScale * scale
    local inset = 11 * scale
    local inner_x = x + inset
    local inner_width = width - inset * 2
    local gap = appearance.SectionSpacing * scale
    local cursor = y + 10 * scale

    visibility_once(config,
        "background:" .. diagnostic_target .. ":" .. draw_path,
        function()
            return "First background draw attempted: target=" .. diagnostic_target
                .. " path=" .. draw_path
        end)
    draw_rect(hud, { R = 0, G = 0, B = 0, A = 0.55 }, fade,
        x + 5 * scale, y + 6 * scale, width, height)
    draw_rect(hud, background, fade, x, y, width, height,
        appearance.BackgroundOpacity)
    local border = math.max(1, scale)
    draw_rect(hud, appearance.BorderColor, fade, x, y, width, border)
    draw_rect(hud, appearance.BorderColor, fade,
        x, y + height - border, width, border)
    draw_rect(hud, appearance.BorderColor, fade, x, y, border, height)
    draw_rect(hud, appearance.BorderColor, fade,
        x + width - border, y, border, height)
    draw_rect(hud, accent, fade, x, y, 3 * scale, height)

    -- Header: one row with icon, name, gender, status badges, and right-aligned level.
    local header_height = 36 * scale
    section_background(hud, section, fade, inner_x, cursor, inner_width, header_height)
    local header_icon_base_size = 24 * scale
    local icon_size = header_icon_base_size * HEADER_ELEMENT_ICON_SCALE
    local icon_center_x = inner_x + 7 * scale + header_icon_base_size * 0.5
    local icon_x = icon_center_x - icon_size * 0.5
    local icon_y = cursor + (header_height - icon_size) * 0.5
    local portrait_drawn = content.ShowPalPortrait
        and draw_resident_portrait(
            hud, data,
            icon_center_x - header_icon_base_size * 0.5,
            cursor + (header_height - header_icon_base_size) * 0.5,
            header_icon_base_size
        )
    if not portrait_drawn then
        draw_element_icon(hud, data.elements and data.elements[1] or 0, config,
            accent, fade, icon_x, icon_y, icon_size)
    end
    local content_left = inner_x + 7 * scale
    local content_right = inner_x + inner_width - 7 * scale
    local level_text = data.level and ("Lv." .. tostring(data.level)) or "Lv.--"
    local level_cell_width = 52 * scale
    local level_left = content_right - level_cell_width
    visibility_once(config,
        "text:" .. diagnostic_target .. ":" .. draw_path,
        function()
            return "First text draw attempted: target=" .. diagnostic_target
                .. " path=" .. draw_path
        end)
    draw_right_aligned_text(
        hud, level_text, primary, fade, level_left, content_right,
        cursor + 7 * scale, body_font, small_font
    )
    local badges = {}
    if data.alpha then badges[#badges + 1] = { "Alpha", GOLD } end
    if data.lucky then badges[#badges + 1] = { "Lucky", CYAN } end
    if data.boss then badges[#badges + 1] = { "Boss", SOFT_RED } end
    if data.predator then badges[#badges + 1] = { "Predator", SOFT_RED } end
    if data.human then badges[#badges + 1] = { "Human", secondary } end
    local badge_width = 43 * scale
    local badge_gap = 3 * scale
    local badge_right = level_left - 5 * scale
    local badge_total = #badges > 0
        and (#badges * badge_width + (#badges - 1) * badge_gap) or 0
    local badge_left = badge_right - badge_total
    for index = 1, #badges do
        local label = badges[index][1]
        local cell_left = badge_left + (index - 1) * (badge_width + badge_gap)
        draw_rect(hud, { R = 0.04, G = 0.06, B = 0.09, A = 0.92 }, fade,
            cell_left, cursor + 7 * scale, badge_width, 18 * scale)
        draw_centered_text(
            hud, label, badges[index][2], fade,
            cell_left + 2 * scale, cell_left + badge_width - 2 * scale,
            cursor + 8 * scale, small_font, small_font * 0.90
        )
    end
    local name_x = inner_x + 7 * scale + header_icon_base_size + 7 * scale
    local name_right = (#badges > 0 and badge_left or level_left) - 5 * scale
    local gender_symbol = data.gender == "Male" and "\226\153\130"
        or data.gender == "Female" and "\226\153\128" or nil
    local gender_color = data.gender == "Male" and MALE_COLOR
        or data.gender == "Female" and FEMALE_COLOR or secondary
    local gender_gap = gender_symbol and 3 * scale or 0
    local gender_width = gender_symbol
        and measure_text(hud, gender_symbol, header_font) or 0
    local name_limit = math.max(name_x,
        name_right - gender_width - gender_gap)
    local fitted_name, fitted_name_scale, fitted_name_width = fit_or_ellipsize_text(
        hud, data.name or "Unknown", name_limit - name_x,
        header_font, small_font
    )
    draw_text(hud, fitted_name, primary, fade,
        name_x, cursor + 5 * scale, fitted_name_scale)
    if gender_symbol ~= nil then
        draw_text(hud, gender_symbol, gender_color, fade,
            math.min(name_right - gender_width,
                name_x + fitted_name_width + gender_gap),
            cursor + 5 * scale, header_font)
    end
    draw_rect(hud, accent, fade, inner_x, cursor + header_height - 2 * scale,
        inner_width, 2 * scale)
    cursor = cursor + header_height

    local function next_block()
        cursor = cursor + gap
    end

    if blocks.health then
        next_block()
        local block_height = 42 * scale
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "HP", secondary, fade,
            content_left, cursor + 3 * scale, small_font)
        local hp_text = data.hp and data.max_hp
            and (tostring(data.hp) .. " / " .. tostring(data.max_hp))
            or "N/A"
        draw_right_aligned_text(
            hud, hp_text, primary, fade,
            inner_x + inner_width * 0.38, content_right,
            cursor + 2 * scale, body_font, small_font
        )
        local bar_x = content_left
        local bar_y = cursor + 25 * scale
        local bar_width = content_right - content_left
        local bar_height = 12 * scale
        draw_rect(hud, { R = 0.035, G = 0.045, B = 0.060, A = 1 }, fade,
            bar_x, bar_y, bar_width, bar_height)
        local ratio = data.hp and data.max_hp and data.max_hp > 0
            and clamp(data.hp / data.max_hp, 0, 1) or 0
        draw_rect(hud, { R = 0.25, G = 0.88, B = 0.52, A = 1 }, fade,
            bar_x, bar_y, bar_width * ratio, bar_height)
        cursor = cursor + block_height
    end

    if blocks.stats then
        next_block()
        local block_height = 30 * scale
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        local stats = {
            { "ATK", data.attack }, { "DEF", data.defense },
            { "WORK", data.work_speed },
        }
        local columns = calculate_equal_columns(
            content_left, content_right, 3, 4 * scale
        )
        for index, stat in ipairs(stats) do
            local cell = columns[index]
            local left = cell.left + 5 * scale
            local right = cell.right - 5 * scale
            local value_text = tostring(stat[2] or "--")
            local label_width = measure_text(hud, stat[1], label_font)
            local value_width = measure_text(hud, value_text, body_font)
            local combined = label_width
                + 6 * scale + value_width
            if combined <= right - left then
                local group_left = left + (right - left - combined) * 0.5
                draw_text(hud, stat[1], secondary, fade,
                    group_left, cursor + 7 * scale, label_font)
                draw_text(hud, value_text, primary, fade,
                    group_left + label_width + 6 * scale,
                    cursor + 6 * scale, body_font)
            else
                draw_centered_text(
                    hud, stat[1], secondary, fade,
                    left, right, cursor + 1 * scale,
                    label_font, label_font
                )
                draw_centered_text(
                    hud, value_text, primary, fade,
                    left, right, cursor + 13 * scale,
                    body_font, small_font
                )
            end
        end
        cursor = cursor + block_height
    end

    if blocks.ivs then
        next_block()
        local block_height = 65 * scale
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "INDIVIDUAL VALUES", SECTION_GREEN, fade,
            inner_x + 7 * scale, cursor + 3 * scale, small_font)
        local labels = { "HP", "ATK", "DEF" }
        local values = data.iv and {
            data.iv.hp, data.iv.attack, data.iv.defense,
        } or { nil, nil, nil }
        local box_gap = 5 * scale
        local iv_columns = calculate_equal_columns(
            content_left, content_right, 3, box_gap
        )
        local box_y = cursor + 22 * scale
        local box_height = 39 * scale
        for index = 1, 3 do
            local cell = iv_columns[index]
            local box_x = cell.left
            local box_width = cell.width
            draw_rect(hud, { R = 0.025, G = 0.038, B = 0.058, A = 0.88 }, fade,
                box_x, box_y, box_width, box_height)
            draw_centered_text(
                hud, labels[index], secondary, fade,
                box_x + 3 * scale, box_x + box_width - 3 * scale,
                box_y + 3 * scale, label_font, label_font
            )
            local value_text = values[index] ~= nil
                and string.format(config.IV.IVNumberFormat, values[index]) or "--"
            draw_centered_text(
                hud, value_text, iv_color(values[index], config), fade,
                box_x + 3 * scale, box_x + box_width - 3 * scale,
                box_y + 18 * scale, body_font, small_font
            )
        end
        cursor = cursor + block_height
    end

    if blocks.passives then
        next_block()
        local rows = math.max(1, blocks.passive_rows)
        local row_height = (24 + appearance.RowSpacing) * scale
        local block_height = 16 * scale + rows * row_height
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "PASSIVE SKILLS", SECTION_GREEN, fade,
            inner_x + 7 * scale, cursor + 3 * scale, small_font)
        local row_y = cursor + 16 * scale
        if blocks.passive_rows == 0 then
            draw_text(hud, "N/A", secondary, fade,
                inner_x + 7 * scale, row_y + 3 * scale, body_font)
        else
            local badge_scale = appearance.PassiveRankBadgeScale
            local badge_width = 38 * badge_scale * scale
            local badge_height = 18 * badge_scale * scale
            for index = 1, blocks.passive_rows do
                local passive = data.passives[index]
                local badge_x = content_right - badge_width
                draw_text_inside_bounds(
                    hud, passive.name or "Unknown",
                    passive_name_color(passive, config), fade,
                    content_left, badge_x - 7 * scale,
                    row_y + 3 * scale, body_font, small_font, "Left"
                )
                draw_rank_badge(hud, passive, config, fade,
                    badge_x, row_y + 2 * scale,
                    badge_width, badge_height, scale)
                row_y = row_y + row_height
            end
        end
        cursor = cursor + block_height
    end

    if blocks.active then
        next_block()
        local rows = math.max(1, blocks.active_rows)
        local row_height = (21 + appearance.RowSpacing) * scale
        local block_height = 16 * scale + rows * row_height
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "ACTIVE SKILLS", SECTION_GREEN, fade,
            inner_x + 7 * scale, cursor + 3 * scale, small_font)
        local power_width = 64 * scale
        local power_left = content_right - power_width
        draw_right_aligned_text(
            hud, "POWER", secondary, fade,
            power_left, content_right, cursor + 3 * scale,
            small_font, small_font
        )
        local row_y = cursor + 16 * scale
        if blocks.active_rows == 0 then
            draw_text(hud, "N/A", secondary, fade,
                inner_x + 7 * scale, row_y + 3 * scale, body_font)
        else
            for index = 1, blocks.active_rows do
                local skill = data.active_skills[index]
                local skill_icon = 17 * scale
                local icon_left = content_left
                local icon_right = icon_left + 21 * scale
                draw_element_icon(hud, skill.element or 0, config,
                    accent, fade, icon_left,
                    row_y + 2 * scale, skill_icon)
                local power = skill.power ~= nil and tostring(skill.power) or "--"
                draw_text_inside_bounds(
                    hud, skill.name or "Unknown", primary, fade,
                    icon_right + 5 * scale, power_left - 7 * scale,
                    row_y + 3 * scale, body_font, small_font, "Left"
                )
                draw_right_aligned_text(
                    hud, power, SECTION_GREEN, fade,
                    power_left, content_right, row_y + 3 * scale,
                    body_font, small_font
                )
                row_y = row_y + row_height
            end
        end
        cursor = cursor + block_height
    end

    if blocks.work then
        next_block()
        local icons_only = blocks.work_layout == "IconsOnly"
        local columns = blocks.work_columns
        local rows = math.max(1, math.ceil(blocks.work_items / columns))
        local row_height = (23 + appearance.RowSpacing) * scale
        local block_height = 16 * scale + rows * row_height
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "WORK SUITABILITY", SECTION_GREEN, fade,
            inner_x + 7 * scale, cursor + 3 * scale, small_font)
        local start_y = cursor + 16 * scale
        if blocks.work_items == 0 then
            draw_text(hud, "N/A", secondary, fade,
                inner_x + 7 * scale, start_y + 3 * scale, body_font)
        else
            local work_columns = calculate_equal_columns(
                content_left, content_right, columns, WORK_COLUMN_GAP * scale
            )
            for index, work in ipairs(data.works) do
                local column_index = (index - 1) % columns
                local row_index = math.floor((index - 1) / columns)
                local cell = work_columns[column_index + 1]
                local cell_y = start_y + row_index * row_height
                local icon_size = math.min(18, appearance.WorkIconSize) * scale
                local icon_left = cell.left + 4 * scale
                local icon_right = icon_left + icon_size
                local drew = content.ShowWorkIcons
                    and draw_icon(hud, work_texture(work.id),
                        icon_left, cell_y + 2 * scale, icon_size)
                if not drew then
                    draw_rect(hud, accent, fade,
                        icon_left, cell_y + 2 * scale, icon_size, icon_size)
                end
                if icons_only then
                    draw_centered_text(
                        hud, tostring(work.rank or "--"), primary, fade,
                        icon_right + 2 * scale, cell.right - 4 * scale,
                        cell_y + 4 * scale, body_font, small_font
                    )
                else
                    local rank_text = "Lv." .. tostring(work.rank or "--")
                    local level_width = WORK_LEVEL_WIDTH * scale
                    local level_left = cell.right - level_width
                    local work_name_left = icon_right + 4 * scale
                    local work_name_right = level_left
                        - WORK_NAME_LEVEL_GAP * scale
                    local work_font = body_font * WORK_FONT_SCALE
                    local work_min_font = math.max(
                        small_font, body_font * WORK_MIN_FONT_SCALE)
                    local work_name = work.name or "Unknown"
                    local fitted_work, fitted_work_scale = fit_or_ellipsize_text(
                        hud, work_name,
                        math.max(0, work_name_right - work_name_left),
                        work_font, work_min_font
                    )
                    if fitted_work:sub(-3) == "..."
                        and WORK_ABBREVIATIONS[work_name] ~= nil then
                        fitted_work, fitted_work_scale = fit_or_ellipsize_text(
                            hud, WORK_ABBREVIATIONS[work_name],
                            math.max(0, work_name_right - work_name_left),
                            work_font, work_min_font
                        )
                    end
                    draw_text(hud, fitted_work, primary, fade,
                        work_name_left, cell_y + 4 * scale, fitted_work_scale)
                    draw_text_inside_bounds(
                        hud, rank_text, SECTION_GREEN, fade,
                        level_left, cell.right - 2 * scale,
                        cell_y + 4 * scale,
                        work_font, work_min_font, "Right"
                    )
                end
            end
        end
        cursor = cursor + block_height
    end

    if blocks.drops then
        next_block()
        local rows = math.max(1, blocks.drop_rows)
        local row_height = (21 + appearance.RowSpacing) * scale
        local block_height = 16 * scale + rows * row_height
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        draw_text(hud, "POSSIBLE DROPS", SECTION_GREEN, fade,
            inner_x + 7 * scale, cursor + 3 * scale, small_font)
        local row_y = cursor + 16 * scale
        if blocks.drop_rows == 0 then
            draw_text(hud, "N/A", secondary, fade,
                inner_x + 7 * scale, row_y + 3 * scale, body_font)
        else
            for index = 1, blocks.drop_rows do
                local drop = data.drops[index]
                local icon_size = 17 * scale
                local icon_x = content_left
                local icon_y = row_y + 2 * scale
                local drew = false
                if content.ShowDropIcons then
                    drew = draw_resolved_item_icon(
                        hud, drop, config, icon_x, icon_y, icon_size
                    )
                    if not drew and GENERIC_ITEM_ICON_PATH ~= nil then
                        drew = draw_icon(
                            hud, texture(GENERIC_ITEM_ICON_PATH),
                            icon_x, icon_y, icon_size
                        )
                    end
                    if not drew and content.DropIconFailureMode == "Placeholder" then
                        drew = draw_neutral_item_marker(
                            hud, secondary, fade, icon_x, icon_y, icon_size
                        )
                    end
                end
                local quantity = drop.minimum == drop.maximum
                    and ("x" .. tostring(drop.minimum or 1))
                    or ("x" .. tostring(drop.minimum or 1)
                        .. "-" .. tostring(drop.maximum or drop.minimum or 1))
                local chance = nil
                if drop.chance ~= nil
                    and not (content.HideGuaranteedDropChance
                        and drop.chance >= 100) then
                    chance = string.format("%g%%", drop.chance)
                end
                local chance_width = chance and 48 * scale or 0
                local quantity_width = 56 * scale
                local chance_left = content_right - chance_width
                local quantity_right = chance
                    and chance_left - 5 * scale or content_right
                local quantity_left = quantity_right - quantity_width
                if chance then
                    draw_right_aligned_text(
                        hud, chance, SECTION_GREEN, fade,
                        chance_left, content_right,
                        row_y + 4 * scale, small_font, small_font
                    )
                end
                draw_right_aligned_text(
                    hud, quantity, secondary, fade,
                    quantity_left, quantity_right,
                    row_y + 3 * scale, body_font, small_font
                )
                local name_left = drew
                    and (icon_x + icon_size + 6 * scale) or content_left
                draw_text_inside_bounds(
                    hud, drop.name or drop.id or "Unknown", primary, fade,
                    name_left, quantity_left - 6 * scale,
                    row_y + 3 * scale, body_font, small_font, "Left"
                )
                row_y = row_y + row_height
            end
        end
        cursor = cursor + block_height
    end

    if #blocks.footer > 0 then
        next_block()
        local block_height = 24 * scale
        section_background(hud, section, fade,
            inner_x, cursor, inner_width, block_height)
        local footer_columns = calculate_equal_columns(
            content_left, content_right, #blocks.footer, 8 * scale
        )
        for index, piece in ipairs(blocks.footer) do
            local cell = footer_columns[index]
            local label = tostring(piece.label or "")
            local value = tostring(piece.value or "")
            local label_width = measure_text(hud, label, small_font)
            local value_width = measure_text(hud, value, small_font)
            local text_gap = 5 * scale
            local group_width = label_width + text_gap + value_width
            local group_left = cell.left
            if #blocks.footer > 1 then
                group_left = cell.left + (cell.width - group_width) * 0.5
            end
            if group_width <= cell.width then
                draw_text(hud, label, secondary, fade,
                    group_left, cursor + 5 * scale, small_font)
                draw_text(hud, value, primary, fade,
                    group_left + label_width + text_gap,
                    cursor + 5 * scale, small_font)
            else
                local value_left = math.max(
                    cell.left, cell.right - value_width
                )
                draw_text_inside_bounds(
                    hud, label, secondary, fade,
                    cell.left, value_left - text_gap,
                    cursor + 5 * scale, small_font, small_font, "Left"
                )
                draw_right_aligned_text(
                    hud, value, primary, fade,
                    value_left, cell.right, cursor + 5 * scale,
                    small_font, small_font
                )
            end
        end
        cursor = cursor + block_height
    end

    return { x = x, y = y, width = width, height = height }
end

function ui_renderer.draw_notification(
    hud, viewport_x, viewport_y, config, message, panel_bounds
)
    if not valid(hud) or type(config) ~= "table" or type(message) ~= "string" then
        return false
    end
    viewport_x = math.max(320, tonumber(viewport_x) or 1920)
    viewport_y = math.max(240, tonumber(viewport_y) or 1080)
    local scale = clamp(viewport_y / 1080, 0.75, 1.35)
    local width = 210 * scale
    local height = 27 * scale
    local edge = 18 * scale
    local x = edge
    local y = edge
    if type(panel_bounds) == "table" then
        x = clamp(panel_bounds.x, edge, viewport_x - width - edge)
        y = clamp(panel_bounds.y - height - 6 * scale,
            edge, viewport_y - height - edge)
    end
    draw_rect(hud, { R = 0.025, G = 0.035, B = 0.052, A = 0.90 }, 1,
        x, y, width, height)
    draw_rect(hud, config.Appearance.CustomAccentColor, 1,
        x, y, 3 * scale, height)
    draw_centered_text(
        hud, message, config.Appearance.PrimaryTextColor, 1,
        x + 8 * scale, x + width - 6 * scale,
        y + 5 * scale, 0.68 * scale, 0.48 * scale
    )
    return true
end

return ui_renderer
