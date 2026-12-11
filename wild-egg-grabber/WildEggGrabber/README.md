# Wild Egg Grabber v1.0.0

Wild Egg Grabber automatically collects nearby wild Pal Eggs into your inventory as you explore on foot or while mounted. It also offers optional collection from your own or your guild's breeding farms.

- Wild and farm collection have independent switches and ranges.
- Picks up the nearest eligible egg one at a time, including Mutated and Ominous Eggs.
- Checks inventory space before every pickup and accounts for Grintale's bonus egg.
- Collects spawned farm eggs when enabled. Eggs in incubators stay in place.

## Requirements

Install a Palworld-compatible version of UE4SS for Windows with game-thread timers and map-load hooks. UE4SS is installed separately.

Use the mod in single-player. In multiplayer, collection requires the local player to host the world. Players joining a remote host and dedicated servers cannot use this collector.

## Install

1. Close Palworld.
2. Open the Palworld game directory, the folder that already contains `Pal`.
3. Extract the ZIP directly into that game directory and merge the folders when prompted. If updating, save your existing `config.lua` before extraction and restore it afterward to keep your settings.
4. Check that `Pal\Binaries\Win64\ue4ss\Mods\WildEggGrabber\enabled.txt` and `Scripts\main.lua` inside that mod folder are present. Launch Palworld.

To uninstall, close Palworld and remove the `WildEggGrabber` folder from `Pal\Binaries\Win64\ue4ss\Mods`. To keep the files and turn off collection, set `Enabled = false` in the config and restart the game.

## Configuration

Edit `Pal\Binaries\Win64\ue4ss\Mods\WildEggGrabber\Scripts\config.lua` in a text editor. Save your changes and restart Palworld.

| Setting | Default | What it does |
|---|---|---|
| `Enabled` | `true` | Turns the mod on or off. |
| `CollectWildEggs` | `true` | Collects wild eggs. |
| `CollectBreedingFarmEggs` | `false` | Collects eggs from your breeding farms or your guild's farms. |
| `WildEggRadius` | `50.0` | Wild egg range in metres, from 1 to 200. |
| `BreedingFarmEggRadius` | `50.0` | Farm egg range in metres, from 1 to 200. |
| `CollectionIntervalSeconds` | `0.75` | Minimum time between pickups, from 0.25 to 30 seconds. |
| `StartupWarmupSeconds` | `15` | Wait after the world and player are ready, from 0 to 300 seconds. |
| `DebugLogging` | `false` | Writes collection diagnostics to the UE4SS log when enabled. |
| `ModifiedPickupMaxExtraEggs` | `nil` | Uses the game's standard bonus rules. If another mod changes pickup quantities, enter the known maximum number of extra eggs per pickup. Set `false` to pause collection if the maximum is unknown. |
| `FilterByRarity` | `false` | Turns on rarity filtering for both sources. |
| `AllowedRarities` | `[0]`–`[4]` all `true` | With rarity filtering on, set a tier to `false` to skip it. |

To enable breeding farm collection, set `CollectBreedingFarmEggs = true`. Keep `CollectWildEggs = true` to collect both kinds, or set it to `false` to collect only farm eggs. Set each range separately to suit how you play.

## Inventory, Grintale, and Vegetable Cake

The mod checks free slots in your Common inventory before every pickup. A normal egg needs one slot when the mod can verify that Grintale's bonus does not apply. It reserves two slots when Grintale is in your party, when the game still reports an extra-egg effect, or when it cannot verify the party. Grintale's partner skill changes the chance of one extra egg. The mod checks party changes in the same world.

If the Common bag is full or free space cannot be verified, eggs stay where they are. Collection resumes when enough space is available. The mod leaves your existing inventory items alone.

Vegetable Cake produces two separate farm eggs. Each egg gets its own space check, including any possible Grintale bonus. With room for only the first pickup, the second egg stays on the farm until you free enough space.

## Compatibility

Avoid enabling multiple automatic breeding egg collectors simultaneously, as they may attempt to collect the same eggs. If another mod modifies the number of eggs granted per pickup, adjust the inventory protection settings accordingly.

## Troubleshooting

- **Collection takes a while after loading.** The 15-second default delay starts after your world and character are ready. Finish loading and close any open menus.
- **An egg stays on the ground.** Check that its source is enabled, it is inside the matching range, and your Common bag has room. Leave two slots free with Grintale in your party.
- **Nothing happens.** Confirm the mod is installed at the path above and UE4SS is running. Set `DebugLogging = true`, restart, and look for `[WildEggGrabber]` in `Pal\Binaries\Win64\ue4ss\UE4SS.log`.
