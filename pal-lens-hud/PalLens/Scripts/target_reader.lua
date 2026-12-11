local target_reader = {}
local BASE_CAMP_CONTROLLER_CLASS_PATH =
    "/Game/Pal/Blueprint/Controller/Monster/BP_MonsterAIController_BaseCamp."
    .. "BP_MonsterAIController_BaseCamp_C"
local base_camp_controller_class = nil
local base_class_checked = false
local cached_player_character_class = nil
local player_class_checked = false
local cached_pal_utility = nil
local pal_utility_checked = false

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

local function number(value, fallback)
    value = unwrap(value)
    local result = tonumber(value)
    if result == nil then return fallback end
    return result
end

local function xyz(vector)
    if vector == nil then return nil end
    local x = number(safe(nil, function() return vector.X end), nil)
    local y = number(safe(nil, function() return vector.Y end), nil)
    local z = number(safe(nil, function() return vector.Z end), nil)
    if x == nil or y == nil or z == nil then return nil end
    return x, y, z
end

-- AActor exposes the Blueprint-callable location accessor reliably through
-- UE4SS in the current game. The native GetActorLocation wrapper returned nil
-- for valid reticle actors in the user's Palworld 1.0 runtime.
local function actor_location(actor)
    actor = unwrap(actor)
    if not valid(actor) then return nil end
    return safe(nil, function() return actor:K2_GetActorLocation() end)
end

local function object_key(object)
    if not valid(object) then return nil end
    local key = tostring(safe("", function() return object:GetFullName() end))
    if key == "" then key = tostring(object) end
    if key == "" then return nil end
    return key
end

local function parameter_component(target)
    if not valid(target) then return nil end
    local component = unwrap(safe(nil, function()
        return target:GetCharacterParameterComponent()
    end))
    if not valid(component) then
        component = unwrap(safe(nil, function()
            return target.CharacterParameterComponent
        end))
    end
    return valid(component) and component or nil
end

local function static_parameter_component(target)
    if not valid(target) then return nil end
    local component = unwrap(safe(nil, function()
        return target.StaticCharacterParameterComponent
    end))
    return valid(component) and component or nil
end

local function player_character_class()
    if valid(cached_player_character_class) then return cached_player_character_class end
    if player_class_checked then return nil end
    player_class_checked = true
    local class = unwrap(safe(nil, function()
        return StaticFindObject("/Script/Pal.PalPlayerCharacter")
    end))
    cached_player_character_class = valid(class) and class or nil
    return cached_player_character_class
end

local function is_player_target(target, local_pawn)
    if not valid(target) then return false end
    if target == local_pawn then return true end

    local class = player_character_class()
    if valid(class) and safe(false, function() return target:IsA(class) end) == true then
        return true
    end
    if safe(false, function() return target:IsPlayerControlled() end) == true then
        return true
    end

    local controller = unwrap(safe(nil, function() return target:GetController() end))
    if not valid(controller) then
        controller = unwrap(safe(nil, function() return target.Controller end))
    end
    if valid(controller)
        and safe(false, function() return controller:IsPlayerController() end) == true then
        return true
    end

    local player_state = unwrap(safe(nil, function() return target.PlayerState end))
    if not valid(player_state) then
        player_state = unwrap(safe(nil, function() return target:GetPlayerState() end))
    end
    if valid(player_state) then return true end

    local name = string.lower(tostring(safe("", function()
        local target_class = target:GetClass()
        return valid(target_class) and target_class:GetFullName() or target:GetFullName()
    end)))
    return name:find("palplayercharacter", 1, true) ~= nil
        or name:find("bp_playercharacter", 1, true) ~= nil
        or name:find("bp_playerbase", 1, true) ~= nil
        or name:find("/character/player/", 1, true) ~= nil
end

local function base_controller_class()
    if valid(base_camp_controller_class) then return base_camp_controller_class end
    if base_class_checked then return nil end
    base_class_checked = true
    local class = unwrap(safe(nil, function()
        return StaticFindObject(BASE_CAMP_CONTROLLER_CLASS_PATH)
    end))
    base_camp_controller_class = valid(class) and class or nil
    return base_camp_controller_class
end

