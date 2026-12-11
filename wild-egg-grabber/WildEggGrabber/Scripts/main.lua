local function log(message)
    print("[WildEggGrabber] " .. message .. "\n")
end

local loaded, config = pcall(require, "config")
if not loaded or type(config) ~= "table" then
    log("Collection disabled: could not load Scripts/config.lua.")
    return
end
if config.Enabled ~= true then return end
if config.CollectWildEggs == false and config.CollectBreedingFarmEggs == false then return end

local function finite(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function inRange(value, minimum, maximum)
    return finite(value) and value >= minimum and value <= maximum
end

local modifiedExtra = config.ModifiedPickupMaxExtraEggs
if type(config.CollectWildEggs) ~= "boolean" or type(config.CollectBreedingFarmEggs) ~= "boolean"
    or not inRange(config.WildEggRadius, 1, 200)
    or not inRange(config.BreedingFarmEggRadius, 1, 200)
    or not inRange(config.CollectionIntervalSeconds, 0.25, 30)
    or not inRange(config.StartupWarmupSeconds, 0, 300)
    or (modifiedExtra ~= nil and modifiedExtra ~= false
        and (not inRange(modifiedExtra, 1, 2147483646) or modifiedExtra % 1 ~= 0))
    or type(config.FilterByRarity) ~= "boolean"
    or type(config.AllowedRarities) ~= "table" then
    log("Collection disabled: invalid settings in Scripts/config.lua.")
    return
end

local intervalMs = math.ceil(config.CollectionIntervalSeconds * 1000)
local warmupMs = math.ceil(config.StartupWarmupSeconds * 1000)
local wildRadiusSquared = config.CollectWildEggs and (config.WildEggRadius * 100) ^ 2 or 0
local farmRadiusSquared = config.CollectBreedingFarmEggs and (config.BreedingFarmEggRadius * 100) ^ 2 or 0
local maxRadiusSquared = math.max(wildRadiusSquared, farmRadiusSquared)
local eggModelClass = "/Script/Pal.PalMapObjectPalEggModel"
local eggActorClass = "/Script/Pal.PalMapObjectPalEgg"
local farmModelClass = "/Script/Pal.PalMapObjectBreedFarmModel"
local farmActorClass = "/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_BreedFarm.BP_BuildObject_BreedFarm_C"
local playerCharacterClass = "/Script/Pal.PalPlayerCharacter"
local eggFamily = {
    Normal = true, Fire = true, Water = true, Leaf = true, Electricity = true,
    Ice = true, Earth = true, Dark = true, Dragon = true, WorldTree = true, MutationPal = true,
}

local state = { generation = 0, elapsed = 0, loading = false, nextControllerLookup = 0 }

local function valid(object)
    local kind = type(object)
    return (kind == "userdata" or kind == "table")
        and type(object.IsValid) == "function" and object:IsValid() == true
end

local function address(object)
    if valid(object) then return object:GetAddress() end
end

local function same(a, b)
    local id = address(a)
    return id ~= nil and id == address(b)
end

local function liveActor(actor)
    return valid(actor) and actor:IsActorBeingDestroyed() == false
end

local function actorInWorld(actor, world)
    return liveActor(actor) and same(actor:GetWorld(), world)
end

local function guidKey(guid)
    if not guid then return nil end
    local a, b, c, d = guid.A, guid.B, guid.C, guid.D
    if not finite(a) or not finite(b) or not finite(c) or not finite(d) then return nil end
    if a == 0 and b == 0 and c == 0 and d == 0 then return "" end
    return table.concat({ a, b, c, d }, "/")
end

local function debugStatus(message)
    if not config.DebugLogging then return end
    if state.lastStatus == message and state.elapsed < state.repeatDebugAt then return end
    if state.elapsed < (state.nextDebug or 0) then return end
    state.lastStatus = message
    state.nextDebug = state.elapsed + 2000
    state.repeatDebugAt = state.elapsed + 15000
    log(message)
end

local function resetSession()
    state.generation = state.generation + 1
    state.session = nil
end

local function playerContext()
    local pc = state.controller
    if not liveActor(pc) then
        state.controller = nil
        if state.elapsed < state.nextControllerLookup then return nil, "local PalPlayerController not found" end
        state.nextControllerLookup = state.elapsed + 3000
        for _, candidate in ipairs(FindAllOf("PalPlayerController") or {}) do
            if liveActor(candidate) and candidate:IsLocalPlayerController() == true then
                pc = candidate
                state.controller = candidate
                break
            end
        end
    end
    if not liveActor(pc) or pc:IsLocalPlayerController() ~= true then
        state.controller = nil
        return nil, "local PalPlayerController not found"
    end

    local world = pc:GetWorld()
    if not valid(world) then return nil, "controller world unavailable" end
    local gameState = world.GameState
    if not actorInWorld(gameState, world) or not gameState:IsA("/Script/Pal.PalGameStateInGame") then
        return nil, "in-game PalGameStateInGame unavailable"
    end
    if not actorInWorld(world.AuthorityGameMode, world) then return nil, "local AuthorityGameMode unavailable" end

    local ps = pc.PlayerState
    if not actorInWorld(ps, world) or not ps:IsA("/Script/Pal.PalPlayerState") then
        return nil, "controller's PalPlayerState unavailable"
    end
    local playerKey = guidKey(ps.PlayerUId)
    local worldKey = tostring(address(world)) .. "/" .. tostring(address(gameState))
    if not playerKey or playerKey == "" then return nil, "player GUID unavailable" end

    local context = { world = world, worldKey = worldKey, pc = pc, ps = ps, playerKey = playerKey }
    -- A playable saved world can leave the initial spawn selection flag unset.
    -- Require the loaded partition and live gameplay state below.
    if ps:IsCompleteLoadInitWorldPartition() ~= true then
        return context, "IsCompleteLoadInitWorldPartition did not return true"
    end
    if ps:IsPlayerDead() ~= false or ps:IsPlayerDying() ~= false then return context, "player dead or dying" end
    local initializer = gameState.GameSystemInitManager
    if not valid(initializer) then return context, "GameSystemInitManager unavailable" end
    if initializer.bCanReferToWorldObject ~= true then return context, "bCanReferToWorldObject is not true" end
    local hud = pc:GetHUD()
    if not actorInWorld(hud, world) or not hud:IsA("/Script/Pal.PalHUDInGame") then return context, "in-game HUD unavailable" end
    if not valid(hud.HUDLayout) then return context, "HUDLayout unavailable" end
    if pc:IsSpectating() ~= false then return context, "player spectating" end
    if not valid(state.utility) then return context, "PalUtility unavailable" end
    local hudService = state.utility:GetHUDService(pc)
    if not valid(hudService) then return context, "PalHUDService unavailable" end
    if hudService:IsAnyFadeWidgetActive() ~= false then return context, "HUD fade active or unknown" end

    local pawn = pc.Pawn
    if not actorInWorld(pawn, world) or not pawn:IsA("/Script/Pal.PalCharacter") then return context, "possessed PalCharacter unavailable" end
    local human = pc:GetDefaultPlayerCharacter()
    if not actorInWorld(human, world) or not human:IsA(playerCharacterClass)
        or not valid(human.CharacterParameterComponent) or not valid(human.RootComponent) then
        return context, "default player character or character components unavailable"
    end
    local origin = pawn
    if pawn:IsA(playerCharacterClass) then
        if not same(pawn, human) then return context, "human pawn differs from default player character" end
        local riding = pc:IsRiding()
        if riding == true then
            local mount = pc:GetControlPalCharacter()
            if not actorInWorld(mount, world) or not mount:IsA("/Script/Pal.PalCharacter")
                or mount:IsA(playerCharacterClass) then return context, "controlled mount unavailable" end
            origin = mount
        elseif riding ~= false then
            return context, "mount state unknown"
        end
    end
    if not valid(origin.RootComponent) then return context, "position actor root unavailable" end

    local inventory = ps.InventoryData
    if not valid(inventory) then return context, "PlayerState.InventoryData unavailable" end
    if not valid(inventory.InventoryMultiHelper) then return context, "InventoryMultiHelper unavailable" end
    if guidKey(inventory.OwnerPlayerUId) ~= playerKey then return context, "inventory owner GUID does not match local player" end
    local info = inventory.MyInventoryInfo
    local common = info and info.CommonContainerId
    local commonKey = common and guidKey(common.ID)
    if not commonKey or commonKey == "" then return context, "Common inventory GUID unavailable" end

    local transmitter = pc.Transmitter
    if not actorInWorld(transmitter, world) then return context, "local controller's Transmitter unavailable" end
    local mapObjects, items = transmitter.MapObject, transmitter.Item
    if not valid(mapObjects) or not valid(items) or not same(mapObjects:GetOwner(), transmitter)
        or not same(items:GetOwner(), transmitter) then return context, "Transmitter.MapObject or Item component not ready" end

    context.human = human
    context.origin = origin
    context.inventory = inventory
    context.commonKey = commonKey
    context.mapObjects = mapObjects
    context.items = items
    if not valid(state.statics) or state.statics:IsGamePaused(pc) ~= false then
        context.suspended = "game paused or pause state unavailable"
    elseif hud:IsAnyOverlayUIActive() ~= false then
        context.suspended = "HUD overlay active or unknown"
    elseif pc:IsMoveInputIgnored() ~= false then
        context.suspended = "move input ignored or unknown"
    elseif pc.bShowMouseCursor ~= false then
        context.suspended = "UI mouse cursor shown or unknown"
    end
    context.identity = table.concat({
        worldKey, address(pc), address(ps), address(human), address(inventory), commonKey, playerKey,
    }, ":")
    return context
end

local function position(actor)
    if not liveActor(actor) or not valid(actor.RootComponent) then return nil end
    local point = actor:K2_GetActorLocation()
    if finite(point.X) and finite(point.Y) and finite(point.Z) then
        return { x = point.X, y = point.Y, z = point.Z }
    end
end

local function distanceSquared(a, b)
    return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2
end

local function currentEggActor(model, context)
    if not valid(model) or not model:IsA(eggModelClass) then return nil, nil, "invalid or non-egg model" end
    local actor = model:GetActor()
    if not actorInWorld(actor, context.world) then return nil, nil, "egg actor unavailable in this world" end
    if not actor:IsA(eggActorClass) then return nil, nil, "actor is not PalMapObjectPalEgg" end
    if actor.bHidden ~= false then return nil, nil, "egg actor hidden or visibility unknown" end
    local outerModel = actor:GetModel()
    if not valid(outerModel) or not same(outerModel.ConcreteModel, model) then
        return nil, nil, "actor's concrete model does not match"
    end
    return actor, outerModel
end

local function farmContainsEgg(farm, eggId)
    if not valid(farm) then return false end
    local spawned = farm.SpawnedEggInstanceIds
    if not spawned or #spawned < 1 or #spawned > 256 then return false end
    for index = 1, #spawned do
        if guidKey(spawned[index]) == eggId then return true end
    end
    return false
end

local function farmIsAccessible(context, ownerId, eggId)
    -- This lookup uses the existing world subsystem's GUID index. It does
    -- not enumerate farm actors, and the returned model never leaves this tick.
    local utility = state.utility
    if not valid(utility) or not actorInWorld(context.pc, context.world) then return false end
    if not context.mapObjectManager then
        context.mapObjectManager = utility:GetMapObjectManager(context.pc)
    end
    local manager = context.mapObjectManager
    if not valid(manager) or not manager:IsA("/Script/Pal.PalMapObjectManager") then return false end
    local parent = manager:FindModel(ownerId)
    if not valid(parent) or guidKey(parent.InstanceId) ~= guidKey(ownerId) then return false end
    local farm = parent.ConcreteModel
    if not valid(farm) or not farm:IsA(farmModelClass) then return false end
    local actor = farm:GetActor()
    if not actorInWorld(actor, context.world) or not actor:IsA(farmActorClass)
        or not same(actor:GetModel(), parent) or not farmContainsEgg(farm, eggId) then return false end

    local groupId = guidKey(parent.GroupIdBelongTo)
    if not groupId then return false end
    if groupId == "" then return guidKey(parent.BuildPlayerUId) == context.playerKey end
    -- If the farm has a guild, current membership is required even if this
    -- character originally built it.
    if context.guildKey == nil then
        if not valid(utility) or not valid(context.ps) or not actorInWorld(context.pc, context.world) then return false end
        local guild = utility:GetGuildByPlayerUId(context.pc, context.ps.PlayerUId)
        context.guildKey = valid(guild) and guild:IsA("/Script/Pal.PalGroupGuildBase")
            and guidKey(guild:GetId()) or false
    end
    return context.guildKey == groupId
end

local function eligibleSource(actor, outerModel, context, distance)
    if not liveActor(actor) or not valid(outerModel) then return nil end
    local owner = outerModel.OwnerInstanceId
    local ownerKey = guidKey(owner)
    if ownerKey == nil then return nil, "OwnerInstanceId unreadable" end
    if ownerKey ~= "" then
        if farmRadiusSquared == 0 then return nil, "parent-owned egg and farm mode disabled" end
        if distance > farmRadiusSquared then return nil, "outside farm egg radius" end
        local eggId = guidKey(outerModel.InstanceId)
        if eggId and eggId ~= "" and farmIsAccessible(context, owner, eggId) then
            return "farm"
        end
        return nil, "farm link or ownership not verified"
    end
    if wildRadiusSquared == 0 then return nil, "wild egg mode disabled" end
    if distance > wildRadiusSquared then return nil, "outside wild egg radius" end
    if actor.bLevelSpawnObject ~= true then return nil, "bLevelSpawnObject is not true" end
    -- Positive wild provenance keeps an unlinked or partially initialized
    -- breeding egg from being treated as wild.
    local spawner = guidKey(outerModel.OwnerSpawnerLevelObjectInstanceId)
    if not spawner or spawner == "" then return nil, "wild spawner GUID missing or zero" end
    if guidKey(outerModel.BaseCampIdBelongTo) ~= "" then return nil, "egg base camp GUID is set or unreadable" end
    if guidKey(outerModel.GroupIdBelongTo) ~= "" then return nil, "egg guild GUID is set or unreadable" end
    -- Builder metadata is used for ownership above, on an actual farm.
    -- A positively identified wild spawner does not require that field.
    return "wild"
end

local function eggRarity(itemId)
    if itemId == "PalEgg_MutationPal" then return 4 end
    local family, tier = itemId:match("^PalEgg_(%a+)_0([1-5])$")
    if eggFamily[family] then return tonumber(tier) - 1 end
end

local function slots(container)
    if not valid(container) then return nil end
    local count = container:Num()
    if inRange(count, 1, 2048) and count % 1 == 0 then return count end
end

local function readSource(model, context)
    if not valid(model) or model.bAutoPickedUp ~= false then return nil, "egg model unavailable or pickup flag set" end
    local reservedFor = guidKey(model.PickupablePlayerUid)
    if reservedFor ~= "" and reservedFor ~= context.playerKey then return nil, "egg pickup reservation unknown or assigned elsewhere" end
    local module = model:GetItemContainerModule()
    if not valid(module) then return nil, "egg item container module unavailable" end
    local container = module:GetContainer()
    local count = slots(container)
    if not count or count > 16 then return nil, "egg source container slot count unavailable or unexpected" end
    local itemId
    for index = 0, count - 1 do
        if not valid(container) then return nil, "egg source container no longer valid" end
        local slot = container:Get(index)
        if not valid(slot) then return nil, "egg source slot unavailable" end
        local empty = slot:IsEmpty()
        if empty == false then
            if itemId then return nil, "egg source contains more than one occupied slot" end
            if not valid(slot) or slot:GetStackCount() ~= 1 then return nil, "egg source stack count is not one" end
            local id = slot:GetItemId()
            local staticId = id and id.StaticId
            itemId = staticId and staticId:ToString()
            if type(itemId) ~= "string" then return nil, "egg source item ID unreadable" end
        elseif empty ~= true then
            return nil, "egg source slot occupancy unknown"
        end
    end
    if not itemId then return nil, "egg source is empty" end
    local rarity = eggRarity(itemId)
    if rarity == nil then return nil, "unrecognized source egg item ID " .. itemId end
    if config.FilterByRarity and config.AllowedRarities[rarity] ~= true then return nil, "egg rarity filtered" end
    return itemId
end

local function findCommonContainer(context)
    if not valid(context.inventory) then return nil, "inventory became unavailable" end
    local helper = context.inventory.InventoryMultiHelper
    if not valid(helper) then return nil, "InventoryMultiHelper became unavailable" end
    local containers = helper.Containers
    if not containers or not inRange(#containers, 1, 32) then return nil, "inventory container list unavailable" end
    local common
    for index = 1, #containers do
        local container = containers[index]
        if valid(container) and guidKey(container:GetId().ID) == context.commonKey then
            if common and not same(common, container) then return nil, "multiple containers have the Common GUID" end
            common = container
        end
    end
    if not common then return nil, "Common GUID not found in the player's inventory containers" end
    return common
end

local function verifyDestination(context, name, common)
    local output = {}
    if not valid(context.inventory) or not valid(common) then return nil, "inventory became unavailable" end
    local resolved = context.inventory:TryGetContainerFromStaticItemID(name, output)
    local destination = output.OutContainer
    -- Older UE4SS builds retain out tables in the registry. Do not leave a
    -- container wrapper in the table after consuming the result.
    output.OutContainer = nil
    if resolved ~= true then
        return nil, "TryGetContainerFromStaticItemID did not return true"
    end
    if not valid(destination) then return nil, "OutContainer missing or invalid" end
    if not same(destination, common) or guidKey(destination:GetId().ID) ~= context.commonKey then
        return nil, "native destination does not match the verified Common inventory"
    end
    return true
end

local function freeCommonSlots(container, needed)
    local count = slots(container)
    if not count then return nil end
    local free = 0
    for index = 0, count - 1 do
        if not valid(container) then return nil end
        local slot = container:Get(index)
        if not valid(slot) then return nil end
        local empty = slot:IsEmpty()
        if empty == true then
            free = free + 1
            if free == needed then break end
        elseif empty ~= false then
            return nil
        end
    end
    return free
end

local function commonItemCount(container, name)
    if not valid(container) then return nil end
    local quantity = container:GetItemStackCount(name)
    if not finite(quantity) or quantity < 0 or quantity % 1 ~= 0 then return nil end
    return quantity
end

local function eggBonusQuery()
    local fn = StaticFindObject("/Script/Pal.PalPassiveSkillComponent:HasSkill")
    if not valid(fn) or type(fn.ForEachProperty) ~= "function" or not PropertyTypes.EnumProperty then
        return nil, "HasSkill reflection unavailable"
    end

    local count, arguments, returnsBool = 0, {}, false
    local enum
    fn:ForEachProperty(function(property)
        count = count + 1
        local name = property:GetFName():ToString()
        if name == "ReturnValue" then
            returnsBool = property:IsA(PropertyTypes.BoolProperty)
        elseif property:IsA(PropertyTypes.EnumProperty) and type(property.GetEnum) == "function" then
            enum = property:GetEnum()
            arguments[#arguments + 1] = { kind = "enum", offset = property:GetOffset_Internal() }
        elseif property:IsA(PropertyTypes.BoolProperty) then
            arguments[#arguments + 1] = { kind = "boolean", offset = property:GetOffset_Internal() }
        end
        return false
    end)
    if count ~= 3 or #arguments ~= 2 or not returnsBool then return nil, "HasSkill signature differs" end
    table.sort(arguments, function(a, b) return a.offset < b.offset end)
    if arguments[1].kind ~= "enum" or arguments[2].kind ~= "boolean"
        or arguments[1].offset == arguments[2].offset then return nil, "HasSkill argument order differs" end
    if not valid(enum) or type(enum.ForEachName) ~= "function" then return nil, "HasSkill enum unavailable" end

    local effect
    enum:ForEachName(function(name, value)
        local key = name:ToString()
        if key == "EPalPassiveSkillEffectType::EggObtainExtraEgg" or key == "EggObtainExtraEgg" then
            effect = value
            return true
        end
    end)
    if not finite(effect) or effect < 0 or effect % 1 ~= 0 then return nil, "EggObtainExtraEgg enum entry unavailable" end
    return { effect = effect, address = fn:GetAddress() }
end

local function activeEggBonus(session, context)
    if not session.eggBonus and state.elapsed >= (session.nextEggBonusLookup or 0) then
        session.nextEggBonusLookup = state.elapsed + 5000
        local ok, query, reason = pcall(eggBonusQuery)
        session.eggBonus = ok and query or nil
        session.eggBonusLookupReason = ok and reason or "HasSkill reflection failed"
    end
    local query = session.eggBonus
    if not query then return nil, session.eggBonusLookupReason end
    if not actorInWorld(context.human, context.world) then return nil, "player unavailable for effect query" end
    local component = context.human.PassiveSkillComponent
    if not valid(component) or not component:IsA("/Script/Pal.PalPassiveSkillComponent")
        or not same(component:GetOwner(), context.human) then return nil, "player passive component unavailable" end
    local fn = component.HasSkill
    if not valid(fn) or fn:GetAddress() ~= query.address or not valid(component) then
        return nil, "bound HasSkill unavailable or differs"
    end
    local ok, active = pcall(function() return component:HasSkill(query.effect, true) end)
    if not ok or type(active) ~= "boolean" then return nil, "HasSkill did not return a Boolean" end
    return active
end

local function partyHasGrintale(context)
    if not actorInWorld(context.pc, context.world) then return nil end
    local holder = context.pc.BP_OtomoPalHolderComponent
    if not valid(holder) or not holder:IsA("/Script/Pal.PalOtomoHolderComponentBase")
        or not same(holder:GetOwner(), context.pc)
        or holder:IsCreatedOtomoContainer() ~= true then return nil end
    local container = holder.CharacterContainer
    if not valid(container) or not container:IsA("/Script/Pal.PalIndividualCharacterContainer") then return nil end
    local count = slots(container)
    if not count or count > 16 then return nil end
    for index = 0, count - 1 do
        if not valid(container) then return nil end
        local slot = container:Get(index)
        if not valid(slot) or not slot:IsA("/Script/Pal.PalIndividualCharacterSlot") then return nil end
        local empty = slot:IsEmpty()
        if empty == false then
            local handle = slot:GetHandle()
            if not valid(handle) or not handle:IsA("/Script/Pal.PalIndividualCharacterHandle") then return nil end
            local parameter = handle:TryGetIndividualParameter()
            if not valid(parameter) or not parameter:IsA("/Script/Pal.PalIndividualCharacterParameter") then return nil end
            local name = parameter:GetCharacterID()
            local id = name and name:ToString()
            if type(id) ~= "string" or id == "" or id == "None" then return nil end
            if id == "NaughtyCat" or id == "BOSS_NaughtyCat" then return true end
        elseif empty ~= true then
            return nil
        end
    end
    return false
end

local function requiredCommonSlots(session, context)
    if modifiedExtra == false then return nil, "modified pickup maximum unknown" end
    if modifiedExtra then return 1 + modifiedExtra, "configured modified pickup maximum" end

    local active, reason = activeEggBonus(session, context)
    if active == true then return 2, "active extra-egg effect" end
    -- Check the live party, including while a newly added Pal's effect may be
    -- initializing. If HasSkill is unavailable, only a fully read stock party
    -- can establish that its sole extra-egg partner skill is absent.
    local ok, hasGrintale = pcall(partyHasGrintale, context)
    local effectStatus = reason and "; " .. reason or ""
    if ok and hasGrintale == true then return 2, "Grintale in live party" .. effectStatus end
    if ok and hasGrintale == false then return 1, "no Grintale in verified live party" .. effectStatus end
    return 2, "party unreadable; stock maximum" .. effectStatus
end

local function discovery(session, context)
    local now = state.elapsed
    if not session.scan and (now >= session.nextScan
        or (state.eggEvent ~= session.eggEvent and now >= session.eventScanAfter)) then
        session.eggEvent = state.eggEvent
        session.eventScanAfter = now + 5000
        session.nextScan = now + 30000
        session.scan = { entries = FindAllOf("PalMapObjectPalEggModel") or {}, index = 1, found = {}, rejected = {} }
    end
    local scan = session.scan
    if not scan then return true end
    local stop = math.min(#scan.entries, scan.index + 47)
    for index = scan.index, stop do
        local model = scan.entries[index]
        local actor, _, reason = currentEggActor(model, context)
        if actor then
            local key = guidKey(model.ModelInstanceId)
            local point = position(actor)
            if key and key ~= "" and point then
                scan.found[key] = { model = model, position = point }
            else
                reason = "egg model GUID or position unavailable"
            end
        end
        if config.DebugLogging and reason then
            scan.rejected[reason] = (scan.rejected[reason] or 0) + 1
        end
    end
    scan.index = stop + 1
    if scan.index <= #scan.entries then return false end
    session.eggs = scan.found
    session.scan = nil
    if config.DebugLogging then
        local cached = 0
        for _ in pairs(scan.found) do cached = cached + 1 end
        local summary = ("%d egg model(s) found; %d current-world egg(s) cached"):format(#scan.entries, cached)
        local rejected = {}
        for reason, count in pairs(scan.rejected) do rejected[#rejected + 1] = reason .. ": " .. count end
        table.sort(rejected)
        if #rejected > 0 then summary = summary .. "; rejected [" .. table.concat(rejected, ", ") .. "]" end
        if session.lastDiscoverySummary ~= summary then
            session.lastDiscoverySummary = summary
            log("Discovery: " .. summary)
        end
    end
    return true
end

local function pickupSignature()
    local fn = StaticFindObject("/Script/Pal.PalMapObjectPickableItemModelBase:RequestPickup")
    if not valid(fn) then return nil, "RequestPickup UFunction unavailable" end
    if type(fn.ForEachProperty) ~= "function" then return nil, "RequestPickup property reflection unavailable" end
    local properties = {}
    fn:ForEachProperty(function(property)
        local name = property:GetFName():ToString()
        properties[#properties + 1] = (property:IsA(PropertyTypes.BoolProperty) and "BoolProperty " or "non-Boolean ") .. name
        return false
    end)
    local description = #properties > 0 and table.concat(properties, ", ") or "no reflected properties"
    if #properties == 1 and properties[1] == "BoolProperty bByAutoPickup" then
        return fn:GetAddress(), description
    end
    return nil, description
end

local function confirm(session, context)
    local request = session.pending
    if not request or state.elapsed < request.nextCheck then return end
    request.nextCheck = state.elapsed + (request.timedOut and 2000 or 500)

    local name = FName(request.itemId)
    local container
    if context.commonKey == request.commonKey then
        container = findCommonContainer(context)
    end
    local quantity = commonItemCount(container, name)
    local entry = session.eggs[request.id]
    local targetGone = not entry
    if entry then
        local model = entry.model
        targetGone = not currentEggActor(model, context)
            or guidKey(model.ModelInstanceId) ~= request.id
        if not targetGone and valid(model) then
            local module = model:GetItemContainerModule()
            if valid(module) then
                local source = module:GetContainer()
                targetGone = valid(source) and source:IsEmpty() == true
            end
        end
    end
    if quantity ~= nil and quantity > request.before and targetGone then
        session.pending = nil
        session.eggs[request.id] = nil
        if config.DebugLogging then
            log(("Pickup observed for %s (inventory +%d)."):format(request.itemId, quantity - request.before))
        end
    elseif not request.timedOut and state.elapsed >= request.deadline then
        request.timedOut = true
        log(("Pickup for %s unconfirmed (source gone or empty: %s, Common inventory change: %s). Paused until confirmation or map reload."):format(
            request.itemId, tostring(targetGone), quantity and tostring(quantity - request.before) or "unknown"))
    end
end

local function nearest(session, context)
    local origin = position(context.origin)
    if not origin then return nil, "player or mount position unavailable" end
    local closest, closestDistance = nil, maxRadiusSquared
    local rejectedDistance, rejectedReason = math.huge, "no cached egg within either active radius"
    for key, entry in pairs(session.eggs) do
        if not session.attempted[key] and distanceSquared(origin, entry.position) <= maxRadiusSquared then
            local model = entry.model
            local actor, outerModel, actorReason = currentEggActor(model, context)
            if not actor or guidKey(model.ModelInstanceId) ~= key then
                session.eggs[key] = nil
                local distance = distanceSquared(origin, entry.position)
                if distance < rejectedDistance then
                    rejectedDistance, rejectedReason = distance, actorReason or "cached egg model GUID changed"
                end
            else
                local point = position(actor)
                if point then
                    entry.position = point
                    local distance = distanceSquared(origin, point)
                    if distance <= closestDistance
                        and (closest == nil or distance < closestDistance or key < closest.id) then
                        local source, reason = eligibleSource(actor, outerModel, context, distance)
                        if source then
                            local itemId, itemReason = readSource(model, context)
                            if itemId then
                                closest = { id = key, model = model, actor = actor, itemId = itemId, source = source }
                                closestDistance = distance
                            else
                                reason = itemReason
                            end
                        end
                        if reason and distance < rejectedDistance then
                            rejectedDistance, rejectedReason = distance, reason
                        end
                    end
                end
            end
        end
    end
    return closest, rejectedReason
end

local function step()
    if state.loading then
        debugStatus("Readiness: waiting for the LoadMap post-hook.")
        return 1000
    end
    local context, waiting = playerContext()
    local session = state.session
    if context and session and (session.worldKey ~= context.worldKey or session.playerKey ~= context.playerKey) then
        resetSession()
        session = nil
    end
    if not context or not context.identity then
        if session then
            -- Drop UObject caches as soon as readiness lapses. An unresolved
            -- request keeps only primitive values and still blocks new requests.
            session.eggs, session.scan, session.readyAt = {}, nil, nil
            session.nextScan = 0
        end
        debugStatus("Readiness: " .. waiting .. ".")
        return 1000
    end
    if context.suspended then
        debugStatus("Readiness: " .. context.suspended .. ".")
        return 1000
    end
    if not session or session.identity ~= context.identity then
        local previous = session
        resetSession()
        session = {
            identity = context.identity, worldKey = context.worldKey, playerKey = context.playerKey,
            nextScan = 0, eventScanAfter = 0, eggs = {},
            pending = previous and previous.pending,
            nextPickupAt = previous and previous.nextPickupAt or 0,
            attempted = previous and previous.attempted or {},
        }
        state.session = session
    end
    if not session.readyAt then
        session.readyAt = state.elapsed + warmupMs
        if config.DebugLogging then log(("Player and world ready. Warmup: %gs."):format(warmupMs / 1000)) end
        session.warmupReported = false
    end
    if state.elapsed < session.readyAt then return 1000 end
    if not session.warmupReported then
        if config.DebugLogging then log("Warmup complete.") end
        session.warmupReported = true
    end

    if not session.requestFunction then
        local signature, description = pickupSignature()
        session.requestFunction = signature
        if not session.requestFunction then
            log("Collection disabled: expected RequestPickup(BoolProperty bByAutoPickup), found " .. description .. ".")
            return nil
        end
        if config.DebugLogging then log("Reflection: RequestPickup(" .. description .. ").") end
    end

    local complete = discovery(session, context)
    if session.pending then
        if complete then confirm(session, context) end
        return session.pending and session.pending.timedOut and 2000 or math.min(intervalMs, 500)
    end
    if not complete then return math.min(intervalMs, 500) end
    if state.elapsed < session.nextPickupAt then return intervalMs end
    local candidate, exclusion = nearest(session, context)
    if not candidate then
        debugStatus("Egg selection: " .. exclusion .. ".")
        return intervalMs
    end
    local generation = state.generation

    -- Resolve the live objects again, then inspect the destination immediately
    -- before dispatch. No timer or asynchronous work separates these checks.
    local fresh, freshWait = playerContext()
    if not fresh or fresh.suspended or fresh.identity ~= session.identity
        or generation ~= state.generation then
        debugStatus("Before pickup: " .. (freshWait or (fresh and fresh.suspended) or "player context changed") .. ".")
        return intervalMs
    end
    local model = candidate.model
    local actor, outerModel = currentEggActor(model, fresh)
    if not same(actor, candidate.actor)
        or guidKey(model.ModelInstanceId) ~= candidate.id then return intervalMs end
    local itemId, sourceReason = readSource(model, fresh)
    if itemId ~= candidate.itemId then
        debugStatus("Before pickup: " .. (sourceReason or "source item changed") .. ".")
        return intervalMs
    end
    -- Avoid returning an FName wrapper that refers into a temporary slot struct.
    local name = FName(itemId)
    if not name or name:ToString() ~= itemId then
        debugStatus("Before pickup: could not resolve the source item's FName.")
        return intervalMs
    end
    local origin, target = position(fresh.origin), position(candidate.actor)
    if not origin or not target then
        debugStatus("Before pickup: player or target position became unavailable.")
        return intervalMs
    end
    local distance = distanceSquared(origin, target)
    local source, eligibilityReason = eligibleSource(actor, outerModel, fresh, distance)
    if source ~= candidate.source then
        debugStatus("Before pickup: " .. (eligibilityReason or "egg provenance changed") .. ".")
        return intervalMs
    end
    local container, inventoryReason = findCommonContainer(fresh)
    if not container then
        debugStatus("Capacity for " .. itemId .. ": " .. inventoryReason .. ".")
        return intervalMs
    end
    local needed, bonusReason = requiredCommonSlots(session, fresh)
    if not needed then
        debugStatus("Capacity for " .. itemId .. ": " .. bonusReason .. ".")
        return intervalMs
    end
    local free = freeCommonSlots(container, needed)
    if free == nil then
        debugStatus("Capacity for " .. itemId .. ": Common slot count or occupancy could not be verified.")
        return intervalMs
    elseif free < needed then
        debugStatus(("Capacity for %s: %d of %d required free Common slots verified (%s)."):format(
            itemId, free, needed, bonusReason))
        return intervalMs
    end
    local before = commonItemCount(container, name)
    if before == nil then
        debugStatus("Capacity for " .. itemId .. ": Common item count could not be verified.")
        return intervalMs
    end
    local destinationOK, destinationReason = verifyDestination(fresh, name, container)
    if not destinationOK then
        debugStatus("Capacity for " .. itemId .. ": " .. destinationReason .. ".")
        session.nextPickupAt = state.elapsed + 5000
        return intervalMs
    end
    if state.loading or generation ~= state.generation or not valid(model)
        or not valid(container) or not valid(fresh.inventory) or not valid(fresh.mapObjects)
        or not valid(fresh.items) or not liveActor(candidate.actor) then return intervalMs end

    local requestFunction = model.RequestPickup
    if not valid(requestFunction) or requestFunction:GetAddress() ~= session.requestFunction then
        log("Collection disabled: the bound pickup function differs from its verified signature.")
        return nil
    end
    session.pending = {
        id = candidate.id, itemId = itemId, commonKey = fresh.commonKey, before = before,
        nextCheck = state.elapsed + 500, deadline = state.elapsed + 8000,
    }
    session.attempted[candidate.id] = true
    session.nextPickupAt = state.elapsed + intervalMs
    if config.DebugLogging then
        log(("Dispatch: RequestPickup(false) for %s (%s), %.2fm away, %d required free Common slots verified (%s)."):format(
            itemId, candidate.source, math.sqrt(distance) / 100, needed, bonusReason))
    end
    model:RequestPickup(false)
    if config.DebugLogging then log("RequestPickup returned for " .. itemId .. "; awaiting receipt.") end
    return math.min(intervalMs, 500)
end

if type(LoopInGameThreadWithDelay) ~= "function" or type(CancelDelayedAction) ~= "function"
    or type(RegisterLoadMapPreHook) ~= "function"
    or type(RegisterLoadMapPostHook) ~= "function" or type(PropertyTypes) ~= "table" then
    log("Collection disabled: required UE4SS game-thread or reflection APIs are missing.")
    return
end

-- Keep callbacks reachable for this mod's lifetime. A single UE4SS
-- repeating action avoids registering a fresh closure after every check.
local callbacks = {}
_G.WildEggGrabberCallbacks = callbacks
callbacks.beforeMap = function()
    state.loading = true
    state.controller = nil
    state.nextControllerLookup = 0
    resetSession()
    if config.DebugLogging then log("Lifecycle: LoadMap started.") end
end
callbacks.afterMap = function()
    state.loading = false
    state.controller = nil
    state.nextControllerLookup = 0
    resetSession()
    if config.DebugLogging then log("Lifecycle: LoadMap finished. Waiting for the local player.") end
end
local hooksReady, hookError = pcall(function()
    RegisterLoadMapPreHook(callbacks.beforeMap)
    RegisterLoadMapPostHook(callbacks.afterMap)
end)
if not hooksReady then
    log("Collection disabled: map lifecycle hooks could not be installed. " .. tostring(hookError))
    return
end

state.eggEvent = 0
callbacks.eggCreated = function()
    -- Construction is too early to read the object or keep it for later.
    state.eggEvent = state.eggEvent + 1
end
local hasEvents = pcall(NotifyOnNewObject, eggModelClass, callbacks.eggCreated)
if not hasEvents then log("Egg creation notifications unavailable. Using periodic discovery.") end

local heartbeatMs = 250
local nextStepAt = 1000
callbacks.tick = function()
    if state.stopped then return end
    state.elapsed = state.elapsed + heartbeatMs
    if state.elapsed < nextStepAt then return end
    -- Lua error handling leaves an in-flight request blocked. It does not
    -- catch native faults. All gameplay work stays on the game thread.
    local ok, delay = pcall(function()
        if not valid(state.statics) then
            state.statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
        end
        if not valid(state.utility) then
            state.utility = StaticFindObject("/Script/Pal.Default__PalUtility")
        end
        return step()
    end)
    if not ok then
        if state.lastLuaError ~= delay then
            state.lastLuaError = delay
            log("Lua check failed; this cycle was skipped. " .. tostring(delay))
        end
        nextStepAt = state.elapsed + 2000
    elseif delay then
        nextStepAt = state.elapsed + delay
    else
        state.stopped = true
        resetSession()
        state.controller = nil
        CancelDelayedAction(state.timerHandle)
    end
end

local timerReady, handle = pcall(LoopInGameThreadWithDelay, heartbeatMs, callbacks.tick)
if not timerReady or type(handle) ~= "number" then
    state.stopped = true
    log("Collection disabled: could not start the repeating game-thread timer. " .. tostring(handle))
    return
end
state.timerHandle = handle
log(("v1.0.0 loaded. Wild=%s (%gm), farm=%s (%gm), warmup=%gs, debug=%s."):format(
    tostring(config.CollectWildEggs), config.WildEggRadius, tostring(config.CollectBreedingFarmEggs),
    config.BreedingFarmEggRadius, warmupMs / 1000, tostring(config.DebugLogging)))
