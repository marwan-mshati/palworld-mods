local serial, now = 0, 0
local function no() return false end
local function yes() return true end
local function guid(id) return { A = id, B = 0, C = 0, D = 0 } end
local function object(class, properties)
    local obj = properties or {}
    serial = serial + 1
    local id = serial
    obj.IsValid = yes
    obj.GetAddress = function() return id end
    obj.IsActorBeingDestroyed = no
    obj.IsA = function(_, other)
        return class == other
            or (class == "/Script/Pal.PalPlayerCharacter" and other == "/Script/Pal.PalCharacter")
    end
    return obj
end
local function actor(class, world, x, z)
    return object(class, {
        GetWorld = function() return world end,
        RootComponent = object(),
        K2_GetActorLocation = function() return { X = x or 0, Y = 0, Z = z or 0 } end,
    })
end
function FName(item) return { ToString = function() return item end } end
local function slot(item)
    return object(nil, {
        IsEmpty = item and no or yes,
        GetItemId = function() return { StaticId = FName(item) } end,
        GetStackCount = function() return 1 end,
    })
end
local function container(content, id)
    return object(nil, {
        Num = function() return #content end,
        Get = function(_, index) return content[index + 1] end,
        IsEmpty = function() return content[1]:IsEmpty() end,
        GetId = function() return { ID = guid(id or 501) } end,
        GetItemStackCount = function(_, name)
            local n = 0
            for _, item in ipairs(content) do
                if not item:IsEmpty() and item:GetItemId().StaticId:ToString() == name:ToString() then n = n + 1 end
            end
            return n
        end,
    })
end

local current, timer, pre, post, notify, requests, signature, scans, reply
PropertyTypes = { BoolProperty = 1, EnumProperty = 2 }
local bonusFn = object(nil, { ForEachProperty = function(_, callback)
    local enum = object(nil, { ForEachName = function(_, visit)
        current.enumLookups = current.enumLookups + 1
        assert(not visit(FName("EPalPassiveSkillEffectType::No"), 0))
        assert(visit(FName("EPalPassiveSkillEffectType::EggObtainExtraEgg"), 73))
    end })
    local function property(name, kind, offset)
        callback({ GetFName = function() return FName(name) end, IsA = function(_, expected)
            return kind == expected
        end, GetOffset_Internal = function() return offset end, GetEnum = function() return enum end })
    end
    property("ReturnValue", PropertyTypes.BoolProperty, 2)
    property("bIncludeEquipment", PropertyTypes.BoolProperty, 1)
    property("EffectType", current.badBonusSignature and PropertyTypes.BoolProperty or PropertyTypes.EnumProperty, 0)
end })
setmetatable(bonusFn, { __call = function(_, _, effect, containEquip)
    assert(effect == 73 and containEquip == true, "resolve the effect from reflection and include equipment")
    current.bonusCalls = current.bonusCalls + 1
    if current.bonusUnreadable then return nil end
    return current.bonusActive == true
end })

local function partySlot(id)
    local parameter = object("/Script/Pal.PalIndividualCharacterParameter", { GetCharacterID = function() return FName(id) end })
    local handle = object("/Script/Pal.PalIndividualCharacterHandle", { TryGetIndividualParameter = function() return parameter end })
    return object("/Script/Pal.PalIndividualCharacterSlot", {
        IsEmpty = id and no or yes,
        GetHandle = function() return handle end,
    })
end