function target_reader.classify_assignment(target)
    if not valid(target) then
        return { base_assigned = nil, source = "invalid target" }
    end
    local controller = unwrap(safe(nil, function() return target:GetController() end))
    if not valid(controller) then
        controller = unwrap(safe(nil, function() return target.Controller end))
    end
    if not valid(controller) then
        return {
            base_assigned = nil,
            source = "target controller unavailable",
        }
    end
    local class = base_controller_class()
    local is_base = valid(class)
        and safe(false, function() return controller:IsA(class) end) == true
    local controller_name = ""
    if not is_base then
        controller_name = tostring(safe("", function()
            local controller_class = controller:GetClass()
            return valid(controller_class)
                and controller_class:GetFullName() or controller:GetFullName()
        end))
        is_base = controller_name:find(
            "BP_MonsterAIController_BaseCamp_C", 1, true
        ) ~= nil
    end
    return {
        base_assigned = is_base,
        source = is_base
            and "BP_MonsterAIController_BaseCamp controller class"
            or "non-BaseCamp target controller class",
        controller_class = controller_name,
    }
end

local function usable_candidate(candidate, pawn)
    candidate = unwrap(candidate)
    if not valid(candidate) or candidate == pawn then return nil end
    if is_player_target(candidate, pawn) then return nil end
    return candidate
end

local function character_is_aiming(character)
    if not valid(character) then return false end
    local shooter = unwrap(safe(nil, function() return character.ShooterComponent end))
    if not valid(shooter) then return false end
    local aiming = safe(nil, function() return shooter:IsAiming() end)
    if aiming ~= nil then return aiming == true end
    return safe(false, function() return shooter:IsRequestAiming() end) == true
end

local function player_is_aiming(controller, pawn)
    if character_is_aiming(pawn) then return true end
    if safe(false, function() return controller:IsRiding() end) ~= true then
        return false
    end

    local default_player = unwrap(safe(nil, function()
        return controller:GetDefaultPlayerCharacter()
    end))
    if valid(default_player) and default_player ~= pawn
        and character_is_aiming(default_player) then
        return true
    end

    local rider = unwrap(safe(nil, function()
        return controller:GetRiderCharacter()
    end))
    return valid(rider) and rider ~= pawn and rider ~= default_player
        and character_is_aiming(rider)
end

local function aimed_candidate(controller, pawn)
    -- While mounted, controller.Pawn may be the ridden Pal. Prefer the
    -- controller-owned reticle target when the controlled pawn has no shooter.
    local shooter = unwrap(safe(nil, function() return pawn.ShooterComponent end))
    if not valid(shooter) then
        local mounted_target = usable_candidate(safe(nil, function()
            return controller.AutoAimTarget
        end), pawn)
        if valid(mounted_target) then return mounted_target end
    end

    local component = parameter_component(pawn)
    if valid(component) then
        local target = usable_candidate(safe(nil, function()
            return component.ReticleTargetActor
        end), pawn)
        if valid(target) then return target end

        target = usable_candidate(safe(nil, function()
            return component:GetReticleTargetActor()
        end), pawn)
        if valid(target) then return target end
    end

    local target = usable_candidate(safe(nil, function()
        return controller.AutoAimTarget
    end), pawn)
    if valid(target) then return target end
    return nil
end

local function within_distance(pawn, target, maximum)
    maximum = math.max(1, tonumber(maximum) or 3500)
    local from = actor_location(pawn)
    local to = actor_location(target)
    local fx, fy, fz = xyz(from)
    local tx, ty, tz = xyz(to)
    -- UE4SS can expose a valid reticle actor while one of these FVector
    -- wrappers is temporarily unreadable. Treat that as "unknown", not
    -- "outside range"; the working reference relies on reticle + aim cone and
    -- does not reject a target solely because location reflection failed.
    if fx == nil or tx == nil then return nil, nil end
    local dx, dy, dz = tx - fx, ty - fy, tz - fz
    local distance_squared = dx * dx + dy * dy + dz * dz
    return distance_squared <= (maximum * maximum), math.sqrt(distance_squared)
end

