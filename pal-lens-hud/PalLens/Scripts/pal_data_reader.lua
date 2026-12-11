local pal_data_reader = {}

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

local function string_value(value)
    value = unwrap(value)
    if value == nil then return nil end
    if type(value) == "string" then return value end
    local text = safe(nil, function() return value:ToString() end)
    if text ~= nil then return tostring(text) end
    text = safe(nil, function() return value:GetName() end)
    if text ~= nil then return tostring(text) end
    text = tostring(value)
    if text == "" or text:find("RemoteUnrealParam", 1, true) then return nil end
    return text
end

local function clean_text(value)
    local text = string_value(value)
    if text == nil then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" or text == "None" or text == "Unknown" then return nil end
    if text:lower():match("^ftext:%s*[%x]+$") then return nil end
    return text
end

local function out_text(value)
    if value == nil then return nil end
    for _, key in ipairs({
        "OutText", "outText", "outName", "OutName",
        "outDisplayName", "OutDisplayName", 1, 2,
    }) do
        local candidate = safe(nil, function() return value[key] end)
        local text = clean_text(candidate)
        if text ~= nil then return text end
    end
    return clean_text(value)
end

local function normalize_id(value)
    local text = clean_text(value) or ""
    text = text:gsub("^.-::", "")
    return text:lower()
end

local function normalize_asset_path(value)
    local path = clean_text(value)
    if path == nil then return nil end
    path = path:gsub("^.-['\"](/Game/)", "%1")
    path = path:gsub("['\"]$", "")
    if path:sub(1, 6) ~= "/Game/" then return nil end
    local object_name = path:match("([^/]+)$") or ""
    if not object_name:find("%.") then path = path .. "." .. object_name end
    return path
end