local function initialize()
    local w = object()
    current = { world = w, loaded = false, menu = false, mapped = true, models = {}, parents = {},
        guildId = 401, spaces = { slot("Wood"), slot("Stone") } }
    local c = current
    w.AuthorityGameMode = actor(nil, w)
    w.GameState = actor("/Script/Pal.PalGameStateInGame", w)
    w.GameState.GameSystemInitManager = object(nil, { bCanReferToWorldObject = true })
    local hud = actor("/Script/Pal.PalHUDInGame", w)
    hud.HUDLayout = object()
    hud.IsAnyOverlayUIActive = function() return c.menu end
    local pc = actor("/Script/Pal.PalPlayerController", w)
    c.pc = pc
    pc.bShowMouseCursor = false
    pc.GetHUD = function() return hud end
    pc.IsMoveInputIgnored, pc.IsSpectating, pc.IsLocalPlayerController = no, no, yes
    pc.PlayerState = actor("/Script/Pal.PalPlayerState", w)
    pc.PlayerState.PlayerUId = guid(22)
    pc.PlayerState.IsSelectedInitMapPoint = yes
    pc.PlayerState.IsCompleteLoadInitWorldPartition = function() return c.loaded end
    pc.PlayerState.IsPlayerDead, pc.PlayerState.IsPlayerDying = no, no
    c.bag = container(c.spaces)
    c.otherBag = container({ slot(), slot(), slot() }, 502)
    c.destinationCalls = 0
    c.bonusCalls, c.enumLookups = 0, 0
    c.party = { partySlot("SheepBall"), partySlot(), partySlot(), partySlot(), partySlot() }
    pc.BP_OtomoPalHolderComponent = object("/Script/Pal.PalOtomoHolderComponentBase", {
        GetOwner = function() return pc end,
        IsCreatedOtomoContainer = function() return not c.partyUnavailable end,
        CharacterContainer = object("/Script/Pal.PalIndividualCharacterContainer", {
            Num = function() return #c.party end,
            Get = function(_, index) return c.party[index + 1] end,
        }),
    })
    pc.PlayerState.InventoryData = object(nil, {
        InventoryMultiHelper = object(nil, { Containers = { c.otherBag, c.bag } }),
        OwnerPlayerUId = guid(22),
        MyInventoryInfo = { CommonContainerId = { ID = guid(501) } },
        TryGetContainerFromStaticItemID = function(_, name, output)
            c.destinationCalls = c.destinationCalls + 1
            c.lastDestinationItem = name:ToString()
            if not c.mapped then return false end
            output.OutContainer = c.redirectDestination and c.otherBag or c.bag
            return true
        end,
    })
    local human = actor("/Script/Pal.PalPlayerCharacter", w)
    human.CharacterParameterComponent = object()
    human.PassiveSkillComponent = object("/Script/Pal.PalPassiveSkillComponent", {
        GetOwner = function() return human end,
        HasSkill = bonusFn,
    })
    pc.Pawn = human
    pc.GetDefaultPlayerCharacter = function() return human end
    pc.IsRiding = function() return c.mount ~= nil end
    pc.GetControlPalCharacter = function() return c.mount end
    pc.Transmitter = actor(nil, w)
    local function component() return object(nil, { GetOwner = function() return pc.Transmitter end }) end
    pc.Transmitter.MapObject, pc.Transmitter.Item = component(), component()
end

