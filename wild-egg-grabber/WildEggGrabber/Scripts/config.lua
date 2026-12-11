return {
    Enabled = true,

    -- Each egg source has its own enable switch and distance in metres.
    CollectWildEggs = true,
    CollectBreedingFarmEggs = false,
    WildEggRadius = 50.0,
    BreedingFarmEggRadius = 50.0,

    CollectionIntervalSeconds = 0.75,
    StartupWarmupSeconds = 15, -- wait after the world and player are ready
    DebugLogging = false, -- set true for pickup and capacity diagnostics

    -- Leave nil for the stock bonus. For a quantity-changing mod, set its
    -- verified maximum extra eggs per pickup, or false if the maximum is unknown.
    ModifiedPickupMaxExtraEggs = nil,

    -- Set to true to use the item table's Rarity value (0 through 4).
    -- These are item rarity tiers. Keep every tier enabled for all variants.
    FilterByRarity = false,
    AllowedRarities = {
        [0] = true,
        [1] = true,
        [2] = true,
        [3] = true,
        [4] = true,
    },
}
