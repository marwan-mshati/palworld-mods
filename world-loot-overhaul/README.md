# Complete Progressive World Loot Overhaul (PalSchema)

A balance overhaul of Palworld's world loot. It covers chests, dungeons, supply drops, treasure maps, enemy camps, salvage and similar sources, about 5,700 rows of `DT_ItemLotteryDataTable`. Stackable rewards grow by region, from about 1.5x the vanilla amount in early areas to about 2x late. Single-copy rewards (schematics, weapons, armour, accessories) are protected.

| Path | Contents |
|---|---|
| `tools/generate_editions.js` | Node.js generator. It reads the game's DataTables from a local export (not included), classifies every loot row by source and region, applies the rules and writes a **sparse** patch that changes only `WeightInSlot`, `MinNum` and `MaxNum` where they differ from vanilla. No rows are added or deleted, and no structure is changed |
| `tools/loot_rules.json` | Declarative rules: source categories, regional multipliers, protected item classes, exclusions |
| `CompleteProgressiveWorldLootOverhaul/raw/world_loot_overhaul.json` | The generated PalSchema patch (Progressive edition) |
| `CompleteProgressiveWorldLootOverhaul/README.txt` | The player-facing description: scope, balance, protected rewards, known unresolved data |

Install: copy `CompleteProgressiveWorldLootOverhaul/` into `Palworld\Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods\` (UE4SS and PalSchema required). The 3x and 5x editions are produced by the same generator.