local fn = object(nil, { ForEachProperty = function(_, callback)
    callback({ GetFName = function() return FName("bByAutoPickup") end, IsA = function() return signature end })
end })
setmetatable(fn, { __call = function(_, model, auto)
    assert(auto == false)
    requests[#requests + 1] = model.id
    if not reply then return end
    for i, item in ipairs(current.spaces) do
        if item:IsEmpty() then
            current.spaces[i] = slot(model.item)
            if reply == 1 then break end
            reply = reply - 1
        end
    end
    model.actor.bHidden = true
end })

local function egg(id, class, x, z, item)
    local a = actor(class, current.world, x, z)
    a.bLevelSpawnObject, a.bHidden = true, false
    local contentSlots = { slot(item) }
    local content = container(contentSlots)
    local m = object("/Script/Pal.PalMapObjectPalEggModel", {
        id = id, actor = a, item = item, sourceSlots = contentSlots, ModelInstanceId = guid(id), bAutoPickedUp = false,
        PickupablePlayerUid = guid(0), RequestPickup = fn,
        GetActor = function() return a end,
        GetVisualStaticItemId = function(self) return FName(self.visual or item) end,
        GetItemContainerModule = function() return object(nil, { GetContainer = function() return content end }) end,
    })
    local outer = object(nil, {
        ConcreteModel = m, InstanceId = guid(1000 + id),
        OwnerInstanceId = guid(0), OwnerSpawnerLevelObjectInstanceId = guid(100),
        BaseCampIdBelongTo = guid(0), GroupIdBelongTo = guid(0), BuildPlayerUId = guid(0),
    })
    m.outer = outer
    a.GetModel = function() return outer end
    table.insert(current.models, m)
    return m
end
local wild = "/Script/Pal.PalMapObjectPalEgg"
local farmClass = "/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_BreedFarm.BP_BuildObject_BreedFarm_C"
local function linkFarm(eggModel, id, group, builder, isLinked, class)
    local actor = actor(class or farmClass, current.world)
    local farm = object("/Script/Pal.PalMapObjectBreedFarmModel", {
        SpawnedEggInstanceIds = { isLinked and eggModel.outer.InstanceId or guid(9999) },
        GetActor = function() return actor end,
    })
    local model = object(nil, {
        InstanceId = guid(id), ConcreteModel = farm, GroupIdBelongTo = guid(group),
        BuildPlayerUId = guid(builder),
    })
    current.parents[id] = model
    actor.GetModel = function() return model end
    eggModel.outer.OwnerInstanceId = guid(id)
    eggModel.outer.OwnerSpawnerLevelObjectInstanceId = guid(0)
    eggModel.actor.bLevelSpawnObject = false
end
function FindAllOf(class)
    if class == "PalPlayerController" then return { current.pc } end
    assert(class == "PalMapObjectPalEggModel")
    scans = scans + 1
    return current.models
end
function StaticFindObject(path)
    if path == "/Script/Pal.PalPassiveSkillComponent:HasSkill" then return bonusFn end
    if path == "/Script/Engine.Default__GameplayStatics" then return object(nil, { IsGamePaused = no }) end
    if path == "/Script/Pal.Default__PalUtility" then
        return object(nil, {
            GetHUDService = function() return object(nil, {
                IsAnyFadeWidgetActive = function() return current.fade == true end,
            }) end,
            GetMapObjectManager = function()
                return object("/Script/Pal.PalMapObjectManager", {
                    FindModel = function(_, id) return current.parents[id.A] end,
                })
            end,
            GetGuildByPlayerUId = function()
                return object("/Script/Pal.PalGroupGuildBase", { GetId = function() return guid(current.guildId) end })
            end,
        })
    end
    assert(path:match(":RequestPickup$"))
    return fn
end
function RegisterLoadMapPreHook(cb) pre = cb end
function RegisterLoadMapPostHook(cb) post = cb end
function NotifyOnNewObject(_, cb) notify = cb end
function LoopInGameThreadWithDelay(delay, cb)
    assert(not timer, "multiple outstanding callbacks")
    timer = { at = now + delay, cb = cb, delay = delay }
    return 1
end
function CancelDelayedAction(handle)
    assert(handle == 1, "unexpected callback handle")
    timer = nil
    return true
end
local function advance(ms)
    local stop = now + ms
    while timer and timer.at <= stop do
        local pending = timer
        now = pending.at
        timer.at = now + timer.delay
        pending.cb()
    end
    now = stop
end
local function start(settings)
    timer, requests, scans, reply, signature = nil, {}, 0, nil, true
    initialize()
    package.loaded.config = settings or assert(load(CONFIG))()
    assert(load(MAIN))()
end

start()
current.bonusActive = true
egg(2, wild, 2000, 0, "PalEgg_WorldTree_05")
egg(1, wild, 1000, 0, "PalEgg_MutationPal_01")
egg(3, "/Script/Pal.PalBuildObjectBreedFarm", 500, 0, "PalEgg_Normal_01")
egg(4, "/Script/Pal.PalBuildObjectHatchingEgg", 100, 0, "PalEgg_Normal_01")
linkFarm(egg(5, wild, 50, 0, "PalEgg_Normal_01"), 701, 0, 22, true)
advance(20000)
assert(#requests == 0 and scans == 0, "loaded world required")
current.loaded = true
current.fade = true
advance(20000)
assert(#requests == 0 and scans == 0, "fade blocks discovery and resets readiness")
current.fade = false
advance(12000)
assert(#requests == 0 and scans == 0, "a 12-second gameplay capture cannot finish the 15-second warmup")
advance(2000)
assert(#requests == 0 and scans == 0, "warmup required")
advance(4000)
assert(scans == 1 and #requests == 0, "full inventory stops pickup")
assert(current.destinationCalls == 0, "full Common inventory avoids native out-param lookup despite free slots in another bag")
current.spaces[1] = slot()
advance(3000)
assert(#requests == 0 and scans == 1, "one slot stops pickup when the bonus is active")
current.spaces[2] = slot()
current.mapped = false
advance(2000)
assert(#requests == 0, "unknown inventory stops pickup")
assert(current.destinationCalls == 1, "failed native destination resolution is backed off")
current.mapped = true
current.menu = true
advance(2000)
assert(#requests == 0, "overlay stops pickup")
current.menu = false
reply = 2
advance(4000)
assert(#requests == 1 and requests[1] == 1, "nearest eligible egg first and capacity rechecked")
assert(current.bag:GetItemStackCount(FName("PalEgg_MutationPal_01")) == 2, "bonus receipt")
current.spaces[1], current.spaces[2] = slot(), slot()
reply = 1
advance(2000)
assert(#requests == 2 and requests[2] == 2, "resume on freeing space")

local cfg = assert(load(CONFIG))()
cfg.StartupWarmupSeconds = 0
cfg.DebugLogging = true
start(cfg)
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
current.mount = actor("/Script/Pal.PalCharacter", current.world, 4000, 3000)
egg(8, wild, 4000, 3000, "PalEgg_Fire_04")
advance(1000)
assert(#requests == 1 and requests[1] == 8, "mount position")
egg(9, wild, 4000, 3000, "PalEgg_Ice_02")
notify()
advance(14000)
assert(#requests == 1 and scans <= 3, "pending timeout blocks duplicate and later requests")
pre()
advance(4500)
assert(#requests == 1, "map loading blocks collection")
initialize()
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
egg(10, wild, 100, 0, "PalEgg_Leaf_03")
post()
reply = 1
advance(3200)
assert(#requests == 2 and requests[2] == 10, "new map uses new state")

cfg.FilterByRarity = true
cfg.AllowedRarities[0] = false
start(cfg)
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
egg(12, wild, 100, 0, "PalEgg_Normal_01")
egg(13, wild, 200, 0, "PalEgg_MutationPal")
advance(1000)
assert(#requests == 1 and requests[1] == 13, "rarity filter and legacy mutation")

start(cfg)
signature = false
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
egg(14, wild, 100, 0, "PalEgg_Normal_05")
advance(2000)
assert(#requests == 0 and not timer and scans == 0, "signature mismatch stops discovery and pickup")

local function farmScenario(wildEnabled, farmEnabled)
    cfg.CollectWildEggs, cfg.CollectBreedingFarmEggs = wildEnabled, farmEnabled
    cfg.FilterByRarity = false
    cfg.WildEggRadius, cfg.BreedingFarmEggRadius = 15, 5
    start(cfg)
    current.loaded = true
    current.spaces[1], current.spaces[2] = slot(), slot()
    linkFarm(egg(21, wild, 100, 0, "PalEgg_Dark_01"), 701, 402, 22, true)
    linkFarm(egg(22, wild, 200, 0, "PalEgg_Fire_01"), 702, 401, 90, false)
    linkFarm(egg(23, wild, 300, 0, "PalEgg_Leaf_01"), 703, 401, 90, true)
    linkFarm(egg(24, wild, 600, 0, "PalEgg_Ice_01"), 704, 0, 22, true)
    linkFarm(egg(25, wild, 50, 0, "PalEgg_Earth_01"), 705, 0, 22, true, "/Script/Pal.PalBuildObjectHatchingEgg")
    local unlinked = egg(26, wild, 1, 0, "PalEgg_Fire_01")
    unlinked.outer.OwnerSpawnerLevelObjectInstanceId = guid(0)
    egg(27, wild, 1200, 0, "PalEgg_WorldTree_01")
    reply = 1
end
farmScenario(true, true)
current.bonusActive = true
advance(1000)
assert(#requests == 1 and requests[1] == 23 and scans == 1, "combined mode uses one discovery pass")
advance(2000)
assert(#requests == 1, "farm pickup shares the capacity gate with wild eggs")
current.spaces[1], current.spaces[2] = slot(), slot()
advance(1800)
assert(#requests == 2 and requests[2] == 27, "wild pickup resumes independently")

farmScenario(false, true)
current.guildId = 403
advance(3000)
assert(#requests == 0, "farm-only excludes wild, foreign farms, incubators, and out-of-radius farms")
linkFarm(egg(28, wild, 450, 0, "PalEgg_Dragon_01"), 707, 0, 22, true)
notify()
advance(6000)
assert(#requests == 1 and requests[1] == 28 and scans == 2, "farm-only collects player-owned farm egg")

farmScenario(false, false)
advance(3000)
assert(#requests == 0 and scans == 0 and not timer, "both modes off creates no loop")

-- Reproduce the v0.1.1 log: an established, playable world can keep the
-- initial spawn selection flag false. Loading and the warmup still matter.
cfg = assert(load(CONFIG))()
cfg.WildEggRadius = 25
start(cfg)
current.pc.PlayerState.IsSelectedInitMapPoint = no
current.spaces[1], current.spaces[2] = slot(), slot()
egg(31, wild, 2501, 0, "PalEgg_Water_01")
advance(20000)
assert(#requests == 0 and scans == 0, "world partition must finish before discovery")
current.loaded = true
advance(14000)
assert(#requests == 0 and scans == 0, "established world still requires warmup")
advance(2000)
assert(#requests == 0 and scans == 1, "discovery must start even when the initial spawn flag is false; 25.01m stays out of range")
egg(32, wild, 2500, 0, "PalEgg_Water_02")
notify()
current.spaces[2] = slot("Stone")
reply = 1
advance(6500)
assert(#requests == 1 and requests[1] == 32, "Damp Egg at 25m proceeds with one free Common slot and spawn selection flag false")
assert(current.bag:GetItemStackCount(FName("PalEgg_Water_02")) == 1, "Damp Egg arrives in the Common inventory")

cfg = assert(load(CONFIG))()
cfg.StartupWarmupSeconds = 0
start(cfg)
current.loaded = true
current.bonusActive = true
current.spaces[1], current.spaces[2] = slot(), slot()
local first = egg(41, wild, 110, 0, "PalEgg_Water_02")
first.outer.BuildPlayerUId = guid(999)
first.visual = "PalEgg_Water_01"
local second = egg(42, wild, 210, 0, "PalEgg_Normal_01")
second.outer.BuildPlayerUId = nil
local noSpawner = egg(43, wild, 30, 0, "PalEgg_Leaf_01")
noSpawner.outer.OwnerSpawnerLevelObjectInstanceId = guid(0)
noSpawner.outer.BuildPlayerUId = guid(999)
local inGuild = egg(44, wild, 40, 0, "PalEgg_Leaf_02")
inGuild.outer.GroupIdBelongTo = guid(901)
local foreignFarm = egg(45, wild, 50, 0, "PalEgg_Leaf_03")
linkFarm(foreignFarm, 801, 444, 99, true)
local invalidItem = egg(46, wild, 60, 0, "PalEgg_Leaf_04")
invalidItem.sourceSlots[1] = slot("Stone")
local twoItems = egg(47, wild, 70, 0, "PalEgg_Leaf_05")
twoItems.sourceSlots[2] = slot("PalEgg_Leaf_05")

current.redirectDestination = true
advance(3750)
assert(#requests == 0 and current.destinationCalls == 1, "native routing to a different bag blocks pickup")
assert(current.lastDestinationItem == "PalEgg_Water_02", "native routing uses the source slot's actual ID instead of the visual ID")
current.redirectDestination = false
reply = 1
advance(3500)
assert(#requests == 1 and requests[1] == 41, "verified wild egg with set builder and differing visual ID is collected")
assert(current.bag:GetItemStackCount(FName("PalEgg_Water_02")) == 1, "receipt uses the actual item ID")
assert(current.destinationCalls == 2, "confirmation and one-slot waiting do not repeat the native out-param lookup")
current.spaces[1], current.spaces[2] = slot(), slot()
reply = 1
advance(2250)
assert(#requests == 2 and requests[2] == 42, "a verified wild egg still qualifies with unreadable builder metadata")
assert(scans == 1, "source and capacity evidence do not introduce new discovery scans")

start(cfg)
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
local unconfirmed = egg(48, wild, 110, 0, "PalEgg_Water_02")
egg(49, wild, 210, 0, "PalEgg_Normal_01")
advance(1000)
assert(#requests == 1 and requests[1] == 48, "one request before confirmation")
unconfirmed.actor.bHidden = true
advance(11000)
assert(#requests == 1, "a hidden target without an inventory gain does not confirm pickup")
assert(current.destinationCalls == 1, "confirmation has no native out-param lookup")

-- Exercise the current state on each retry. Rank and probability are native
-- details behind the same effect, with the same one-extra stock bound.
for _, useFarm in ipairs({ false, true }) do
    cfg.CollectBreedingFarmEggs, cfg.CollectWildEggs = useFarm, not useFarm
    start(cfg)
    current.loaded = true
    local waiting = egg(51, wild, 110, 0, "PalEgg_Water_03")
    if useFarm then linkFarm(waiting, 851, 0, 22, true) end
    local second = egg(55, wild, 130, 0, "PalEgg_Water_03")
    if useFarm then linkFarm(second, 855, 0, 22, true) end
    current.spaces[1] = slot()
    current.party[5] = partySlot("NaughtyCat")
    current.bonusActive = true
    advance(1750)
    assert(#requests == 0 and current.destinationCalls == 0, "one slot is insufficient for an active stock bonus")
    current.party[5] = partySlot()
    advance(1000)
    assert(#requests == 0, "a still-active native effect remains protected after party removal")
    current.bonusActive = false
    reply = 1
    advance(1000)
    assert(#requests == 1 and requests[1] == 51, "the same egg resumes within one second once one slot is sufficient")
    current.spaces[1] = slot()
    current.party[5] = partySlot("BOSS_NaughtyCat")
    advance(1000)
    assert(#requests == 1, "a newly added Grintale reserves the second slot before its effect initializes")
    assert(scans == 1 and current.enumLookups == 1 and current.bonusCalls > 1, "slot and bonus retries need no discovery or repeated reflection")
end

cfg.CollectBreedingFarmEggs, cfg.CollectWildEggs = false, true
for _, breakSignature in ipairs({ false, true }) do
    start(cfg)
    current.loaded = true
    current.badBonusSignature, current.bonusUnreadable = breakSignature, not breakSignature
    current.spaces[1] = slot()
    egg(52, wild, 110, 0, "PalEgg_Water_03")
    current.partyUnavailable = true
    advance(1750)
    assert(#requests == 0, "unverified party and effect fall back to two slots")
    if breakSignature then assert(current.bonusCalls == 0, "an unverified native signature is never invoked") end
    current.partyUnavailable = false
    current.party[5] = partySlot("NaughtyCat")
    advance(1000)
    assert(#requests == 0, "the live party protects the Grintale bonus when reflection is unavailable")
    current.party[5] = partySlot()
    current.spaces[2] = slot()
    current.spaces[1].IsEmpty = function() return nil end
    advance(1000)
    assert(#requests == 0, "unverified slot occupancy blocks pickup")
    current.spaces[1], current.spaces[2] = slot(), slot("Stone")
    reply = 1
    advance(1000)
    assert(#requests == 1 and requests[1] == 52, "the live party permits one slot after removing Grintale without a reload")
end

cfg.ModifiedPickupMaxExtraEggs = 3
start(cfg)
current.loaded = true
current.spaces[1], current.spaces[2], current.spaces[3] = slot(), slot(), slot()
egg(53, wild, 110, 0, "PalEgg_Water_03")
advance(1750)
assert(#requests == 0 and current.destinationCalls == 0 and current.bonusCalls == 0, "configured three extras always require four slots")
current.spaces[4] = slot()
reply = 4
advance(1000)
assert(#requests == 1 and current.bag:GetItemStackCount(FName("PalEgg_Water_03")) == 4, "configured maximum can be received")

cfg.ModifiedPickupMaxExtraEggs = false
start(cfg)
current.loaded = true
current.spaces[1], current.spaces[2] = slot(), slot()
egg(54, wild, 110, 0, "PalEgg_Water_03")
advance(2500)
assert(#requests == 0 and current.destinationCalls == 0, "an unknown modified maximum blocks pickup")

-- Vegetable Cake produces two separate farm egg models.
cfg.ModifiedPickupMaxExtraEggs = nil
cfg.CollectBreedingFarmEggs = true
start(cfg)
current.loaded = true
current.spaces[1] = slot()
linkFarm(egg(56, wild, 110, 0, "PalEgg_Fire_04"), 856, 0, 22, true)
local sibling = egg(57, wild, 120, 0, "PalEgg_Fire_04")
linkFarm(sibling, 856, 0, 22, true)
current.parents[856].ConcreteModel.SpawnedEggInstanceIds[2] = current.models[1].outer.InstanceId
local stacked = egg(58, wild, 90, 0, "PalEgg_Fire_04")
stacked.sourceSlots[1].GetStackCount = function() return 2 end
reply = 1
advance(3000)
assert(#requests == 1 and requests[1] == 56, "one slot collects only the first farm egg; a bundled payload is skipped")
current.spaces[2] = slot()
reply = 1
advance(1000)
assert(#requests == 2 and requests[2] == 57, "the second spawned egg gets a separate capacity check and request")

for _, useFarm in ipairs({ false, true }) do
    cfg.WildEggRadius = useFarm and 25 or 50
    cfg.BreedingFarmEggRadius = useFarm and 50 or 25
    start(cfg)
    current.loaded = true
    current.spaces[1], current.spaces[2] = slot(), slot()
    local atBoundary = egg(61, wild, 5000, 0, "PalEgg_Fire_04")
    local outside = egg(62, wild, 5001, 0, "PalEgg_Fire_04")
    local shorterRange = egg(63, wild, 4500, 0, "PalEgg_Fire_04")
    if useFarm then
        linkFarm(atBoundary, 861, 0, 22, true)
        linkFarm(outside, 862, 0, 22, true)
    else
        linkFarm(shorterRange, 863, 0, 22, true)
    end
    reply = 1
    advance(3000)
    assert(#requests == 1 and requests[1] == 61 and scans == 1, "50m is inclusive only for the configured egg source")
end
print("Mocked collector checks passed.")
