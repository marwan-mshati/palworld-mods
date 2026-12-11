Complete Progressive World Loot Overhaul - Progressive Balanced

INSTALLATION
1. Install UE4SS and PalSchema. PalSchema is required.
2. Copy this edition folder into:
   Palworld\Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods
3. Install only one edition.
4. Do not combine Progressive, 3x, or 5x editions.
5. Fully restart Palworld.

INCLUDED
Approved Main world loot, including regional overworld and treasure chests, ordinary dungeon chests, special dungeon room chests, dungeon completion chests, dungeon end chests, high-level dungeon pools, Oil Rig chests and goal crates, supply drops, treasure maps, elemental treasures, enemy camps, seabases, junk, ground loot, Pal Souls, approved ground spheres, salvage, Ancient Relic Recycler rewards, World Tree loot, captured Pal cages, King Whale rewards, Skill Fruit Trees outside the explicit early exclusion, and the 32 approved world-loot bait rows.

EXCLUDED
Fishing is not modified. Fishponds are not modified. Expeditions are not modified. Ranch production and character production are not modified. Fixed/test/tutorial and disabled zero-weight rows are excluded.

BALANCE
Most eligible stackable rewards are approximately 1.5x to 2x vanilla.
Early regions are closer to 1.5x; late and endgame regions are closer to 2x.
Explicitly selected annoying, scarce, or low-yield materials may reach 2.25x.
Reward probabilities use the approved balanced Main design.

PROTECTED REWARDS
Schematics remain one copy. Weapons and armor remain one copy. Accessories remain one copy. Pendants and rings remain one copy. Shields and wearable equipment remain one copy. Skill Fruits remain one per reward entry. Stackable manuals can receive quantity boosts. Stackable keys can receive quantity boosts.

TECHNICAL SCOPE
Only WeightInSlot, MinNum, and MaxNum are patched when they differ from vanilla. No FieldName, SlotNo, StaticItemId, NumUnit, TreasureBoxGrade, BonusExpRate, dungeon routing, or pool structure is changed. No item or source row is added or deleted.

KNOWN UNRESOLVED DATA
Oilrig_Mini_02 remains provisionally classified as Oil Rig loot; its exact TypeB goal-crate mapping is not confirmed. DT_ItemLotteryDataTable row 8608 (WorldTree_Drop_HolyWater) remains completely vanilla because its active consumer is unresolved.

PATCHED ROWS
5685