local function base_species_id(value)
    local text = normalize_id(value)
    for _, prefix in ipairs({ "boss_", "raid_", "gym_", "alpha_", "predator_" }) do
        if text:sub(1, #prefix) == prefix then
            return text:sub(#prefix + 1)
        end
    end
    return text
end

local function display_fallback(value)
    local text = clean_text(value)
    if text == nil then return nil end
    if text:match("^%-?%d+$") then return nil end
    text = text:gsub("^.-::", "")
    text = text:gsub("^[Bb][Oo][Ss][Ss]_", "")
    text = text:gsub("^[Rr][Aa][Ii][Dd]_", "")
    text = text:gsub("^[Gg][Yy][Mm]_", "")
    text = text:gsub("_", " ")
    text = text:gsub("([a-z0-9])([A-Z])", "%1 %2")
    text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return text ~= "" and text or nil
end

local function collect_array(values, maximum)
    local result = {}
    maximum = math.max(0, tonumber(maximum) or 32)
    if values == nil or maximum == 0 then return result end

    local function append(value)
        if #result >= maximum then return end
        value = unwrap(value)
        if value ~= nil then result[#result + 1] = value end
    end

    if type(values) == "table" then
        for _, value in ipairs(values) do
            append(value)
            if #result >= maximum then break end
        end
        if #result > 0 then return result end
    end

    local iterated = safe(false, function()
        values:ForEach(function(_, value) append(value) end)
        return true
    end)
    if iterated and #result > 0 then return result end

    local count = to_number(safe(nil, function() return values:GetArrayNum() end), nil)
    if count == nil then count = to_number(safe(nil, function() return #values end), 0) end
    count = math.min(maximum, math.max(0, math.floor(count or 0)))
    for index = 0, count - 1 do append(safe(nil, function() return values[index] end)) end
    if #result == 0 then
        for index = 1, count do append(safe(nil, function() return values[index] end)) end
    end
    return result
end

local function fixed_point(value)
    if value == nil then return nil end
    local raw = to_number(safe(nil, function() return value.Value end), nil)
    if raw == nil then raw = to_number(safe(nil, function() return value["Value"] end), nil) end
    if raw ~= nil then return raw / 1000 end
    return to_number(value, nil)
end

local function rounded(value)
    value = tonumber(value)
    return value and math.floor(value + 0.5) or nil
end

local ELEMENT = {
    none = 0, normal = 1, neutral = 1, fire = 2, water = 3,
    aqua = 3, leaf = 4, grass = 4, electricity = 5, electric = 5,
    thunder = 5, ice = 6, earth = 7, ground = 7, dark = 8, dragon = 9,
}

local ELEMENT_NAMES = {
    [0] = "Unknown", [1] = "Neutral", [2] = "Fire", [3] = "Water",
    [4] = "Grass", [5] = "Electric", [6] = "Ice", [7] = "Ground",
    [8] = "Dark", [9] = "Dragon",
}

local WORK_TYPES = {
    { id = 1, name = "Kindling" },
    { id = 2, name = "Watering" },
    { id = 3, name = "Planting" },
    { id = 4, name = "Electricity" },
    { id = 5, name = "Handiwork" },
    { id = 6, name = "Gathering" },
    { id = 7, name = "Lumbering" },
    { id = 8, name = "Mining" },
    { id = 9, name = "Oil Extraction" },
    { id = 10, name = "Medicine" },
    { id = 11, name = "Cooling" },
    { id = 12, name = "Transporting" },
    { id = 13, name = "Farming" },
}

local caches = {
    world_key = nil,
    pal_utility = nil,
    ui_utility = nil,
    master_utility = nil,
    character_database = nil,
    waza_database = nil,
    item_data_asset = nil,
    item_data_asset_attempted = false,
    passive_manager = nil,
    passive_rows = nil,
    waza_rows = nil,
    drop_rows = nil,
    names = {},
    passive_names = {},
    skill_names = {},
    item_names = {},
    item_icon_paths = {},
    portrait_paths = nil,
    capture_counts = nil,
    capture_time = -1000,
    ownership = nil,
    ownership_time = -1000,
}

local logger = function() end
local ITEM_DATA_ASSET_PATH =
    "/Game/Pal/DataAsset/Item/DA_StaticItemDataAsset"
local ITEM_DATA_ASSET_OBJECT_PATH =
    ITEM_DATA_ASSET_PATH .. ".DA_StaticItemDataAsset"

local function cache_object(field, path)
    if valid(caches[field]) then return caches[field] end
    local object = unwrap(safe(nil, function() return StaticFindObject(path) end))
    caches[field] = valid(object) and object or nil
    return caches[field]
end

local function pal_utility()
    return cache_object("pal_utility", "/Script/Pal.Default__PalUtility")
end

local function ui_utility()
    return cache_object("ui_utility", "/Script/Pal.Default__PalUIUtility")
end

local function master_utility()
    return cache_object(
        "master_utility",
        "/Script/Pal.Default__PalMasterDataTablesUtility"
    )
end

local function character_database(world)
    if valid(caches.character_database) then return caches.character_database end
    local utility = pal_utility()
    if not valid(utility) then return nil end
    local database = unwrap(safe(nil, function()
        return utility:GetDatabaseCharacterParameter(world)
    end))
    caches.character_database = valid(database) and database or nil
    return caches.character_database
end

local function build_portrait_paths(world)
    if caches.portrait_paths ~= nil then return caches.portrait_paths end
    caches.portrait_paths = {}
    local database = character_database(world)
    local table_object = valid(database) and unwrap(safe(nil, function()
        return database.CharacterIconDataTable
    end)) or nil
    if not valid(table_object) then return caches.portrait_paths end
    local ok, error_message = pcall(function()
        table_object:ForEachRow(function(row_name, row)
            local key = normalize_id(row_name)
            local icon = safe(nil, function() return row.Icon end)
            local path = normalize_asset_path(safe(nil, function()
                return icon.AssetPathName
            end))
            if key ~= "" and path ~= nil then caches.portrait_paths[key] = path end
        end)
    end)
    if not ok then logger("Portrait path cache failed: " .. tostring(error_message)) end
    return caches.portrait_paths
end

local function waza_database(world)
    if valid(caches.waza_database) then return caches.waza_database end
    local utility = pal_utility()
    if not valid(utility) then return nil end
    local database = unwrap(safe(nil, function()
        return utility:GetWazaDatabase(world)
    end))
    caches.waza_database = valid(database) and database or nil
    return caches.waza_database
end

local function item_data_asset()
    if valid(caches.item_data_asset) then return caches.item_data_asset end
    if caches.item_data_asset_attempted then return nil end
    caches.item_data_asset_attempted = true
    local asset = unwrap(safe(nil, function()
        return StaticFindObject(ITEM_DATA_ASSET_OBJECT_PATH)
    end))
    if not valid(asset) and type(LoadAsset) == "function" then
        asset = unwrap(safe(nil, function() return LoadAsset(ITEM_DATA_ASSET_PATH) end))
        if not valid(asset) then
            asset = unwrap(safe(nil, function()
                return StaticFindObject(ITEM_DATA_ASSET_OBJECT_PATH)
            end))
        end
    end
    caches.item_data_asset = valid(asset) and asset or nil
    return caches.item_data_asset
end

local function static_item_data(raw_id)
    local asset = item_data_asset()
    local item_map = valid(asset)
        and safe(nil, function() return asset.StaticItemDataMap end) or nil
    if item_map == nil then return nil, false, "static item-data map unavailable" end

    local item_data = nil
    local item_fname = safe(nil, function() return FName(raw_id) end)
    if item_fname ~= nil then
        item_data = unwrap(safe(nil, function() return item_map[item_fname] end))
    end
    if not valid(item_data) then
        item_data = unwrap(safe(nil, function() return item_map[raw_id] end))
    end
    if not valid(item_data) then
        local wanted = normalize_id(raw_id)
        item_data = unwrap(safe(nil, function()
            for map_key, map_value in pairs(item_map) do
                if normalize_id(map_key) == wanted then return map_value end
            end
            return nil
        end))
    end
    if valid(item_data) then return item_data, true, nil end
    return nil, false, "item ID absent from static item-data map"
end

local function resolve_item_icon_metadata(raw_id)
    local cache_key = normalize_id(raw_id)
    if cache_key == "" then
        return {
            item_id = tostring(raw_id or ""),
            static_data_found = false,
            icon_property = "unavailable",
            icon_path = nil,
            failure_reason = "empty item ID",
        }
    end
    local cached = caches.item_icon_paths[cache_key]
    if type(cached) == "table" then return cached end

    local item_data, found, failure_reason = static_item_data(raw_id)
    local result = {
        item_id = tostring(clean_text(raw_id) or raw_id or ""),
        static_data_found = found == true,
        icon_property = "unavailable",
        icon_path = nil,
        failure_reason = failure_reason,
    }
    local icon_path = nil
    if valid(item_data) then
        local icon_soft_path = safe(nil, function() return item_data.IconTexture end)
        if icon_soft_path ~= nil then
            result.icon_property = "IconTexture.AssetPathName"
        end
        icon_path = normalize_asset_path(safe(nil, function()
            return icon_soft_path.AssetPathName
        end))
        if icon_path == nil then icon_path = normalize_asset_path(icon_soft_path) end
    end
    if icon_path ~= nil then
        result.icon_path = icon_path
        result.failure_reason = nil
    elseif result.failure_reason == nil then
        result.failure_reason = "IconTexture.AssetPathName unavailable"
    end
    caches.item_icon_paths[cache_key] = result
    return result
end

local function passive_manager(world)
    if valid(caches.passive_manager) then return caches.passive_manager end
    local utility = pal_utility()
    if not valid(utility) then return nil end
    local manager = unwrap(safe(nil, function()
        return utility:GetPassiveSkillManager(world)
    end))
    caches.passive_manager = valid(manager) and manager or nil
    return caches.passive_manager
end

local function element_id(value)
    local numeric = to_number(value, nil)
    if numeric ~= nil then return math.floor(numeric + 0.5) end
    numeric = to_number(safe(nil, function() return value.Value end), nil)
    if numeric ~= nil then return math.floor(numeric + 0.5) end
    local key = (clean_text(value) or ""):gsub("^.-::", ""):lower()
    return ELEMENT[key]
end

local function localized_character_name(world, character_value)
    local key = normalize_id(character_value)
    if caches.names[key] ~= nil then return caches.names[key] or nil end

    local database = character_database(world)
    local localized = nil
    if valid(database) and character_value ~= nil then
        local out = {}
        local ok = pcall(function()
            database:GetLocalizedCharacterName(character_value, out)
        end)
        if ok then localized = out_text(out) end
    end
    if localized == nil or normalize_id(localized) == key then
        localized = display_fallback(character_value)
    end
    caches.names[key] = localized or false
    return localized
end

local function localized_passive_name(world, passive_value)
    local key = normalize_id(passive_value)
    if caches.passive_names[key] ~= nil then
        return caches.passive_names[key] or nil
    end

    local localized = nil
    local utility = ui_utility()
    if valid(utility) then
        local out = {}
        local ok = pcall(function()
            utility:GetPassiveSkillName(world, passive_value, out)
        end)
        if ok then localized = out_text(out) end
    end

    if localized == nil then
        local manager = passive_manager(world)
        local master = master_utility()
        if valid(manager) and valid(master) then
            local fname = safe(nil, function() return FName(clean_text(passive_value)) end)
            local text_id = fname and safe(nil, function()
                return manager:GetNameTextId(fname)
            end) or nil
            localized = text_id and clean_text(safe(nil, function()
                return master:GetLocalizedText(world, 16, text_id)
            end)) or nil
        end
    end
    localized = localized or display_fallback(passive_value)
    caches.passive_names[key] = localized or false
    return localized
end

local function localized_skill_name(world, skill_value)
    local key = normalize_id(skill_value)
    if caches.skill_names[key] ~= nil then return caches.skill_names[key] or nil end
    local localized = nil
    local utility = ui_utility()
    if valid(utility) then
        local out = {}
        local ok = pcall(function()
            utility:GetWazaName(world, skill_value, out)
        end)
        if ok then localized = out_text(out) end
    end
    localized = localized or display_fallback(skill_value)
    caches.skill_names[key] = localized or false
    return localized
end

local function localized_item_name(world, raw_id)
    local key = normalize_id(raw_id)
    if caches.item_names[key] ~= nil then return caches.item_names[key] or nil end
    local localized = nil
    local utility = ui_utility()
    if valid(utility) then
        local fname = safe(nil, function() return FName(raw_id) end)
        if fname ~= nil then
            local out = {}
            local ok = pcall(function() utility:GetItemName(world, fname, out) end)
            if ok then localized = out_text(out) end
        end
    end
    localized = localized or display_fallback(raw_id)
    caches.item_names[key] = localized or false
    return localized
end

local function build_passive_rows(world)
    if caches.passive_rows ~= nil then return caches.passive_rows end
    caches.passive_rows = {}
    local manager = passive_manager(world)
    local table_object = valid(manager)
        and unwrap(safe(nil, function() return manager.PassiveSkillDataTable end)) or nil
    if not valid(table_object) then return caches.passive_rows end

    local ok, error_message = pcall(function()
        table_object:ForEachRow(function(row_name, row)
            local key = normalize_id(row_name)
            if key ~= "" then
                local rank = to_number(safe(nil, function() return row.Rank end), nil)
                -- Rank is Palworld's overall passive classification. Raw effect
                -- signs are not a safe polarity test: for example, Dainty Eater
                -- has FullStomatch_Decrease=-10 but is beneficial and Rank=+1.
                -- Rank 0/unknown is intentionally neutral, including effects for
                -- which the game does not provide an overall direction.
                local polarity = "neutral"
                if rank and rank < 0 then polarity = "negative"
                elseif rank and rank > 0 then polarity = "positive" end
                caches.passive_rows[key] = {
                    rank = rank and math.floor(rank) or nil,
                    polarity = polarity,
                }
            end
        end)
    end)
    if not ok then logger("Passive table cache failed: " .. tostring(error_message)) end
    return caches.passive_rows
end

local function build_waza_rows(world)
    if caches.waza_rows ~= nil then return caches.waza_rows end
    caches.waza_rows = {}
    local database = waza_database(world)
    local table_object = valid(database)
        and unwrap(safe(nil, function() return database.WazaDataTable end)) or nil
    if not valid(table_object) then return caches.waza_rows end

    local ok, error_message = pcall(function()
        table_object:ForEachRow(function(row_name, row)
            local power = to_number(safe(nil, function() return row.DisplayPower end), nil)
            if power == nil or power < 0 then
                power = to_number(safe(nil, function() return row.Power end), nil)
            end
            local metadata = {
                power = power and math.floor(power + 0.5) or nil,
                element = element_id(safe(nil, function() return row.Element end)),
            }
            local row_key = normalize_id(row_name)
            local waza_type = safe(nil, function() return row.WazaType end)
            local type_key = normalize_id(waza_type)
            local numeric_type = to_number(waza_type, nil)
            if numeric_type == nil and waza_type ~= nil then
                numeric_type = to_number(safe(nil, function()
                    return waza_type.Value
                end), nil)
            end
            if row_key ~= "" then caches.waza_rows[row_key] = metadata end
            if type_key ~= "" then caches.waza_rows[type_key] = metadata end
            if numeric_type ~= nil then
                caches.waza_rows[tostring(math.floor(numeric_type + 0.5))] = metadata
            end
        end)
    end)
    if not ok then logger("Active skill table cache failed: " .. tostring(error_message)) end
    return caches.waza_rows
end

local function build_drop_rows(world)
    if caches.drop_rows ~= nil then return caches.drop_rows end
    caches.drop_rows = {}
    local database = character_database(world)
    local table_object = valid(database)
        and unwrap(safe(nil, function() return database.DropItemDataTable end)) or nil
    if not valid(table_object) then return caches.drop_rows end

    local ok, error_message = pcall(function()
        table_object:ForEachRow(function(_, row)
            local character = normalize_id(safe(nil, function() return row.CharacterID end))
            if character ~= "" then
                local entries = {}
                for index = 1, 10 do
                    local id = clean_text(safe(nil, function()
                        return row["ItemId" .. tostring(index)]
                    end))
                    local chance = to_number(safe(nil, function()
                        return row["Rate" .. tostring(index)]
                    end), nil)
                    if id and id ~= "None" and chance and chance > 0 and chance <= 100 then
                        local minimum = math.max(0, rounded(safe(1, function()
                            return row["min" .. tostring(index)]
                        end)) or 1)
                        local maximum = math.max(minimum, rounded(safe(minimum, function()
                            return row["Max" .. tostring(index)]
                        end)) or minimum)
                        entries[#entries + 1] = {
                            id = id,
                            chance = chance,
                            minimum = minimum,
                            maximum = maximum,
                        }
                    end
                end
                if #entries > 0 then
                    local rows = caches.drop_rows[character] or {}
                    rows[#rows + 1] = {
                        level = rounded(safe(0, function() return row.Level end)) or 0,
                        entries = entries,
                    }
                    caches.drop_rows[character] = rows
                end
            end
        end)
    end)
    if not ok then logger("Drop table cache failed: " .. tostring(error_message)) end
    for _, rows in pairs(caches.drop_rows) do
        table.sort(rows, function(left, right) return left.level < right.level end)
    end
    return caches.drop_rows
end

local function read_capture_counts(controller, ttl)
    local now = os.clock()
    if type(caches.capture_counts) == "table"
        and now - caches.capture_time < ttl then
        return caches.capture_counts
    end

    local player_state = unwrap(safe(nil, function()
        return controller:GetPalPlayerState()
    end))
    if not valid(player_state) then
        player_state = unwrap(safe(nil, function() return controller.PlayerState end))
    end
    if not valid(player_state) then return nil end

    local record = safe(nil, function() return player_state:GetRecordData() end)
    local map = record and safe(nil, function()
        return record.PalCaptureCount or record["PalCaptureCount"]
    end) or nil
    local items = map and safe(nil, function() return map.Items or map["Items"] end) or nil
    if items == nil then return nil end

    local result = {}
    local values = collect_array(items, 4096)
    for _, entry in ipairs(values) do
        local key = normalize_id(safe(nil, function()
            return entry.Key or entry["Key"]
        end))
        local value = to_number(safe(nil, function()
            return entry.Value or entry["Value"]
        end), nil)
        if key ~= "" and value ~= nil then result[key] = math.max(0, rounded(value) or 0) end
    end
    caches.capture_counts = result
    caches.capture_time = now
    return result
end

local function read_ownership(controller, ttl)
    local now = os.clock()
    if type(caches.ownership) == "table" and now - caches.ownership_time < ttl then
        return caches.ownership
    end

    local player_state = unwrap(safe(nil, function()
        return controller:GetPalPlayerState()
    end))
    if not valid(player_state) then
        player_state = unwrap(safe(nil, function() return controller.PlayerState end))
    end
    if not valid(player_state) then return nil end
    local storage = unwrap(safe(nil, function() return player_state:GetPalStorage() end))
    local container = valid(storage)
        and unwrap(safe(nil, function() return storage.TargetContainer end)) or nil
    if not valid(container) then return nil end

    local capacity = math.min(4096, math.max(0, math.floor(to_number(
        safe(nil, function() return container:Num() end), 0
    ))))
    local result = {}
    for index = 0, capacity - 1 do
        local slot = unwrap(safe(nil, function() return container:Get(index) end))
        if valid(slot) and safe(true, function() return slot:IsEmpty() end) ~= true then
            local handle = unwrap(safe(nil, function() return slot:GetHandle() end))
            local parameter = valid(handle)
                and unwrap(safe(nil, function() return handle:TryGetIndividualParameter() end))
                or nil
            if valid(parameter) then
                local species = base_species_id(safe(nil, function()
                    return parameter:GetCharacterID()
                end))
                if species ~= "" then
                    local item = result[species] or { total = 0, lucky = 0 }
                    item.total = item.total + 1
                    local save_parameter = safe(nil, function() return parameter.SaveParameter end)
                    if save_parameter
                        and safe(false, function() return save_parameter.IsRarePal end) == true then
                        item.lucky = item.lucky + 1
                    end
                    result[species] = item
                end
            end
        end
    end
    caches.ownership = result
    caches.ownership_time = now
    return result
end

local function read_gender(parameter)
    local value = safe(nil, function() return parameter:GetGenderType() end)
    local numeric = to_number(value, nil)
    if numeric == nil then
        numeric = to_number(safe(nil, function()
            return parameter.SaveParameter.Gender
        end), nil)
    end
    if numeric == 1 then return "Male" end
    if numeric == 2 then return "Female" end
    local text = clean_text(value)
    if text then
        text = text:gsub("^.-::", "")
        if text == "Male" or text == "Female" then return text end
    end
    return nil
end

local function read_elements(component)
    local first = element_id(safe(nil, function() return component.ElementType1 end))
    local second = element_id(safe(nil, function() return component.ElementType2 end))
    local result = {}
    if first and first > 0 then result[#result + 1] = first end
    if second and second > 0 and second ~= first then result[#result + 1] = second end
    return result
end

local function read_dynamic(parameter, data)
    local hp = fixed_point(safe(nil, function() return parameter:GetHP() end))
    local max_hp = to_number(safe(nil, function() return parameter:GetMaxHP() end), nil)
    if hp == nil then hp = max_hp end
    if hp ~= nil then data.hp = rounded(hp) end
    if max_hp ~= nil and max_hp > 0 then data.max_hp = rounded(max_hp) end
    data.attack = rounded(safe(data.attack, function()
        return parameter:GetShotAttack_withBuff()
    end))
    data.defense = rounded(safe(data.defense, function()
        return parameter:GetDefense_withBuff()
    end))
    if data.is_pal then
        data.work_speed = rounded(safe(data.work_speed, function()
            return parameter:GetCraftSpeed_withBuff()
        end))
    end
end

local function reveal_allowed(capture_count, threshold)
    threshold = math.max(0, math.floor(tonumber(threshold) or 0))
    if threshold == 0 then return true end
    return capture_count ~= nil and capture_count >= threshold
end

function pal_data_reader.configure(options)
    if type(options) == "table" and type(options.log) == "function" then
        logger = options.log
    end
end

function pal_data_reader.clear_world(world_key)
    caches.world_key = world_key
    caches.pal_utility = nil
    caches.ui_utility = nil
    caches.master_utility = nil
    caches.character_database = nil
    caches.waza_database = nil
    caches.item_data_asset = nil
    caches.item_data_asset_attempted = false
    caches.passive_manager = nil
    caches.passive_rows = nil
    caches.waza_rows = nil
    caches.drop_rows = nil
    caches.names = {}
    caches.passive_names = {}
    caches.skill_names = {}
    caches.item_names = {}
    caches.item_icon_paths = {}
    caches.portrait_paths = nil
    caches.capture_counts = nil
    caches.capture_time = -1000
    caches.ownership = nil
    caches.ownership_time = -1000
end

function pal_data_reader.read(context, config)
    if type(context) ~= "table" or not valid(context.parameter) then return nil end
    local parameter = context.parameter
    local controller = context.controller
    local content = config.Content
    local reveal = config.Reveal
    local performance = config.Performance

    local character_value = safe(nil, function() return parameter:GetCharacterID() end)
    local character_id = clean_text(character_value)
    if character_id == nil then return nil end
    local normalized = normalize_id(character_id)
    local base_id = base_species_id(character_id)
    local level = rounded(safe(nil, function() return parameter:GetLevel() end))

    local capture_counts = nil
    if context.is_pal and (
        content.ShowCaptureCount or content.ShowCaptureProgress
        or reveal.MinimumCaptureCountForIVs > 0
        or reveal.MinimumCaptureCountForPassives > 0
        or reveal.MinimumCaptureCountForActiveSkills > 0
        or reveal.MinimumCaptureCountForWorkSuitability > 0
        or reveal.MinimumCaptureCountForDrops > 0
    ) then
        capture_counts = read_capture_counts(controller, 0.75)
    end
    local capture_count = capture_counts and (
        capture_counts[normalized] or capture_counts[base_id]
    ) or nil
    if capture_count == nil and capture_counts and normalized:sub(1, 5) == "boss_" then
        capture_count = capture_counts[normalized:sub(6)]
    end
    if capture_count == nil and capture_counts ~= nil then capture_count = 0 end

    local save_parameter = safe(nil, function() return parameter.SaveParameter end)
    local lucky = save_parameter
        and safe(false, function() return save_parameter.IsRarePal end) == true
        or false
    local upper_id = normalized:upper()
    local alpha = context.is_pal and upper_id:sub(1, 5) == "BOSS_"
    local boss = context.is_pal and (
        upper_id:sub(1, 5) == "RAID_" or upper_id:sub(1, 4) == "GYM_"
    )
    local predator = context.is_pal and upper_id:sub(1, 9) == "PREDATOR_"

    local data = {
        is_pal = context.is_pal,
        internal_id = character_id,
        species_id = base_id,
        portrait_path = content.ShowPalPortrait
            and build_portrait_paths(controller)[base_id] or nil,
        name = localized_character_name(controller, character_value)
            or (context.is_pal and "Unknown Pal" or "Human NPC"),
        level = level,
        gender = content.ShowGender and read_gender(parameter) or nil,
        elements = context.is_pal and read_elements(context.component) or {},
        element_names = {},
        alpha = alpha,
        lucky = lucky,
        boss = boss,
        predator = predator,
        human = not context.is_pal,
        hp = nil,
        max_hp = nil,
        attack = nil,
        defense = nil,
        work_speed = nil,
        iv = nil,
        passives = {},
        active_skills = {},
        works = {},
        drops = {},
        capture_count = capture_count,
        capture_goal = math.max(
            5,
            reveal.MinimumCaptureCountForIVs,
            reveal.MinimumCaptureCountForPassives,
            reveal.MinimumCaptureCountForActiveSkills,
            reveal.MinimumCaptureCountForWorkSuitability,
            reveal.MinimumCaptureCountForDrops
        ),
        owned_count = nil,
        lucky_owned_count = nil,
        unavailable = {},
    }

    for _, id in ipairs(data.elements) do
        data.element_names[#data.element_names + 1] = ELEMENT_NAMES[id] or "Unknown"
    end
    read_dynamic(parameter, data)

    if context.is_pal and reveal_allowed(
        capture_count, reveal.MinimumCaptureCountForIVs
    ) and save_parameter then
        local function iv(field)
            local value = rounded(safe(nil, function() return save_parameter[field] end))
            if value and value >= 0 and value <= 100 then return value end
            return nil
        end
        data.iv = {
            hp = iv("Talent_HP"),
            attack = iv("Talent_Shot"),
            defense = iv("Talent_Defense"),
        }
        if data.iv.hp == nil and data.iv.attack == nil and data.iv.defense == nil then
            data.iv = nil
        end
    end

    if reveal_allowed(capture_count, reveal.MinimumCaptureCountForPassives)
        and save_parameter then
        local rows = build_passive_rows(controller)
        local values = collect_array(safe(nil, function()
            return save_parameter.PassiveSkillList
        end), math.max(4, content.MaximumPassiveRows))
        for _, passive_value in ipairs(values) do
            local key = normalize_id(passive_value)
            local metadata = rows[key] or {}
            local name = localized_passive_name(controller, passive_value)
            if name then
                data.passives[#data.passives + 1] = {
                    name = name,
                    rank = metadata.rank,
                    polarity = metadata.polarity or "neutral",
                }
            end
        end
    end

    if context.is_pal and reveal_allowed(
        capture_count, reveal.MinimumCaptureCountForActiveSkills
    ) and save_parameter then
        local rows = build_waza_rows(controller)
        local values = collect_array(safe(nil, function()
            return save_parameter.EquipWaza
        end), math.max(3, content.MaximumActiveSkillRows))
        for _, skill_value in ipairs(values) do
            local key = normalize_id(skill_value)
            local metadata = rows[key] or {}
            local name = localized_skill_name(controller, skill_value)
            if name then
                data.active_skills[#data.active_skills + 1] = {
                    name = name,
                    power = metadata.power,
                    element = metadata.element,
                }
            end
        end
    end

    if context.is_pal and reveal_allowed(
        capture_count, reveal.MinimumCaptureCountForWorkSuitability
    ) then
        for _, work in ipairs(WORK_TYPES) do
            if safe(false, function()
                return parameter:HasWorkSuitability(work.id)
            end) == true then
                local rank = rounded(safe(nil, function()
                    return parameter:GetWorkSuitabilityRankWithCharacterRank(work.id)
                end))
                if rank == nil then
                    rank = rounded(safe(nil, function()
                        return parameter:GetWorkSuitabilityRank(work.id)
                    end))
                end
                data.works[#data.works + 1] = {
                    id = work.id, name = work.name, rank = rank,
                }
            end
        end
    end

    if context.is_pal and reveal_allowed(
        capture_count, reveal.MinimumCaptureCountForDrops
    ) then
        local all_rows = build_drop_rows(controller)
        local rows = all_rows[normalized] or all_rows[base_id]
        if rows == nil then
            for _, prefix in ipairs({ "boss_", "raid_", "gym_" }) do
                if normalized:sub(1, #prefix) == prefix then
                    rows = all_rows[normalized:sub(#prefix + 1)]
                    if rows then break end
                end
            end
        end
        if rows and #rows > 0 then
            local selected = rows[1]
            for _, row in ipairs(rows) do
                if row.level <= (level or 0) then selected = row else break end
            end
            for _, entry in ipairs(selected.entries) do
                local icon_resolution = content.ShowDropIcons
                    and resolve_item_icon_metadata(entry.id) or nil
                data.drops[#data.drops + 1] = {
                    name = localized_item_name(controller, entry.id),
                    id = entry.id,
                    minimum = entry.minimum,
                    maximum = entry.maximum,
                    chance = entry.chance,
                    icon_path = icon_resolution and icon_resolution.icon_path or nil,
                    icon_resolution = icon_resolution,
                }
            end
        end
    end

    if context.is_pal and (content.ShowOwnedCount or content.ShowLuckyCount) then
        local ownership = read_ownership(
            controller,
            math.max(1, tonumber(performance.OwnershipCacheSeconds) or 5)
        )
        if ownership ~= nil then
            local item = ownership[base_id]
            data.owned_count = item and item.total or 0
            data.lucky_owned_count = item and item.lucky or 0
        end
    end

    if data.hp == nil or data.max_hp == nil then data.unavailable.health = true end
    if data.iv == nil then data.unavailable.iv = true end
    if capture_count == nil then data.unavailable.capture_count = true end
    if data.owned_count == nil then data.unavailable.owned_count = true end
    data.unavailable.alpha_owned_count = true
    data.unavailable.capture_chance = true
    data.unavailable.active_cooldown = true
    local has_item_icon = false
    for _, drop in ipairs(data.drops) do
        if drop.icon_path ~= nil then has_item_icon = true; break end
    end
    data.unavailable.item_icons = not has_item_icon
    return data
end

local function refresh_footer_data(context, data, config)
    if type(config) ~= "table" or not context.is_pal then return end
    local content = config.Content or {}
    local controller = context.controller
    local normalized = normalize_id(data.internal_id)
    local base_id = data.species_id or base_species_id(data.internal_id)

    if content.ShowCaptureProgress or content.ShowCaptureCount then
        local capture_counts = read_capture_counts(controller, 0.75)
        if capture_counts ~= nil then
            local count = capture_counts[normalized] or capture_counts[base_id]
            if count == nil and normalized:sub(1, 5) == "boss_" then
                count = capture_counts[normalized:sub(6)]
            end
            data.capture_count = count or 0
            data.unavailable.capture_count = nil
        elseif data.capture_count == nil then
            data.unavailable.capture_count = true
        end
    end

    if content.ShowOwnedCount or content.ShowLuckyCount then
        local ownership = read_ownership(
            controller,
            math.max(
                1,
                tonumber((config.Performance or {}).OwnershipCacheSeconds) or 5
            )
        )
        if ownership ~= nil then
            local item = ownership[base_id]
            data.owned_count = item and item.total or 0
            data.lucky_owned_count = item and item.lucky or 0
            data.unavailable.owned_count = nil
        elseif data.owned_count == nil then
            data.unavailable.owned_count = true
        end
    end
end

function pal_data_reader.refresh_dynamic(context, data, config)
    if type(context) ~= "table" or type(data) ~= "table"
        or not valid(context.parameter) then
        return false
    end
    read_dynamic(context.parameter, data)
    data.unavailable = type(data.unavailable) == "table" and data.unavailable or {}
    refresh_footer_data(context, data, config)
    return true
end

pal_data_reader.resolve_item_icon_metadata = resolve_item_icon_metadata

return pal_data_reader