local function inside_aim_cone(controller, target)
    local manager = unwrap(safe(nil, function()
        return controller.PlayerCameraManager
    end))
    if not valid(manager) then return true end

    local camera_location = safe(nil, function()
        return manager:GetCameraLocation()
    end)
    local camera_rotation = safe(nil, function()
        return manager:GetCameraRotation()
    end)
    if camera_location == nil then
        camera_location = safe(nil, function()
            return manager.CameraCachePrivate.POV.Location
        end)
    end
    if camera_rotation == nil then
        camera_rotation = safe(nil, function()
            return manager.CameraCachePrivate.POV.Rotation
        end)
    end
    if camera_rotation == nil then
        camera_rotation = safe(nil, function()
            return controller:GetControlRotation()
        end)
    end

    local target_location = actor_location(target)
    local cx, cy, cz = xyz(camera_location)
    local tx, ty, tz = xyz(target_location)
    if cx == nil or tx == nil or camera_rotation == nil then return true end

    local pitch = number(safe(nil, function() return camera_rotation.Pitch end), nil)
    local yaw = number(safe(nil, function() return camera_rotation.Yaw end), nil)
    if pitch == nil or yaw == nil then return true end

    local pitch_rad, yaw_rad = math.rad(pitch), math.rad(yaw)
    local cos_pitch = math.cos(pitch_rad)
    local fx = cos_pitch * math.cos(yaw_rad)
    local fy = cos_pitch * math.sin(yaw_rad)
    local fz = math.sin(pitch_rad)
    local dx, dy, dz = tx - cx, ty - cy, tz - cz
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    if distance < 1 then return true end

    local radius = 60
    local capsule = unwrap(safe(nil, function()
        return target:GetCapsuleComponent()
    end))
    if valid(capsule) then
        radius = math.max(radius, number(safe(nil, function()
            return capsule:GetScaledCapsuleRadius()
        end), radius))
        radius = math.max(radius, number(safe(nil, function()
            return capsule:GetScaledCapsuleHalfHeight()
        end), radius) * 0.9)
    end

    local dot = (fx * dx + fy * dy + fz * dz) / distance
    local angular_radius = math.deg(math.atan(radius / distance))
    local allowance = math.min(8, math.max(1.75, angular_radius + 1.75))
    return dot >= math.cos(math.rad(allowance))
end

local function is_pal(target, static_component)
    if valid(static_component) then
        local value = safe(nil, function() return static_component.IsPal end)
        if value ~= nil then return value == true end
    end

    if not valid(cached_pal_utility) and not pal_utility_checked then
        pal_utility_checked = true
        local utility = unwrap(safe(nil, function()
            return StaticFindObject("/Script/Pal.Default__PalUtility")
        end))
        cached_pal_utility = valid(utility) and utility or nil
    end
    local utility = cached_pal_utility
    return valid(utility)
        and safe(false, function() return utility:IsPalMonster(target) end) == true
end

function target_reader.acquire(
    controller, maximum_distance, analyze_humans, require_aim_input
)
    controller = unwrap(controller)
    if not valid(controller) then return nil, "controller" end
    local pawn = unwrap(safe(nil, function() return controller.Pawn end))
    if not valid(pawn) then return nil, "pawn" end
    -- A current reticle target plus the camera-cone check proves that the
    -- crosshair is on this actor. Requiring ShooterComponent:IsAiming blocked
    -- ordinary crosshair targeting in the user's current runtime. The stricter
    -- working-reference behavior remains available as an opt-in setting.
    if require_aim_input == true and not player_is_aiming(controller, pawn) then
        return nil, "not_aiming"
    end

    local target = aimed_candidate(controller, pawn)
    if not valid(target) then return nil, "no_target" end
    if is_player_target(target, pawn) then return nil, "player" end
    local in_range, measured_distance = within_distance(
        pawn, target, maximum_distance
    )
    if in_range == false then
        return nil, "range"
    end
    if not inside_aim_cone(controller, target) then return nil, "aim_cone" end

    local component = parameter_component(target)
    if not valid(component) then return nil, "parameter_component" end
    local parameter = unwrap(safe(nil, function()
        return component.IndividualParameter
    end))
    if not valid(parameter) then return nil, "individual_parameter" end

    local static_component = static_parameter_component(target)
    local pal = is_pal(target, static_component)
    if not pal and analyze_humans ~= true then return nil, "human_disabled" end

    return {
        actor = target,
        actor_key = object_key(target),
        controller = controller,
        pawn = pawn,
        pawn_key = object_key(pawn),
        component = component,
        parameter = parameter,
        static_component = static_component,
        is_pal = pal,
        measured_distance = measured_distance,
        distance_unavailable = in_range == nil,
    }
end

function target_reader.validate(context)
    return type(context) == "table"
        and valid(context.actor)
        and valid(context.controller)
        and valid(context.pawn)
        and valid(context.component)
        and valid(context.parameter)
        and not is_player_target(context.actor, context.pawn)
end

function target_reader.valid(object)
    return valid(object)
end

function target_reader.safe(default_value, callback)
    return safe(default_value, callback)
end

function target_reader.xyz(vector)
    return xyz(vector)
end

function target_reader.clear_world()
    base_camp_controller_class = nil
    base_class_checked = false
    cached_player_character_class = nil
    player_class_checked = false
    cached_pal_utility = nil
    pal_utility_checked = false
end

return target_reader
