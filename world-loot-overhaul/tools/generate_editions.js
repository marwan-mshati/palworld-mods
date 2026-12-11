"use strict";

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const GENERATOR_VERSION = "3.0.0";
const PROJECT_ROOT = path.resolve(__dirname, "..");
const WORKSPACE_ROOT = path.resolve(PROJECT_ROOT, "..", "..");
const REFERENCE_ROOT = path.join(WORKSPACE_ROOT, "PalworldReference", "Exports");
const RULES_PATH = path.join(__dirname, "loot_rules.json");
const GENERATOR_PATH = __filename;

const PATHS = {
  itemLottery: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Item", "DT_ItemLotteryDataTable.json"),
  itemData: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Item", "DT_ItemDataTable.json"),
  itemNames: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Text", "DT_ItemNameText.json"),
  fieldLottery: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Common", "DT_FieldLotteryNameDataTable.json"),
  dungeonItemLottery: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Dungeon", "DT_DungeonItemLotteryDataTable.json"),
  dungeonRewardSpawnerLottery: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Dungeon", "DT_DungeonRewardSpawnerLotteryDataTable.json"),
  dungeonLevel: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Dungeon", "DT_DungeonLevelDataTable.json"),
  dungeonSpawnArea: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Dungeon", "DT_DungeonSpawnAreaDataTable.json"),
  dungeonRewardSpawnerPoint: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "Blueprint", "Dungeon", "Spawner", "Reward", "BP_DungeonRewardSpawnerPoint.json"),
  dungeonRewardSpawnerPointHard03: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "Blueprint", "Dungeon", "Spawner", "Reward", "BP_DungeonRewardSpawnerPoint_Hard03.json"),
  dungeonTreasureSpawner: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "Blueprint", "Dungeon", "Spawner", "Item", "SpawnerClass", "BP_PalMapObjectSpawner_Treasure_Dungeon.json"),
  dungeonItemSpawnerNormal: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "Blueprint", "Dungeon", "Spawner", "Item", "BP_DungeonItemSpawnerPoint_Normal.json"),
  dungeonItemSpawnerSpecial: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "Blueprint", "Dungeon", "Spawner", "Item", "BP_DungeonItemSpawnerPoint_Special.json"),
  expeditions: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "CharacterTeamMission", "DT_CharacterTeamMissionDataTable.json"),
  fishingSpots: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Fishing", "DT_PalFishingSpotLotteryDataTable.json"),
  fishingSpotNames: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Fishing", "DT_PalFishingSpotLotteryNameDataTable.json"),
  fishShadows: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Fishing", "DT_PalFishShadowDataTable.json"),
  fishingBait: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Item", "DT_FishingBaitItem.json"),
  fishPond: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Fishing", "DT_PalFishPondLotteryDataTable.json"),
  fishPondNames: path.join(REFERENCE_ROOT, "Pal", "Content", "Pal", "DataTable", "Fishing", "DT_PalFishPondLotteryNameDataTable.json"),
};

const MAIN_JSON = path.join(PROJECT_ROOT, "raw", "world_loot_overhaul.json");
const FISHING_ROOT = path.join(PROJECT_ROOT, "FishingEdition");
const EXPEDITION_ROOT = path.join(PROJECT_ROOT, "ExpeditionEdition");
const MAIN_3X_ROOT = path.join(PROJECT_ROOT, "Main3xEdition");
const MAIN_5X_ROOT = path.join(PROJECT_ROOT, "Main5xEdition");
const BUILDS_ROOT = path.join(PROJECT_ROOT, "Builds");

const ALLOWED_PATCH_PROPERTIES = new Set(["WeightInSlot", "MinNum", "MaxNum"]);
const QUANTITY_PROPERTIES = new Set(["MinNum", "MaxNum"]);
const REGIONAL_FIELDS = new Set([
  "Grass01", "Grass02", "Forest01", "Forest02", "Desert01", "Desert02",
  "Volcano01", "Volcano02", "Snow01", "Snow02", "Sakurajima02",
  "DarkIsland02", "SkyIsland02", "Yakushima02",
]);
const PICKUP_FIELDS = new Set([
  "PalSphere", "PalSphere_Mega", "PalSphere_Giga",
  "PalSphere_Master", "PalSphere_Random", "SmallIsland01",
]);
const FIXED_TEST_ROWS = new Set([469, 470, 471, 472, 473, 474, 482, 3223]);

const EXPECTED_SYSTEM_COUNTS = {
  regional_chest: 1080,
  fixed_test: 8,
  ground_pickup: 8,
  ground_drop: 170,
  treasure: 519,
  production: 411,
  skill_fruit_tree: 350,
  junk: 90,
  oil_rig: 338,
  supply_drop: 388,
  expedition: 279,
  enemy_camp: 1470,
  salvage: 70,
  treasure_map: 305,
  fishing: 1259,
  fishpond: 150,
  special_world_reward: 1,
  dungeon_reward: 66,
  recycler: 1815,
};

function fail(message) {
  throw new Error(message);
}

function ensureFile(filePath) {
  if (!fs.existsSync(filePath)) fail(`Required source is missing: ${filePath}`);
}

function readJson(filePath) {
  ensureFile(filePath);
  return JSON.parse(fs.readFileSync(filePath, "utf8"));
}

function findRows(value) {
  let result = null;
  (function walk(node) {
    if (result || !node || typeof node !== "object") return;
    if (node.Rows && typeof node.Rows === "object" && !Array.isArray(node.Rows)) {
      result = node.Rows;
      return;
    }
    for (const child of Object.values(node)) walk(child);
  })(value);
  if (!result) fail("Could not locate a Rows object in an FModel export.");
  return result;
}

function sha256File(filePath) {
  return crypto.createHash("sha256").update(fs.readFileSync(filePath)).digest("hex").toUpperCase();
}

function deepClone(value) {
  return JSON.parse(JSON.stringify(value));
}

function sortNumericObject(input) {
  const output = {};
  for (const key of Object.keys(input).sort((a, b) => Number(a) - Number(b))) {
    const props = input[key];
    const ordered = {};
    for (const property of ["WeightInSlot", "MinNum", "MaxNum"]) {
      if (Object.prototype.hasOwnProperty.call(props, property)) ordered[property] = props[property];
    }
    output[key] = ordered;
  }
  return output;
}

function stableJson(value) {
  return `${JSON.stringify(value, null, 2)}\n`;
}

function roundNumber(value, places = 10) {
  const scale = 10 ** places;
  return Math.round((value + Number.EPSILON) * scale) / scale;
}

function ceilNumber(value, places = 10) {
  const scale = 10 ** places;
  return Math.ceil((value - Number.EPSILON) * scale) / scale;
}

function median(values) {
  if (!values.length) return 1;
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
}

function average(values) {
  return values.length ? values.reduce((sum, value) => sum + value, 0) / values.length : 1;
}

function classifySystem(rowNumber, row) {
  const field = row.FieldName;
  if (FIXED_TEST_ROWS.has(rowNumber)) return "fixed_test";
  if (/FishPond/i.test(field)) return "fishpond";
  if (/_Fishing/i.test(field)) return "fishing";
  if (/^Expedition_/i.test(field)) return "expedition";
  if (REGIONAL_FIELDS.has(field)) return "regional_chest";
  if (PICKUP_FIELDS.has(field)) return "ground_pickup";
  if (/_Drop/i.test(field) || field === "KingWhale_Drop") return "ground_drop";
  if (/^Fruits/i.test(field)) return "skill_fruit_tree";
  if (/^Junk/i.test(field)) return "junk";
  if (/^Oilrig/i.test(field)) return "oil_rig";
  if (/Supply/i.test(field)) return "supply_drop";
  if (/^EnemyCamp/i.test(field)) return "enemy_camp";
  if (/^Salvage/i.test(field)) return "salvage";
  if (/^TreasureMap/i.test(field)) return "treasure_map";
  if (field === "PalCapturedCage") return "special_world_reward";
  if (/_Dungeon_/i.test(field)) return "dungeon_reward";
  if (/^AncientRelicRecycler/i.test(field)) return "recycler";
  if (/Treasure/i.test(field)) return "treasure";
  return "production";
}

function classifyRegion(fieldName) {
  const field = fieldName.toLowerCase();
  if (field.includes("worldtree")) return "WorldTree";
  if (field.includes("yakushima")) return "Yakushima";
  if (field.includes("darkisland") || field.includes("yamijima")) return "DarkIsland";
  if (field.includes("skyisland")) return "SkyIsland";
  if (field.includes("sakurajima")) return "Sakurajima";
  if (field.includes("volcano")) return "Volcano";
  if (field.includes("desert") || field.includes("dessert")) return "Desert";
  if (field.includes("snow")) return "Snow";
  if (field.includes("forest")) return "Forest";
  if (field.includes("grass")) return "Grass";
  return "Nonregional";
}

function itemCategory(item) {
  const typeB = String(item.TypeB || "").replace(/^EPalItemTypeB::/, "");
  const typeA = String(item.TypeA || "").replace(/^EPalItemTypeA::/, "");
  return typeB || typeA || "Unknown";
}

function isSingleCopy(itemId, item, rules, source = null) {
  if (Number(item.MaxStackCount) === 1) return true;
  if (/^Blueprint_/i.test(itemId)) return true;
  const combined = `${item.TypeA || ""}|${item.TypeB || ""}`;
  if (source && Number(source.MaxNum) === 1
      && rules.protection.typePatterns.some((pattern) => new RegExp(pattern, "i").test(combined))) return true;
  if (source && Number(source.MaxNum) === 1 && /(?:Key|Manual|TechnologyBook|Unique)/i.test(itemId)) return true;
  if (rules.protection.explicitItemIds.some((id) => id.toLowerCase() === itemId.toLowerCase())) return true;
  return false;
}

function initializeRules() {
  ensureFile(MAIN_JSON);
  for (const sourcePath of Object.values(PATHS)) ensureFile(sourcePath);
  const sourceRows = findRows(readJson(PATHS.itemLottery));
  const existing = readJson(MAIN_JSON);
  if (Object.keys(existing).length !== 1 || !existing.DT_ItemLotteryDataTable) {
    fail("Existing Main JSON is not the expected one-table PalSchema patch.");
  }
  const baseline = sortNumericObject(existing.DT_ItemLotteryDataTable);
  const intentionalReductions = [];
  for (const [rowKey, patch] of Object.entries(baseline)) {
    const vanilla = sourceRows[rowKey];
    if (!vanilla) fail(`Baseline row ${rowKey} is missing from the current source.`);
    if (patch.WeightInSlot !== undefined && patch.WeightInSlot < vanilla.WeightInSlot) {
      intentionalReductions.push(Number(rowKey));
    }
  }
  const rules = {
    initialized: true,
    generatorVersion: GENERATOR_VERSION,
    baselineDescription: "Verified 5,331-row Main patch preserved as exact per-row declarative overrides.",
    baselineSourceJsonSha256: sha256File(MAIN_JSON),
    baselineSharedOverrides: baseline,
    protection: {
      typePatterns: [
        "^EPalItemTypeA::Blueprint\\|",
        "^EPalItemTypeA::Weapon\\|",
        "^EPalItemTypeA::Armor\\|",
        "^EPalItemTypeA::Accessory\\|",
        "^EPalItemTypeA::MonsterEquipWeapon\\|",
        "\\|EPalItemTypeB::Blueprint$"
      ],
      explicitItemIds: []
    },
    sharedCore: {
      disabledRowsFullyVanilla: [481, 497, 515, 517, 518],
      worldLootBaitRows: [
        25, 644, 692, 693, 737, 738, 790, 1306, 1321, 1329, 1337, 1345,
        1492, 1532, 2252, 2261, 2262, 2330, 2420, 2421, 4206, 4278, 4362,
        4436, 4505, 4573, 4712, 4749, 8366, 8367, 8394, 8395
      ],
      baitQuantityStrategy: "Median baseline MinNum and MaxNum multipliers from eligible non-bait peers in the same acquisition system and region.",
      explicitVanillaRanges: [[1118, 1195]],
      unresolvedRowsLeftVanilla: [8608],
      provisionalOilRigPool: "Oilrig_Mini_02",
      provisionalOilRigModifiedRowsExpected: 54
    },
    probability: {
      correctionRule: "For every baseline row whose raw weight was increased, raise weight without reducing any existing weight until final normalized probability is at least vanilla.",
      intentionalReductionRows: intentionalReductions,
      intentionalReductionCategories: [
        "Selected Medicines clutter",
        "Selected MeatAndPotatoes food clutter",
        "Selected RoughBullet ammunition clutter"
      ]
    },
    fishing: {
      routingBranch: "spot-controlled",
      routingProperty: "GainItemLotteryName",
      regionOrder: [
        "Grass", "Forest", "Desert", "Volcano", "Snow",
        "Sakurajima", "DarkIsland", "SkyIsland", "WorldTree"
      ],
      maxMultipliers: {
        Grass: 1.5,
        Forest: 1.6,
        Desert: 1.75,
        Volcano: 1.85,
        Snow: 1.85,
        Sakurajima: 2.0,
        DarkIsland: 2.15,
        SkyIsland: 2.25,
        WorldTree: 2.5
      },
      minMultipliers: {
        Grass: 1.0,
        Forest: 1.0,
        Desert: 1.1,
        Volcano: 1.15,
        Snow: 1.15,
        Sakurajima: 1.25,
        DarkIsland: 1.35,
        SkyIsland: 1.45,
        WorldTree: 1.6
      },
      difficultyBands: [
        {"maximum": 40, "addition": 0.0},
        {"maximum": 70, "addition": 0.05},
        {"maximum": 90, "addition": 0.1},
        {"maximum": 110, "addition": 0.15},
        {"maximum": 1000000, "addition": 0.2}
      ],
      maxCap: 3.0,
      minCap: 1.75,
      fishpondIncreaseRetention: 0.85,
      fishpondSizeAdditions: {
        Small: 0.0,
        Medium: 0.05,
        Big: 0.1
      },
      fishpondMaxCap: 2.5,
      fishpondMinMultipliers: {
        Grass: 1.0,
        Forest: 1.0,
        Desert: 1.1,
        Volcano: 1.1,
        Snow: 1.1,
        Sakurajima: 1.2,
        DarkIsland: 1.25,
        SkyIsland: 1.25,
        WorldTree: 1.35
      }
    },
    expedition: {
      eligibleRanges: [
        [2041, 2147],
        [2149, 2156],
        [2158, 2165],
        [2167, 2174],
        [2176, 2183],
        [2185, 2192],
        [2194, 2201],
        [2203, 2210],
        [8669, 8776]
      ],
      protectedOneCopyRows: [2148, 2166, 2175, 2184, 2193, 2202, 2211],
      protectedVanillaRangeRows: [2157]
    }
  };
  fs.writeFileSync(RULES_PATH, stableJson(rules), "utf8");
  console.log(`Initialized declarative rules with ${Object.keys(baseline).length} baseline rows.`);
  console.log(`Recorded ${intentionalReductions.length} explicit intentional weight-reduction rows.`);
}

function loadSources() {
  for (const sourcePath of Object.values(PATHS)) ensureFile(sourcePath);
  return {
    itemLottery: findRows(readJson(PATHS.itemLottery)),
    itemData: findRows(readJson(PATHS.itemData)),
    fieldLottery: findRows(readJson(PATHS.fieldLottery)),
    expeditions: findRows(readJson(PATHS.expeditions)),
    fishingSpots: findRows(readJson(PATHS.fishingSpots)),
    fishingSpotNames: findRows(readJson(PATHS.fishingSpotNames)),
    fishShadows: findRows(readJson(PATHS.fishShadows)),
    fishingBait: findRows(readJson(PATHS.fishingBait)),
    fishPond: findRows(readJson(PATHS.fishPond)),
    fishPondNames: findRows(readJson(PATHS.fishPondNames)),
  };
}

function validateCurrentClassification(sourceRows) {
  const counts = {};
  for (const [rowKey, row] of Object.entries(sourceRows)) {
    const system = classifySystem(Number(rowKey), row);
    counts[system] = (counts[system] || 0) + 1;
  }
  for (const [system, expected] of Object.entries(EXPECTED_SYSTEM_COUNTS)) {
    if (counts[system] !== expected) {
      fail(`Current ${system} row count is ${counts[system]}, expected reviewed count ${expected}. Classification review required.`);
    }
  }
  const total = Object.values(counts).reduce((sum, count) => sum + count, 0);
  if (total !== Object.keys(sourceRows).length) fail("Not every source row was classified exactly once.");
  return counts;
}

function buildItemLookup(itemRows) {
  const lookup = new Map();
  for (const [itemId, item] of Object.entries(itemRows)) {
    const key = itemId.toLowerCase();
    if (lookup.has(key)) fail(`Case-insensitive duplicate item ID: ${itemId}`);
    lookup.set(key, {canonicalId: itemId, data: item});
  }
  return lookup;
}

function validateRouting(sources, sourceRows) {
  const fishingFields = new Set(
    Object.entries(sourceRows)
      .filter(([key, row]) => classifySystem(Number(key), row) === "fishing")
      .map(([, row]) => row.FieldName)
  );
  const pondFields = new Set(
    Object.entries(sourceRows)
      .filter(([key, row]) => classifySystem(Number(key), row) === "fishpond")
      .map(([, row]) => row.FieldName)
  );
  const spotRoutes = new Set();
  for (const [rowName, row] of Object.entries(sources.fishingSpots)) {
    if (!row.GainItemLotteryName) fail(`Fishing spot row ${rowName} has no GainItemLotteryName.`);
    if (Object.keys(row).some((key) => /bait/i.test(key))) {
      fail(`Fishing spot row ${rowName} unexpectedly contains a bait-routing property.`);
    }
    spotRoutes.add(String(row.GainItemLotteryName).toLowerCase());
  }
  for (const field of fishingFields) {
    if (!spotRoutes.has(String(field).toLowerCase())) fail(`Fishing FieldName ${field} has no current fishing-spot route.`);
  }
  const pondRoutes = new Set();
  for (const [rowName, row] of Object.entries(sources.fishPond)) {
    if (!row.GainItemLotteryName) fail(`Fishpond row ${rowName} has no GainItemLotteryName.`);
    pondRoutes.add(String(row.GainItemLotteryName).toLowerCase());
  }
  for (const field of pondFields) {
    if (!pondRoutes.has(String(field).toLowerCase())) fail(`Fishpond FieldName ${field} has no current fishpond route.`);
  }
  const baitRouteProperties = new Set();
  for (const bait of Object.values(sources.fishingBait)) {
    for (const property of Object.keys(bait)) {
      if (/lotteryname|fieldname/i.test(property)) baitRouteProperties.add(property);
    }
  }
  if (baitRouteProperties.size) fail(`Fishing bait unexpectedly contains route properties: ${[...baitRouteProperties].join(", ")}`);
  const expeditionRoutes = new Set(Object.values(sources.expeditions).map((row) => String(row.ItemFieldLotteryName).toLowerCase()));
  const expeditionFields = new Set(
    Object.entries(sourceRows)
      .filter(([key, row]) => classifySystem(Number(key), row) === "expedition")
      .map(([, row]) => row.FieldName)
  );
  for (const field of expeditionFields) {
    if (!expeditionRoutes.has(String(field).toLowerCase())) fail(`Expedition FieldName ${field} has no mission route.`);
  }
  if (expeditionRoutes.size !== 18) fail(`Expected 18 expedition mission routes, found ${expeditionRoutes.size}.`);
  return {
    branch: "spot-controlled",
    evidence: {
      fishingSpotProperty: "GainItemLotteryName",
      fishingSpotRouteCount: spotRoutes.size,
      baitRouteProperties: [],
      baitModifierProperties: [
        "HitBarSizeRate", "MissFightAmountRate", "SuccessFightAmountRate",
        "SearchProbabilityRate", "StartProgressAmountPercent",
        "EnemyAddDropPercent", "ItemLotteryAddDropPercent"
      ],
      fishpondProperty: "GainItemLotteryName",
      fishpondRouteCount: pondRoutes.size,
      expeditionProperty: "ItemFieldLotteryName",
      expeditionRouteCount: expeditionRoutes.size
    }
  };
}

function effectiveValue(sourceRow, patchRow, property) {
  return patchRow && patchRow[property] !== undefined ? patchRow[property] : sourceRow[property];
}

function prunePatch(patch, sourceRows) {
  for (const rowKey of Object.keys(patch)) {
    const source = sourceRows[rowKey];
    if (!source) fail(`Patch row ${rowKey} does not exist.`);
    const output = {};
    for (const [property, value] of Object.entries(patch[rowKey])) {
      if (!ALLOWED_PATCH_PROPERTIES.has(property)) fail(`Invalid patch property ${property} on row ${rowKey}.`);
      if (source[property] !== value) output[property] = value;
    }
    if (Object.keys(output).length) patch[rowKey] = output;
    else delete patch[rowKey];
  }
  return sortNumericObject(patch);
}

function rowInRanges(rowNumber, ranges) {
  return ranges.some(([start, end]) => rowNumber >= start && rowNumber <= end);
}

function applySharedCorrections(rules, sources, itemLookup) {
  const sourceRows = sources.itemLottery;
  let patch = deepClone(rules.baselineSharedOverrides);
  const reasons = new Map();
  for (const rowKey of Object.keys(patch)) {
    reasons.set(rowKey, {reason: "Preserved verified Main baseline override", editionSource: "Shared Core"});
  }

  for (const [rowKey, source] of Object.entries(sourceRows)) {
    if (source.WeightInSlot === 0) {
      delete patch[rowKey];
      reasons.delete(rowKey);
    }
  }
  for (const rowNumber of rules.sharedCore.disabledRowsFullyVanilla) {
    delete patch[String(rowNumber)];
    reasons.delete(String(rowNumber));
  }
  for (const [start, end] of rules.sharedCore.explicitVanillaRanges) {
    for (let rowNumber = start; rowNumber <= end; rowNumber += 1) {
      delete patch[String(rowNumber)];
      reasons.delete(String(rowNumber));
    }
  }
  for (const rowNumber of rules.sharedCore.unresolvedRowsLeftVanilla) {
    delete patch[String(rowNumber)];
    reasons.delete(String(rowNumber));
  }
  for (const [rowKey, patchRow] of Object.entries(patch)) {
    const source = sourceRows[rowKey];
    const itemRecord = source && itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!source || !itemRecord || !isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)) continue;
    delete patchRow.MinNum;
    delete patchRow.MaxNum;
    if (Object.keys(patchRow).length) {
      reasons.set(rowKey, {
        reason: "Shared Core probability override retained; single-copy quantity remains vanilla",
        editionSource: "Shared Core"
      });
    } else {
      delete patch[rowKey];
      reasons.delete(rowKey);
    }
  }

  const baitSet = new Set(rules.sharedCore.worldLootBaitRows.map(String));
  const peerGroups = new Map();
  for (const [rowKey, source] of Object.entries(sourceRows)) {
    const rowNumber = Number(rowKey);
    const system = classifySystem(rowNumber, source);
    if (["fishing", "fishpond", "expedition", "production", "fixed_test"].includes(system)) continue;
    if (baitSet.has(rowKey) || source.WeightInSlot === 0) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord || isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)) continue;
    const patchRow = patch[rowKey];
    if (!patchRow || patchRow.MaxNum === undefined) continue;
    const groupKey = `${system}|${classifyRegion(source.FieldName)}`;
    if (!peerGroups.has(groupKey)) peerGroups.set(groupKey, {min: [], max: []});
    const group = peerGroups.get(groupKey);
    if (source.MaxNum > 0) group.max.push(patchRow.MaxNum / source.MaxNum);
    if (patchRow.MinNum !== undefined && source.MinNum > 0) group.min.push(patchRow.MinNum / source.MinNum);
  }

  for (const rowNumber of rules.sharedCore.worldLootBaitRows) {
    const rowKey = String(rowNumber);
    const source = sourceRows[rowKey];
    if (!source) fail(`Configured Shared Core bait row ${rowNumber} is missing.`);
    const system = classifySystem(rowNumber, source);
    if (system === "fishing" || system === "fishpond") fail(`World-loot bait row ${rowNumber} was classified as a fishing acquisition.`);
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) fail(`Bait row ${rowNumber} has unknown item ${source.StaticItemId}.`);
    if (isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)) continue;
    const groupKey = `${system}|${classifyRegion(source.FieldName)}`;
    const group = peerGroups.get(groupKey);
    if (!group || !group.max.length) fail(`No progressive peer quantities exist for bait row ${rowNumber} group ${groupKey}.`);
    const maxMultiplier = Math.min(3, Math.max(1, median(group.max)));
    const minMultiplier = Math.min(1.75, Math.max(1, median(group.min)));
    const newMax = Math.min(source.MaxNum * 3, Math.max(source.MaxNum + 1, Math.round(source.MaxNum * maxMultiplier)));
    const newMin = Math.min(newMax, Math.max(source.MinNum, Math.round(source.MinNum * minMultiplier)));
    patch[rowKey] = patch[rowKey] || {};
    if (newMin !== source.MinNum) patch[rowKey].MinNum = newMin;
    if (newMax !== source.MaxNum) patch[rowKey].MaxNum = newMax;
    reasons.set(rowKey, {
      reason: `World-loot bait reclassified by acquisition source; peer scaling ${groupKey} Min ${roundNumber(minMultiplier, 4)}x Max ${roundNumber(maxMultiplier, 4)}x`,
      editionSource: "Shared Core"
    });
  }

  patch = prunePatch(patch, sourceRows);
  const probabilityCorrections = correctProbabilityRegressions(patch, sourceRows, rules, reasons);
  patch = prunePatch(patch, sourceRows);
  return {patch, reasons, probabilityCorrections};
}

function correctProbabilityRegressions(patch, sourceRows, rules, reasons) {
  const intentional = new Set(rules.probability.intentionalReductionRows.map(String));
  const pools = new Map();
  for (const [rowKey, source] of Object.entries(sourceRows)) {
    const poolKey = `${source.FieldName}|${source.SlotNo}`;
    if (!pools.has(poolKey)) pools.set(poolKey, []);
    pools.get(poolKey).push(rowKey);
  }
  const corrections = [];
  for (const [poolKey, rowKeys] of pools) {
    const vanillaTotal = rowKeys.reduce((sum, rowKey) => sum + sourceRows[rowKey].WeightInSlot, 0);
    if (vanillaTotal <= 0) continue;
    const candidates = rowKeys.filter((rowKey) => {
      const baseline = rules.baselineSharedOverrides[rowKey];
      return baseline && baseline.WeightInSlot !== undefined
        && baseline.WeightInSlot > sourceRows[rowKey].WeightInSlot
        && !intentional.has(rowKey);
    });
    if (!candidates.length) continue;
    const currentWeight = (rowKey) => effectiveValue(sourceRows[rowKey], patch[rowKey], "WeightInSlot");
    const targets = new Map(candidates.map((rowKey) => [rowKey, sourceRows[rowKey].WeightInSlot / vanillaTotal]));
    const candidateSet = new Set(candidates);
    const fixedWeight = rowKeys
      .filter((rowKey) => !candidateSet.has(rowKey))
      .reduce((sum, rowKey) => sum + currentWeight(rowKey), 0);
    const targetSum = candidates.reduce((sum, rowKey) => sum + targets.get(rowKey), 0);
    let total;
    if (targetSum >= 1 - 1e-13) {
      if (fixedWeight > 1e-10 || Math.abs(targetSum - 1) > 1e-9) {
        fail(`Probability constraints are infeasible for pool ${poolKey}.`);
      }
      total = Math.max(...candidates.map((rowKey) => currentWeight(rowKey) / targets.get(rowKey)));
    } else {
      const equation = (candidateTotal) =>
        fixedWeight
        + candidates.reduce((sum, rowKey) => sum + Math.max(currentWeight(rowKey), targets.get(rowKey) * candidateTotal), 0)
        - candidateTotal;
      let low = rowKeys.reduce((sum, rowKey) => sum + currentWeight(rowKey), 0);
      let high = Math.max(low, fixedWeight / Math.max(1e-12, 1 - targetSum));
      while (equation(high) > 0) high *= 2;
      for (let iteration = 0; iteration < 100; iteration += 1) {
        const middle = (low + high) / 2;
        if (equation(middle) > 0) low = middle;
        else high = middle;
      }
      total = high;
    }
    for (const rowKey of candidates) {
      const source = sourceRows[rowKey];
      const beforeWeight = currentWeight(rowKey);
      const requiredWeight = Math.max(beforeWeight, targets.get(rowKey) * total);
      if (requiredWeight > beforeWeight + 1e-10) {
        patch[rowKey] = patch[rowKey] || {};
        patch[rowKey].WeightInSlot = ceilNumber(requiredWeight, 10);
      }
    }
    for (let pass = 0; pass < 20; pass += 1) {
      const modTotal = rowKeys.reduce((sum, rowKey) => sum + effectiveValue(sourceRows[rowKey], patch[rowKey], "WeightInSlot"), 0);
      let changed = false;
      for (const rowKey of candidates) {
        const source = sourceRows[rowKey];
        const modWeight = effectiveValue(source, patch[rowKey], "WeightInSlot");
        const vanillaProbability = source.WeightInSlot / vanillaTotal;
        const modProbability = modWeight / modTotal;
        if (modProbability + 1e-11 < vanillaProbability) {
          const otherWeight = modTotal - modWeight;
          const required = vanillaProbability * otherWeight / (1 - vanillaProbability);
          patch[rowKey] = patch[rowKey] || {};
          patch[rowKey].WeightInSlot = ceilNumber(Math.max(modWeight, required), 10);
          changed = true;
        }
      }
      if (!changed) break;
    }
    const finalTotal = rowKeys.reduce((sum, rowKey) => sum + effectiveValue(sourceRows[rowKey], patch[rowKey], "WeightInSlot"), 0);
    for (const rowKey of candidates) {
      const source = sourceRows[rowKey];
      const baselinePatch = rules.baselineSharedOverrides[rowKey];
      const baselineWeight = baselinePatch.WeightInSlot;
      const finalWeight = effectiveValue(source, patch[rowKey], "WeightInSlot");
      const vanillaProbability = source.WeightInSlot / vanillaTotal;
      const baselineTotal = rowKeys.reduce(
        (sum, key) => sum + effectiveValue(sourceRows[key], rules.baselineSharedOverrides[key], "WeightInSlot"),
        0
      );
      const baselineProbability = baselineWeight / baselineTotal;
      const finalProbability = finalWeight / finalTotal;
      if (finalProbability + 1e-9 < vanillaProbability) {
        fail(`Probability regression remains on row ${rowKey}.`);
      }
      if (finalWeight > baselineWeight + 1e-9) {
        corrections.push({
          row: Number(rowKey),
          fieldName: source.FieldName,
          slotNo: source.SlotNo,
          staticItemId: source.StaticItemId,
          vanillaWeight: source.WeightInSlot,
          baselineWeight,
          correctedWeight: finalWeight,
          vanillaProbability: roundNumber(vanillaProbability, 10),
          baselineProbability: roundNumber(baselineProbability, 10),
          correctedProbability: roundNumber(finalProbability, 10)
        });
        reasons.set(rowKey, {
          reason: "Baseline weight retained and raised only enough to remove a normalized-probability regression",
          editionSource: "Shared Core"
        });
      }
    }
  }
  return corrections.sort((a, b) => a.row - b.row);
}

function buildFishingRouteStats(sources) {
  const grouped = new Map();
  for (const row of Object.values(sources.fishingSpots)) {
    const routeKey = String(row.GainItemLotteryName).toLowerCase();
    if (!grouped.has(routeKey)) grouped.set(routeKey, []);
    grouped.get(routeKey).push(row);
  }
  const stats = new Map();
  for (const [fieldName, rows] of grouped) {
    const totalWeight = rows.reduce((sum, row) => sum + row.Weight, 0);
    const weightedDifficulty = rows.reduce((sum, row) => sum + row.Weight * row.Difficulty, 0) / totalWeight;
    stats.set(fieldName, {
      weightedDifficulty,
      spotDifficultyEnums: [...new Set(rows.map((row) => row.FishingSpotDifficulty))].sort(),
      minLevel: Math.min(...rows.map((row) => row.MinLevel)),
      maxLevel: Math.max(...rows.map((row) => row.MaxLevel)),
      timeRestrictions: [...new Set(rows.map((row) => row.OnlyTime))].sort(),
      fishShadowCount: new Set(rows.map((row) => row.FishShadowId)).size
    });
  }
  return stats;
}

function difficultyAddition(weightedDifficulty, rules) {
  const band = rules.fishing.difficultyBands.find((candidate) => weightedDifficulty <= candidate.maximum);
  return band ? band.addition : rules.fishing.difficultyBands[rules.fishing.difficultyBands.length - 1].addition;
}

function applyFishingExtension(shared, rules, sources, itemLookup) {
  const patch = deepClone(shared.patch);
  const reasons = new Map(shared.reasons);
  const routeStats = buildFishingRouteStats(sources);
  const pondRoutes = new Map();
  const pondSizeRank = {Small: 0, Medium: 1, Big: 2};
  for (const row of Object.values(sources.fishPond)) {
    const routeKey = String(row.GainItemLotteryName).toLowerCase();
    if (!pondRoutes.has(routeKey)) pondRoutes.set(routeKey, []);
    pondRoutes.get(routeKey).push(row);
  }
  const extensionRows = {fishing: 0, fishpond: 0};
  const cappedRows = [];
  const protectedRows = [];
  const disabledRows = [];
  const vanillaRows = [];

  for (const [rowKey, source] of Object.entries(sources.itemLottery)) {
    const rowNumber = Number(rowKey);
    const system = classifySystem(rowNumber, source);
    if (system !== "fishing" && system !== "fishpond") continue;
    if (source.WeightInSlot === 0) {
      disabledRows.push(rowNumber);
      continue;
    }
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) fail(`Fishing row ${rowNumber} has unknown item ${source.StaticItemId}.`);
    if (isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)) {
      protectedRows.push(rowNumber);
      vanillaRows.push(rowNumber);
      continue;
    }
    const region = classifyRegion(source.FieldName);
    const base = rules.fishing.maxMultipliers[region];
    if (!base) fail(`No Fishing regional multiplier for ${region} row ${rowNumber}.`);
    let maxMultiplier;
    let minMultiplier;
    let reason;
    if (system === "fishing") {
      const route = routeStats.get(String(source.FieldName).toLowerCase());
      if (!route) fail(`No fishing route statistics for ${source.FieldName}.`);
      const addition = difficultyAddition(route.weightedDifficulty, rules);
      maxMultiplier = Math.min(rules.fishing.maxCap, base + addition);
      minMultiplier = Math.min(rules.fishing.minCap, rules.fishing.minMultipliers[region]);
      reason = `Fishing Extension spot-controlled ${region} ${roundNumber(base, 3)}x + difficulty ${roundNumber(addition, 3)}`;
    } else {
      const routes = pondRoutes.get(String(source.FieldName).toLowerCase());
      if (!routes || !routes.length) fail(`No fishpond route for ${source.FieldName}.`);
      const highestSize = routes.reduce((best, row) =>
        pondSizeRank[row.LotteryName] > pondSizeRank[best] ? row.LotteryName : best, "Small");
      const retainedBase = 1 + (base - 1) * rules.fishing.fishpondIncreaseRetention;
      maxMultiplier = Math.min(
        rules.fishing.fishpondMaxCap,
        retainedBase + rules.fishing.fishpondSizeAdditions[highestSize]
      );
      minMultiplier = Math.min(rules.fishing.minCap, rules.fishing.fishpondMinMultipliers[region]);
      reason = `Fishing Extension passive fishpond ${region}; 85% retained increase + ${highestSize} adjustment`;
    }
    if (source.MaxNum <= 0) {
      vanillaRows.push(rowNumber);
      continue;
    }
    const uncappedMax = Math.max(source.MaxNum + 1, Math.round(source.MaxNum * maxMultiplier));
    const cap = Math.round(source.MaxNum * (system === "fishpond" ? rules.fishing.fishpondMaxCap : rules.fishing.maxCap));
    const newMax = Math.max(source.MaxNum, Math.min(cap, uncappedMax));
    const newMin = Math.min(newMax, Math.max(source.MinNum, Math.round(source.MinNum * minMultiplier)));
    if (newMax === cap && uncappedMax > cap) cappedRows.push(rowNumber);
    const extensionPatch = {};
    if (newMin !== source.MinNum) extensionPatch.MinNum = newMin;
    if (newMax !== source.MaxNum) extensionPatch.MaxNum = newMax;
    if (Object.keys(extensionPatch).length) {
      patch[rowKey] = extensionPatch;
      reasons.set(rowKey, {reason, editionSource: "Fishing Extension"});
      extensionRows[system] += 1;
    } else {
      vanillaRows.push(rowNumber);
    }
  }
  return {
    patch: prunePatch(patch, sources.itemLottery),
    reasons,
    extensionRows,
    cappedRows,
    protectedRows,
    disabledRows,
    vanillaRows,
    routeStats
  };
}

function applyExpeditionExtension(shared, rules, sources) {
  const patch = deepClone(shared.patch);
  const reasons = new Map(shared.reasons);
  const eligibleRows = [];
  for (const [start, end] of rules.expedition.eligibleRanges) {
    for (let rowNumber = start; rowNumber <= end; rowNumber += 1) eligibleRows.push(rowNumber);
  }
  if (eligibleRows.length !== 271) fail(`Expedition eligible ranges contain ${eligibleRows.length} rows, expected 271.`);
  for (const rowNumber of eligibleRows) {
    const rowKey = String(rowNumber);
    const source = sources.itemLottery[rowKey];
    if (!source || classifySystem(rowNumber, source) !== "expedition") {
      fail(`Configured expedition row ${rowNumber} is missing or misclassified.`);
    }
    patch[rowKey] = {
      MinNum: source.MinNum * 2,
      MaxNum: source.MaxNum * 2
    };
    reasons.set(rowKey, {
      reason: "Expedition Extension exact 2x vanilla MinNum and MaxNum; vanilla weight preserved",
      editionSource: "Expedition Extension"
    });
  }
  for (const rowNumber of [...rules.expedition.protectedOneCopyRows, ...rules.expedition.protectedVanillaRangeRows]) {
    delete patch[String(rowNumber)];
    reasons.delete(String(rowNumber));
  }
  return {
    patch: prunePatch(patch, sources.itemLottery),
    reasons,
    eligibleRows
  };
}

function validatePatch(name, patch, reasons, rules, sources, itemLookup) {
  const sourceRows = sources.itemLottery;
  const errors = [];
  const intentionalReductionRows = new Set(rules.probability.intentionalReductionRows.map(String));
  let changedPropertyCount = 0;
  for (const [rowKey, patchRow] of Object.entries(patch)) {
    const rowNumber = Number(rowKey);
    const source = sourceRows[rowKey];
    if (!source) errors.push(`Missing source row ${rowKey}`);
    if (!Number.isInteger(rowNumber)) errors.push(`Non-numeric row key ${rowKey}`);
    if (!reasons.has(rowKey)) errors.push(`Missing change reason for row ${rowKey}`);
    for (const [property, value] of Object.entries(patchRow)) {
      changedPropertyCount += 1;
      if (!ALLOWED_PATCH_PROPERTIES.has(property)) errors.push(`Invalid property ${property} row ${rowKey}`);
      if (typeof value !== "number" || !Number.isFinite(value)) errors.push(`Invalid numeric value row ${rowKey} ${property}`);
      if (source && source[property] === value) errors.push(`Redundant property row ${rowKey} ${property}`);
      if (QUANTITY_PROPERTIES.has(property) && !Number.isInteger(value)) errors.push(`Noninteger quantity row ${rowKey}`);
      if (value < 0) errors.push(`Negative value row ${rowKey} ${property}`);
    }
    if (!source) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) errors.push(`Unknown item ${source.StaticItemId} row ${rowKey}`);
    else {
      if (itemRecord.data.bLegalInGame === false) errors.push(`Illegal item ${source.StaticItemId} row ${rowKey}`);
      if (isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)
          && (patchRow.MinNum !== undefined || patchRow.MaxNum !== undefined)) {
        errors.push(`Single-copy quantity violation row ${rowKey} ${source.StaticItemId}`);
      }
    }
    const min = effectiveValue(source, patchRow, "MinNum");
    const max = effectiveValue(source, patchRow, "MaxNum");
    if (min > max) errors.push(`MinNum exceeds MaxNum row ${rowKey}`);
    if (patchRow.WeightInSlot !== undefined && patchRow.WeightInSlot < source.WeightInSlot
        && !intentionalReductionRows.has(rowKey)) {
      errors.push(`Unlisted weight reduction row ${rowKey}`);
    }
    if (source.WeightInSlot === 0) errors.push(`Disabled zero-weight row emitted ${rowKey}`);
    if (FIXED_TEST_ROWS.has(rowNumber)) errors.push(`Fixed/test row emitted ${rowKey}`);
  }
  for (const rowNumber of [481, 497, 515, 517, 518]) {
    if (patch[String(rowNumber)]) errors.push(`Dormant disabled row ${rowNumber} remains patched`);
  }
  for (let rowNumber = 1118; rowNumber <= 1195; rowNumber += 1) {
    if (patch[String(rowNumber)]) errors.push(`Early Skill Fruit row ${rowNumber} is not vanilla`);
  }
  if (patch["8608"]) errors.push("Unresolved row 8608 is not vanilla");
  if (patch["3223"]) errors.push("FIshing_Test row 3223 is patched");
  for (const rowKey of intentionalReductionRows) {
    const source = sourceRows[rowKey];
    const patchRow = patch[rowKey];
    if (!source || !patchRow || patchRow.WeightInSlot === undefined
        || patchRow.WeightInSlot >= source.WeightInSlot) {
      errors.push(`Configured intentional weight reduction row ${rowKey} is not reduced`);
    }
  }
  if (errors.length) fail(`${name} validation failed:\n${errors.slice(0, 30).join("\n")}${errors.length > 30 ? `\n...${errors.length - 30} more` : ""}`);
  return {
    validJsonObject: true,
    oneTopLevelTable: true,
    sourceRowsExist: true,
    propertyNamesValid: true,
    numericTypesValid: true,
    noNaNOrInfinity: true,
    noRedundantProperties: true,
    noNegativeValues: true,
    minNotGreaterThanMax: true,
    disabledRowsVanilla: true,
    intentionalWeightReductionsOnly: true,
    singleCopyProtected: true,
    fixedAndTestRowsExcluded: true,
    changedPropertyCount
  };
}

function compareSharedCore(sharedPatch, fishingPatch, expeditionPatch, sources) {
  for (const [rowKey, sharedProperties] of Object.entries(sharedPatch)) {
    if (JSON.stringify(fishingPatch[rowKey]) !== JSON.stringify(sharedProperties)) {
      fail(`Fishing shared-core mismatch on row ${rowKey}.`);
    }
    if (JSON.stringify(expeditionPatch[rowKey]) !== JSON.stringify(sharedProperties)) {
      fail(`Expedition shared-core mismatch on row ${rowKey}.`);
    }
  }
  for (const [rowKey, row] of Object.entries(sources.itemLottery)) {
    const system = classifySystem(Number(rowKey), row);
    if (system === "fishing" || system === "fishpond") {
      if (sharedPatch[rowKey] || expeditionPatch[rowKey]) fail(`Fishing-only row leaked outside Fishing Edition: ${rowKey}`);
    }
    if (system === "expedition") {
      if (sharedPatch[rowKey] || fishingPatch[rowKey]) fail(`Expedition-only row leaked outside Expedition Edition: ${rowKey}`);
    }
  }
  return {
    passed: true,
    sharedRowCount: Object.keys(sharedPatch).length,
    fishingOnlySystems: ["fishing", "fishpond"],
    expeditionOnlySystems: ["expedition"]
  };
}

function validateSpecialRules(shared, fishing, expedition, rules, sources) {
  const baitMissing = rules.sharedCore.worldLootBaitRows.filter((row) => !shared.patch[String(row)]);
  if (baitMissing.length) fail(`Shared Core bait rows did not produce changes: ${baitMissing.join(", ")}`);
  const miniRows = Object.keys(shared.patch).filter((rowKey) => sources.itemLottery[rowKey].FieldName === "Oilrig_Mini_02");
  if (miniRows.length !== rules.sharedCore.provisionalOilRigModifiedRowsExpected) {
    fail(`Oilrig_Mini_02 emits ${miniRows.length} rows, expected 54.`);
  }
  for (const rowNumber of expedition.eligibleRows) {
    const source = sources.itemLottery[String(rowNumber)];
    const patchRow = expedition.patch[String(rowNumber)];
    if (!patchRow || patchRow.MinNum !== source.MinNum * 2 || patchRow.MaxNum !== source.MaxNum * 2) {
      fail(`Expedition 2x validation failed on row ${rowNumber}.`);
    }
    if (patchRow.WeightInSlot !== undefined) fail(`Expedition weight changed on row ${rowNumber}.`);
  }
  for (const rowNumber of rules.expedition.protectedOneCopyRows) {
    const source = sources.itemLottery[String(rowNumber)];
    if (source.StaticItemId !== "AffectionFruit_01" || source.MinNum !== 1 || source.MaxNum !== 1) {
      fail(`Kinship Peach source validation failed on row ${rowNumber}.`);
    }
    if (expedition.patch[String(rowNumber)]) fail(`Protected Kinship Peach row ${rowNumber} was emitted.`);
  }
  const row2157 = sources.itemLottery["2157"];
  if (row2157.MinNum !== 1 || row2157.MaxNum !== 3 || expedition.patch["2157"]) {
    fail("Expedition row 2157 was not preserved at vanilla 1-3.");
  }
  return {
    dormantRowsAbsent: true,
    earlySkillFruitRowsVanilla: true,
    unresolved8608Vanilla: true,
    sharedBaitRowsChanged: rules.sharedCore.worldLootBaitRows.length,
    provisionalOilRigRowsPreserved: miniRows.length,
    expeditionEligibleRowsExactlyDoubled: expedition.eligibleRows.length,
    kinshipPeachOneCopyRowsPreserved: rules.expedition.protectedOneCopyRows.length,
    kinshipPeachRow2157PreservedAtOneToThree: true,
    expeditionWeightsVanilla: true
  };
}

function getEditionMetrics(patch, sources, itemLookup, rules, reasons, includedSystems) {
  const propertyCounts = {WeightInSlot: 0, MinNum: 0, MaxNum: 0};
  let weightOnlyRows = 0;
  let quantityOnlyRows = 0;
  let weightAndQuantityRows = 0;
  const uniqueItems = new Set();
  const uniquePools = new Set();
  const systemCounts = {};
  const minMultipliers = [];
  const maxMultipliers = [];
  const changes = [];
  for (const [rowKey, patchRow] of Object.entries(patch)) {
    const source = sources.itemLottery[rowKey];
    for (const property of Object.keys(patchRow)) propertyCounts[property] += 1;
    const hasWeight = patchRow.WeightInSlot !== undefined;
    const hasQuantity = patchRow.MinNum !== undefined || patchRow.MaxNum !== undefined;
    if (hasWeight && hasQuantity) weightAndQuantityRows += 1;
    else if (hasWeight) weightOnlyRows += 1;
    else if (hasQuantity) quantityOnlyRows += 1;
    uniqueItems.add(source.StaticItemId.toLowerCase());
    uniquePools.add(`${source.FieldName}|${source.SlotNo}`);
    const system = classifySystem(Number(rowKey), source);
    systemCounts[system] = (systemCounts[system] || 0) + 1;
    const modMin = effectiveValue(source, patchRow, "MinNum");
    const modMax = effectiveValue(source, patchRow, "MaxNum");
    if (patchRow.MinNum !== undefined && source.MinNum > 0) minMultipliers.push(modMin / source.MinNum);
    if (patchRow.MaxNum !== undefined && source.MaxNum > 0) maxMultipliers.push(modMax / source.MaxNum);
    changes.push({
      row: Number(rowKey),
      staticItemId: source.StaticItemId,
      fieldName: source.FieldName,
      vanillaMin: source.MinNum,
      modMin,
      vanillaMax: source.MaxNum,
      modMax,
      absoluteMaxIncrease: modMax - source.MaxNum,
      maxMultiplier: source.MaxNum > 0 ? modMax / source.MaxNum : 1
    });
  }
  let singleCopyProtectionCount = 0;
  let disabledRowProtectionCount = 0;
  for (const [rowKey, source] of Object.entries(sources.itemLottery)) {
    const system = classifySystem(Number(rowKey), source);
    if (!includedSystems.includes(system)) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (itemRecord && isSingleCopy(source.StaticItemId, itemRecord.data, rules, source)) singleCopyProtectionCount += 1;
    if (source.WeightInSlot === 0) disabledRowProtectionCount += 1;
  }
  return {
    patchedRows: Object.keys(patch).length,
    changedPropertyCount: Object.values(propertyCounts).reduce((sum, count) => sum + count, 0),
    changedProperties: propertyCounts,
    weightOnlyRows,
    quantityOnlyRows,
    weightAndQuantityRows,
    uniqueItems: uniqueItems.size,
    uniquePools: uniquePools.size,
    systemSpecificPatchedRows: systemCounts,
    singleCopyProtectionCount,
    disabledRowProtectionCount,
    quantityMultipliers: {
      averageMin: roundNumber(average(minMultipliers), 6),
      medianMin: roundNumber(median(minMultipliers), 6),
      averageMax: roundNumber(average(maxMultipliers), 6),
      medianMax: roundNumber(median(maxMultipliers), 6)
    },
    largestQuantityChanges: changes
      .sort((a, b) => b.absoluteMaxIncrease - a.absoluteMaxIncrease || a.row - b.row)
      .slice(0, 20)
  };
}

function changedRowsTsv(patch, reasons, sources, itemLookup) {
  const headers = [
    "Numeric row", "FieldName", "SlotNo", "StaticItemId", "Item category", "Item rarity",
    "System", "Region", "Vanilla WeightInSlot", "Mod WeightInSlot",
    "Vanilla MinNum", "Mod MinNum", "Vanilla MaxNum", "Mod MaxNum",
    "Change reason", "Edition source"
  ];
  const lines = [headers.join("\t")];
  for (const rowKey of Object.keys(patch).sort((a, b) => Number(a) - Number(b))) {
    const source = sources.itemLottery[rowKey];
    const patchRow = patch[rowKey];
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    const reason = reasons.get(rowKey);
    const values = [
      rowKey,
      source.FieldName,
      source.SlotNo,
      source.StaticItemId,
      itemCategory(itemRecord.data),
      itemRecord.data.Rarity,
      classifySystem(Number(rowKey), source),
      classifyRegion(source.FieldName),
      source.WeightInSlot,
      effectiveValue(source, patchRow, "WeightInSlot"),
      source.MinNum,
      effectiveValue(source, patchRow, "MinNum"),
      source.MaxNum,
      effectiveValue(source, patchRow, "MaxNum"),
      reason.reason,
      reason.editionSource
    ].map((value) => String(value).replace(/\t|\r?\n/g, " "));
    lines.push(values.join("\t"));
  }
  return `${lines.join("\n")}\n`;
}

function createReadme(editionKey, metrics, routing) {
  const commonIncluded = [
    "regional chests", "dungeon rewards", "Oil Rig ordinary and goal-crate rewards",
    "supply drops", "treasure maps", "elemental treasures", "enemy camps",
    "seabases", "junk piles", "ground drops and pickups", "Pal Souls",
    "Skill Fruit Trees", "salvage", "Ancient Relic Recycler rewards",
    "World Tree loot", "captured Pal cage rewards", "King Whale rewards"
  ];
  const names = {
    main: "Main World Loot Edition",
    fishing: "Fishing Edition",
    expedition: "Expedition Edition"
  };
  const folderNames = {
    main: "CompleteProgressiveWorldLootOverhaul_Main",
    fishing: "CompleteProgressiveWorldLootOverhaul_Fishing",
    expedition: "CompleteProgressiveWorldLootOverhaul_Expedition"
  };
  const extraIncluded = editionKey === "fishing"
    ? ["active fishing reward pools", "passive fishpond reward pools"]
    : editionKey === "expedition"
      ? ["all verified expedition reward pools"]
      : [];
  const excluded = editionKey === "fishing"
    ? ["expeditions", "ranch production", "character-produced item systems", "fixed/test/tutorial rows"]
    : editionKey === "expedition"
      ? ["fishing", "fishponds", "ranch production", "character-produced item systems", "fixed/test/tutorial rows"]
      : ["fishing", "fishponds", "expeditions", "ranch production", "character-produced item systems", "fixed/test/tutorial rows"];
  const editionNotes = editionKey === "fishing"
    ? `FISHING BALANCE\nFishing reward pools are selected by the fishing spot's GainItemLotteryName. Bait does not select the reward table. Quantities therefore scale by verified spot region and aggregate spot difficulty. Fishpond rewards use a more conservative passive-acquisition rule. Fishing and fishpond weights remain vanilla.\n`
    : editionKey === "expedition"
      ? "EXPEDITION BALANCE\nExactly 271 eligible stackable expedition entries receive 2x vanilla MinNum and MaxNum. Expedition weights remain vanilla. Seven Kinship Peach rows remain 1-1, and row 2157 remains vanilla 1-3. Main world loot is not multiplied twice.\n"
      : "";
  return `Complete Progressive World Loot Overhaul - ${names[editionKey]}\n\n`
    + `INSTALLATION\n1. Install UE4SS and PalSchema.\n2. Copy ${folderNames[editionKey]} into:\n`
    + "   Palworld\\Pal\\Binaries\\Win64\\ue4ss\\Mods\\PalSchema\\mods\n"
    + "3. Install only ONE edition. Do not install multiple editions together.\n"
    + "4. Fully restart Palworld.\n\n"
    + `INCLUDED\n${[...commonIncluded, ...extraIncluded].join(", ")}.\n\n`
    + `EXCLUDED\n${excluded.join(", ")}.\n\n`
    + editionNotes + "\n"
    + "TECHNICAL SCOPE\nChanges only WeightInSlot, MinNum, and MaxNum where applicable. "
    + "Does not change FieldName, SlotNo, StaticItemId, NumUnit, TreasureBoxGrade, BonusExpRate, pool structure, fishing mechanics, or expedition mechanics. "
    + "Adds no items and no rows. Schematics, equipment, accessories, and other protected single-copy rewards remain one copy.\n\n"
    + "KNOWN UNRESOLVED DATA\nOilrig_Mini_02 remains provisionally included as Oil Rig loot, but its exact TypeB hacking-goal mapping is not confirmed. "
    + "DT_ItemLotteryDataTable row 8608 (WorldTree_Drop_HolyWater) remains completely vanilla because no active consumer was proven.\n\n"
    + `PATCHED ROWS\n${metrics.patchedRows}\n`;
}

function buildReport({
  editionName, editionKey, metrics, sources, inputHashes, routing, sharedComparison,
  validation, specialValidation, probabilityCorrections, fishingDetails, expeditionDetails
}) {
  return {
    mod: "Complete Progressive World Loot Overhaul",
    edition: editionName,
    editionKey,
    generationTimestampUtc: new Date().toISOString(),
    generatorVersion: GENERATOR_VERSION,
    inputSources: inputHashes,
    currentSourceRowCount: Object.keys(sources.itemLottery).length,
    ...metrics,
    systemsIncluded: editionKey === "fishing"
      ? ["Shared Core", "fishing", "fishpond"]
      : editionKey === "expedition"
        ? ["Shared Core", "expedition"]
        : ["Shared Core"],
    systemsExcluded: editionKey === "fishing"
      ? ["expedition", "production", "fixed_test"]
      : editionKey === "expedition"
        ? ["fishing", "fishpond", "production", "fixed_test"]
        : ["fishing", "fishpond", "expedition", "production", "fixed_test"],
    unresolvedRowsLeftVanilla: [
      {
        row: 8608,
        fieldName: "WorldTree_Drop_HolyWater",
        status: "Active consumer unresolved; completely vanilla"
      }
    ],
    earlySkillFruitException: {
      rows: "1118-1195",
      status: "Explicitly vanilla"
    },
    provisionalOilRig: {
      fieldName: "Oilrig_Mini_02",
      modifiedRows: 54,
      status: "Preserved as provisional Oil Rig loot; not described as confirmed TypeB hacking-goal pool"
    },
    intentionalProbabilityReductionRows: readJson(RULES_PATH).probability.intentionalReductionRows,
    probabilityRegressionCorrections: {
      count: probabilityCorrections.length,
      rows: probabilityCorrections
    },
    fishingRouting: routing,
    fishingDetails: fishingDetails || null,
    expeditionDetails: expeditionDetails || null,
    validationResults: validation,
    specialRuleValidation: specialValidation,
    sharedCoreComparison: sharedComparison
  };
}

function ensureDirectory(directory) {
  fs.mkdirSync(directory, {recursive: true});
}

function writeEdition(root, patch, report, tsv, readme) {
  ensureDirectory(path.join(root, "raw"));
  fs.writeFileSync(path.join(root, "raw", "world_loot_overhaul.json"), stableJson({DT_ItemLotteryDataTable: sortNumericObject(patch)}), "utf8");
  fs.writeFileSync(path.join(root, "Build Report.json"), stableJson(report), "utf8");
  fs.writeFileSync(path.join(root, "Changed Rows.tsv"), tsv, "utf8");
  fs.writeFileSync(path.join(root, "README.txt"), readme, "utf8");
}

function crc32(buffer) {
  let crc = 0xFFFFFFFF;
  for (const byte of buffer) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit += 1) crc = (crc >>> 1) ^ ((crc & 1) ? 0xEDB88320 : 0);
  }
  return (crc ^ 0xFFFFFFFF) >>> 0;
}

function dosTimestamp(date) {
  const year = Math.max(1980, date.getUTCFullYear());
  return {
    time: (date.getUTCHours() << 11) | (date.getUTCMinutes() << 5) | Math.floor(date.getUTCSeconds() / 2),
    date: ((year - 1980) << 9) | ((date.getUTCMonth() + 1) << 5) | date.getUTCDate()
  };
}

function createZip(zipPath, entries) {
  const localParts = [];
  const centralParts = [];
  let offset = 0;
  const stamp = dosTimestamp(new Date("2026-01-01T00:00:00.000Z"));
  for (const entry of entries) {
    const name = Buffer.from(entry.name.replace(/\\/g, "/"), "utf8");
    const data = Buffer.isBuffer(entry.data) ? entry.data : Buffer.from(entry.data, "utf8");
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034B50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt16LE(stamp.time, 10);
    local.writeUInt16LE(stamp.date, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(name.length, 26);
    local.writeUInt16LE(0, 28);
    localParts.push(local, name, data);

    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014B50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(stamp.time, 12);
    central.writeUInt16LE(stamp.date, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(name.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(offset, 42);
    centralParts.push(central, name);
    offset += local.length + name.length + data.length;
  }
  const centralDirectory = Buffer.concat(centralParts);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054B50, 0);
  end.writeUInt16LE(0, 4);
  end.writeUInt16LE(0, 6);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(centralDirectory.length, 12);
  end.writeUInt32LE(offset, 16);
  end.writeUInt16LE(0, 20);
  ensureDirectory(path.dirname(zipPath));
  fs.writeFileSync(zipPath, Buffer.concat([...localParts, centralDirectory, end]));
}

function listZipEntries(zipPath) {
  const data = fs.readFileSync(zipPath);
  const names = [];
  for (let offset = 0; offset <= data.length - 46;) {
    const signature = data.readUInt32LE(offset);
    if (signature === 0x02014B50) {
      const nameLength = data.readUInt16LE(offset + 28);
      const extraLength = data.readUInt16LE(offset + 30);
      const commentLength = data.readUInt16LE(offset + 32);
      names.push(data.subarray(offset + 46, offset + 46 + nameLength).toString("utf8"));
      offset += 46 + nameLength + extraLength + commentLength;
    } else {
      offset += 1;
    }
  }
  return names;
}

function packageEditions(mainReadme, fishingReadme, expeditionReadme) {
  ensureDirectory(BUILDS_ROOT);
  const packages = [
    {
      name: "CompleteProgressiveWorldLootOverhaul_Main.zip",
      folder: "CompleteProgressiveWorldLootOverhaul_Main",
      jsonPath: MAIN_JSON,
      readme: mainReadme
    },
    {
      name: "CompleteProgressiveWorldLootOverhaul_Fishing.zip",
      folder: "CompleteProgressiveWorldLootOverhaul_Fishing",
      jsonPath: path.join(FISHING_ROOT, "raw", "world_loot_overhaul.json"),
      readme: fishingReadme
    },
    {
      name: "CompleteProgressiveWorldLootOverhaul_Expedition.zip",
      folder: "CompleteProgressiveWorldLootOverhaul_Expedition",
      jsonPath: path.join(EXPEDITION_ROOT, "raw", "world_loot_overhaul.json"),
      readme: expeditionReadme
    }
  ];
  const results = [];
  for (const pkg of packages) {
    const zipPath = path.join(BUILDS_ROOT, pkg.name);
    createZip(zipPath, [
      {name: `${pkg.folder}/raw/world_loot_overhaul.json`, data: fs.readFileSync(pkg.jsonPath)},
      {name: `${pkg.folder}/README.txt`, data: pkg.readme}
    ]);
    const entries = listZipEntries(zipPath);
    const expected = [
      `${pkg.folder}/raw/world_loot_overhaul.json`,
      `${pkg.folder}/README.txt`
    ];
    if (JSON.stringify(entries.sort()) !== JSON.stringify(expected.sort())) {
      fail(`ZIP structure validation failed for ${pkg.name}: ${entries.join(", ")}`);
    }
    results.push({
      path: zipPath,
      entries,
      bytes: fs.statSync(zipPath).size,
      sha256: sha256File(zipPath)
    });
  }
  return results;
}

function legacyMain() {
  if (process.argv.includes("--initialize-rules")) {
    initializeRules();
    return;
  }
  const rules = readJson(RULES_PATH);
  if (!rules.initialized || !rules.baselineSharedOverrides) {
    fail("loot_rules.json is not initialized. Run with --initialize-rules first.");
  }
  if (rules.generatorVersion !== GENERATOR_VERSION) {
    fail(`Rules generator version ${rules.generatorVersion} does not match generator ${GENERATOR_VERSION}.`);
  }
  const sources = loadSources();
  const classificationCounts = validateCurrentClassification(sources.itemLottery);
  const itemLookup = buildItemLookup(sources.itemData);
  const routing = validateRouting(sources, sources.itemLottery);
  const shared = applySharedCorrections(rules, sources, itemLookup);
  const fishing = applyFishingExtension(shared, rules, sources, itemLookup);
  const expedition = applyExpeditionExtension(shared, rules, sources);

  const sharedComparison = compareSharedCore(shared.patch, fishing.patch, expedition.patch, sources);
  const mainValidation = validatePatch("Main Edition", shared.patch, shared.reasons, rules, sources, itemLookup);
  const fishingValidation = validatePatch("Fishing Edition", fishing.patch, fishing.reasons, rules, sources, itemLookup);
  const expeditionValidation = validatePatch("Expedition Edition", expedition.patch, expedition.reasons, rules, sources, itemLookup);
  const specialValidation = validateSpecialRules(shared, fishing, expedition, rules, sources);

  const mainSystems = Object.keys(EXPECTED_SYSTEM_COUNTS).filter(
    (system) => !["fixed_test", "production", "expedition", "fishing", "fishpond"].includes(system)
  );
  const mainMetrics = getEditionMetrics(shared.patch, sources, itemLookup, rules, shared.reasons, mainSystems);
  const fishingMetrics = getEditionMetrics(
    fishing.patch, sources, itemLookup, rules, fishing.reasons, [...mainSystems, "fishing", "fishpond"]
  );
  const expeditionMetrics = getEditionMetrics(
    expedition.patch, sources, itemLookup, rules, expedition.reasons, [...mainSystems, "expedition"]
  );

  const inputHashes = {};
  for (const [name, sourcePath] of Object.entries(PATHS)) {
    inputHashes[name] = {path: sourcePath, sha256: sha256File(sourcePath)};
  }
  inputHashes.generator = {path: GENERATOR_PATH, sha256: sha256File(GENERATOR_PATH)};
  inputHashes.rules = {path: RULES_PATH, sha256: sha256File(RULES_PATH)};

  const routeDetail = {
    verdict: "B - fishing spot selects the reward pool",
    explanation: "DT_PalFishingSpotLotteryDataTable.GainItemLotteryName directly names DT_ItemLotteryDataTable FieldName. DT_FishingBaitItem has no lottery-name field. Bait modifiers can alter search, catch, or additional-drop behavior but do not select the reward table.",
    exactEvidenceFiles: [
      PATHS.fishingSpots, PATHS.fishingSpotNames, PATHS.fishShadows,
      PATHS.fishingBait, PATHS.fishPond, PATHS.fishPondNames
    ],
    branchUsed: rules.fishing.routingBranch,
    baitTierOrdering: {
      usedForRewardScaling: false,
      sourceRowOrder: Object.keys(sources.fishingBait),
      note: "No explicit bait-tier rank or reward-pool selector exists; bait ordering is not used by the spot-controlled branch."
    },
    regionOrdering: rules.fishing.regionOrder,
    spotDifficultyLogic: {
      basis: "Weight-averaged current Difficulty for every GainItemLotteryName route",
      bands: rules.fishing.difficultyBands
    }
  };
  const fishingDetails = {
    routing: routeDetail,
    candidateFishingRows: classificationCounts.fishing,
    candidateFishpondRows: classificationCounts.fishpond,
    fishingRowsChanged: fishing.extensionRows.fishing,
    fishpondRowsChanged: fishing.extensionRows.fishpond,
    singleCopyRowsProtected: fishing.protectedRows.length,
    disabledRowsPreserved: fishing.disabledRows.length,
    rowsLeftVanilla: fishing.vanillaRows.length,
    cappedRows: fishing.cappedRows,
    unresolvedRoutingCases: []
  };
  const expeditionDetails = {
    totalRows: classificationCounts.expedition,
    eligibleRowsExactlyDoubled: expedition.eligibleRows.length,
    eligibleRanges: rules.expedition.eligibleRanges,
    kinshipPeachOneCopyRows: rules.expedition.protectedOneCopyRows,
    kinshipPeachVanillaOneToThreeRows: rules.expedition.protectedVanillaRangeRows,
    allWeightsVanilla: true
  };

  const mainReport = buildReport({
    editionName: "Main World Loot Edition",
    editionKey: "main",
    metrics: mainMetrics,
    sources,
    inputHashes,
    routing: routeDetail,
    sharedComparison,
    validation: mainValidation,
    specialValidation,
    probabilityCorrections: shared.probabilityCorrections
  });
  const fishingReport = buildReport({
    editionName: "Fishing Edition",
    editionKey: "fishing",
    metrics: fishingMetrics,
    sources,
    inputHashes,
    routing: routeDetail,
    sharedComparison,
    validation: fishingValidation,
    specialValidation,
    probabilityCorrections: shared.probabilityCorrections,
    fishingDetails
  });
  const expeditionReport = buildReport({
    editionName: "Expedition Edition",
    editionKey: "expedition",
    metrics: expeditionMetrics,
    sources,
    inputHashes,
    routing: routeDetail,
    sharedComparison,
    validation: expeditionValidation,
    specialValidation,
    probabilityCorrections: shared.probabilityCorrections,
    expeditionDetails
  });

  const mainReadme = createReadme("main", mainMetrics, routeDetail);
  const fishingReadme = createReadme("fishing", fishingMetrics, routeDetail);
  const expeditionReadme = createReadme("expedition", expeditionMetrics, routeDetail);
  writeEdition(
    PROJECT_ROOT,
    shared.patch,
    mainReport,
    changedRowsTsv(shared.patch, shared.reasons, sources, itemLookup),
    mainReadme
  );
  writeEdition(
    FISHING_ROOT,
    fishing.patch,
    fishingReport,
    changedRowsTsv(fishing.patch, fishing.reasons, sources, itemLookup),
    fishingReadme
  );
  writeEdition(
    EXPEDITION_ROOT,
    expedition.patch,
    expeditionReport,
    changedRowsTsv(expedition.patch, expedition.reasons, sources, itemLookup),
    expeditionReadme
  );
  const packages = packageEditions(mainReadme, fishingReadme, expeditionReadme);
  console.log(stableJson({
    generatorVersion: GENERATOR_VERSION,
    classificationCounts,
    routing: routeDetail.verdict,
    patchedRows: {
      main: mainMetrics.patchedRows,
      fishing: fishingMetrics.patchedRows,
      expedition: expeditionMetrics.patchedRows
    },
    sharedRows: sharedComparison.sharedRowCount,
    fishingExtensionRows: fishing.extensionRows,
    expeditionExtensionRows: expedition.eligibleRows.length,
    probabilityCorrections: shared.probabilityCorrections.length,
    packages
  }));
}

function activeRegion(fieldName) {
  const field = String(fieldName).toLowerCase();
  if (field.includes("worldtree")) return "WorldTree";
  if (field.includes("yakushima")) return "Yakushima";
  if (field.includes("darkisland") || field.includes("yamijima") || field.includes("viking")) return "DarkIsland";
  if (field.includes("skyisland") || field.includes("skyland")) return "SkyIsland";
  if (field.includes("sakurajima") || field.includes("sakura")) return "Sakurajima";
  if (field.includes("volcano")) return "Volcano";
  if (field.includes("desert") || field.includes("dessert")) return "Desert";
  if (field.includes("snow")) return "Snow";
  if (field.includes("forest")) return "Forest";
  if (field.includes("grass")) return "Grass";
  return "Nonregional";
}

function loadActiveSources() {
  const legacy = loadSources();
  return {
    ...legacy,
    itemNames: findRows(readJson(PATHS.itemNames)),
    dungeonItemLottery: findRows(readJson(PATHS.dungeonItemLottery)),
    dungeonRewardSpawnerLottery: findRows(readJson(PATHS.dungeonRewardSpawnerLottery)),
    dungeonLevel: findRows(readJson(PATHS.dungeonLevel)),
    dungeonSpawnArea: findRows(readJson(PATHS.dungeonSpawnArea))
  };
}

function assetPathToExportJson(assetPath) {
  const packagePath = String(assetPath).split(".")[0].replace(/^\/Game\//, "Pal/Content/");
  return path.join(REFERENCE_ROOT, `${packagePath}.json`);
}

function objectPathToExportJson(objectPath) {
  const packagePath = String(objectPath).split(".")[0].replace(/^\/Game\//, "Pal/Content/");
  return path.join(REFERENCE_ROOT, `${packagePath}.json`);
}

function resolveBlueprintFieldLotteryName(filePath, visited = new Set()) {
  const resolvedPath = path.normalize(filePath);
  if (visited.has(resolvedPath) || !fs.existsSync(resolvedPath)) return null;
  visited.add(resolvedPath);
  const exports = readJson(resolvedPath);
  const cdo = exports.find((entry) => String(entry.Flags || "").includes("RF_ClassDefaultObject"));
  const own = cdo && cdo.Properties && cdo.Properties.FieldLotteryName;
  if (own) return own.Key === undefined ? own : own.Key;
  const templatePath = cdo && cdo.Template && cdo.Template.ObjectPath;
  if (templatePath) {
    const inherited = resolveBlueprintFieldLotteryName(objectPathToExportJson(templatePath), visited);
    if (inherited) return inherited;
  }
  const generatedClass = exports.find((entry) => entry.Type === "BlueprintGeneratedClass");
  const superPath = generatedClass
    && ((generatedClass.Super && generatedClass.Super.ObjectPath)
      || (generatedClass.SuperStruct && generatedClass.SuperStruct.ObjectPath));
  if (superPath && !String(superPath).startsWith("/Script/")) {
    return resolveBlueprintFieldLotteryName(objectPathToExportJson(superPath), visited);
  }
  return null;
}

function rowsForFields(fieldNames, sourceRows) {
  const normalized = new Set([...fieldNames].map((name) => String(name).toLowerCase()));
  return new Set(
    Object.entries(sourceRows)
      .filter(([, row]) => normalized.has(String(row.FieldName).toLowerCase()))
      .map(([rowKey]) => Number(rowKey))
  );
}

function auditDungeonRouting(sources, rules) {
  const activeAreas = new Set(
    Object.values(sources.dungeonLevel)
      .map((row) => row.SpawnAreaId)
      .filter((area) => area !== "TestDebug01")
  );
  const normalFields = new Set();
  const specialFields = new Set();
  const inactiveItemRoutes = [];
  for (const [rowKey, row] of Object.entries(sources.dungeonItemLottery)) {
    if (!activeAreas.has(row.SpawnAreaId)) {
      inactiveItemRoutes.push({
        row: Number(rowKey),
        spawnAreaId: row.SpawnAreaId,
        type: row.Type,
        itemFieldLotteryName: row.ItemFieldLotteryName
      });
      continue;
    }
    const target = String(row.Type).endsWith("Special") ? specialFields : normalFields;
    target.add(row.ItemFieldLotteryName);
  }

  const completionFields = new Set();
  const endFields = new Set();
  const resolvedTreasureSpawnerRows = [];
  const unresolvedTreasureRoutes = [];
  for (const [rowName, row] of Object.entries(sources.dungeonRewardSpawnerLottery)) {
    if (!activeAreas.has(row.SpawnAreaId)) continue;
    if (row.SpawnerContentType !== "EPalDungeonRewardSpawnerContentType::MapObjectSpawner") continue;
    if (!/Treasure/i.test(row.LotteryValue)) continue;
    const assetPath = row.LotteryValueBlueprintSoftClass && row.LotteryValueBlueprintSoftClass.AssetPathName;
    const fieldName = resolveBlueprintFieldLotteryName(assetPathToExportJson(assetPath));
    if (!fieldName) {
      unresolvedTreasureRoutes.push({
        rowName,
        spawnAreaId: row.SpawnAreaId,
        rewardSpawnerType: row.RewardSpawnerType,
        lotteryValue: row.LotteryValue,
        assetPath
      });
      continue;
    }
    const hardEnd = String(row.RewardSpawnerType).endsWith("Hard03");
    (hardEnd ? endFields : completionFields).add(fieldName);
    resolvedTreasureSpawnerRows.push({
      rowName,
      spawnAreaId: row.SpawnAreaId,
      rewardSpawnerType: row.RewardSpawnerType,
      lotteryValue: row.LotteryValue,
      fieldName,
      routeClass: hardEnd ? "dungeon_end" : "dungeon_completion"
    });
  }

  const fieldDefinitions = new Set(Object.keys(sources.fieldLottery).map((name) => name.toLowerCase()));
  const itemPoolDefinitions = new Set(
    Object.values(sources.itemLottery).map((row) => String(row.FieldName).toLowerCase())
  );
  const allFields = new Set([...normalFields, ...specialFields, ...completionFields, ...endFields]);
  const missingFieldDefinitions = [...allFields].filter((name) => !fieldDefinitions.has(name.toLowerCase()));
  const missingItemPools = [...allFields].filter((name) => !itemPoolDefinitions.has(name.toLowerCase()));
  if (unresolvedTreasureRoutes.length || missingFieldDefinitions.length || missingItemPools.length) {
    fail(`Active dungeon routing is unresolved: ${stableJson({
      unresolvedTreasureRoutes,
      missingFieldDefinitions,
      missingItemPools
    })}`);
  }

  const rowSets = {
    normal: rowsForFields(normalFields, sources.itemLottery),
    special: rowsForFields(specialFields, sources.itemLottery),
    completion: rowsForFields(completionFields, sources.itemLottery),
    end: rowsForFields(endFields, sources.itemLottery)
  };
  const unionRows = new Set([...rowSets.normal, ...rowSets.special, ...rowSets.completion, ...rowSets.end]);
  const expected = rules.activeMain.dungeon;
  const checks = [
    [activeAreas.size, expected.activeLevelAreasExpected, "active level areas"],
    [normalFields.size, expected.activeNormalPoolCountExpected, "normal pools"],
    [specialFields.size, expected.activeSpecialPoolCountExpected, "special pools"],
    [completionFields.size, expected.activeCompletionPoolCountExpected, "completion pools"],
    [endFields.size, expected.activeEndPoolCountExpected, "end pools"],
    [allFields.size, expected.activeUnionPoolCountExpected, "union pools"],
    [unionRows.size, expected.activeUnionRowCountExpected, "union item rows"]
  ];
  for (const [actual, reviewed, label] of checks) {
    if (actual !== reviewed) fail(`Dungeon audit found ${actual} ${label}; reviewed expectation is ${reviewed}.`);
  }
  const inactiveNumbers = inactiveItemRoutes.map((entry) => entry.row).sort((a, b) => a - b);
  if (JSON.stringify(inactiveNumbers) !== JSON.stringify(expected.inactiveItemRouteRows)) {
    fail(`Inactive dungeon item routes changed: ${inactiveNumbers.join(", ")}.`);
  }

  const tagsByRow = new Map();
  for (const [tag, rowSet] of Object.entries(rowSets)) {
    for (const rowNumber of rowSet) {
      if (!tagsByRow.has(rowNumber)) tagsByRow.set(rowNumber, new Set());
      tagsByRow.get(rowNumber).add(tag);
    }
  }
  return {
    activeAreas: [...activeAreas].sort(),
    fields: {
      normal: [...normalFields].sort(),
      special: [...specialFields].sort(),
      completion: [...completionFields].sort(),
      end: [...endFields].sort(),
      union: [...allFields].sort()
    },
    rowSets,
    unionRows,
    tagsByRow,
    resolvedTreasureSpawnerRows,
    inactiveItemRoutes,
    missingActivePools: [],
    testOrInactivePools: inactiveItemRoutes,
    additionalPalSchemaTableRequired: false,
    routingTableFields: {
      dungeonItemLottery: ["SpawnAreaId", "Type", "ItemFieldLotteryName"],
      dungeonRewardSpawnerLottery: [
        "SpawnAreaId", "RewardSpawnerType", "Weight", "SpawnerContentType",
        "LotteryValue", "LotteryValueBlueprintClassName", "LotteryValueBlueprintSoftClass"
      ],
      dungeonLevel: ["SpawnAreaId", "WeightInSpawnArea", "LevelName", "BonusExpRate"]
    },
    fixedDungeonStatus: expected.fixedDungeonStatus,
    worldTreeStatus: expected.worldTreeStatus
  };
}

function isExplicitActiveVanilla(rowNumber, rules) {
  if (rules.activeMain.explicitVanillaRows.includes(rowNumber)) return true;
  return rowInRanges(rowNumber, rules.activeMain.explicitVanillaRanges);
}

function activeProtection(itemId, item, source, rules) {
  const maxStack = Number(item.MaxStackCount);
  const typeA = String(item.TypeA || "");
  const typeB = String(item.TypeB || "");
  const protectionRules = rules.activeMain.protectedRules;
  const stackableManual = maxStack > 1
    && (typeB === protectionRules.stackableManualTypeB || /(?:TechnologyBook|TrainingManual|Manual)/i.test(itemId));
  const stackableKey = maxStack > 1 && new RegExp(protectionRules.stackableKeyIdPattern, "i").test(itemId);
  if (stackableManual || stackableKey) {
    return {
      protected: false,
      stackableManual,
      stackableKey,
      status: "Stackable quantity-eligible",
      categories: []
    };
  }

  const categories = new Set();
  const schematic = typeA === protectionRules.schematicTypeA
    || typeB === protectionRules.schematicTypeB
    || /^Blueprint_/i.test(itemId);
  const skillFruit = typeB === protectionRules.skillFruitTypeB || /^SkillCard_/i.test(itemId);
  const weapon = maxStack === 1
    && (typeA === protectionRules.weaponTypeA || /Weapon/i.test(typeA));
  const armor = typeA === protectionRules.armorTypeA || /Armor/i.test(typeB);
  const shield = typeB === protectionRules.shieldTypeB;
  const accessory = typeA === protectionRules.accessoryTypeA || typeB === "EPalItemTypeB::Accessory";
  const pendant = /Pendant|Necklace/i.test(itemId);
  const ring = /^Accessory_(?:NormalResist|FireResist|AquaResist|ThunderResist|LeafResist|IceResist|EarthResist|DarkResist|DragonResist)/i.test(itemId);
  if (schematic) categories.add("schematic");
  if (weapon) categories.add("weapon");
  if (armor) categories.add("armor");
  if (shield) categories.add("shield");
  if (accessory) categories.add("accessory");
  if (pendant) categories.add("pendant");
  if (ring) categories.add("ring");
  if (skillFruit) categories.add("skill_fruit");
  const equipment = weapon || armor || shield || accessory || pendant || ring;
  if (equipment) {
    categories.add("equipment");
    categories.add("wearable");
  }
  const protectedReward = schematic || skillFruit || equipment || maxStack === 1;
  if (protectedReward && categories.size === 0) categories.add("other_unique");
  return {
    protected: protectedReward,
    stackableManual: false,
    stackableKey: false,
    status: protectedReward ? "Protected single-copy" : "Stackable quantity-eligible",
    categories: [...categories],
    sourceWasOneCopy: Number(source.MinNum) === 1 && Number(source.MaxNum) === 1
  };
}

function activeProgressionTier(row, system, dungeonTags) {
  const region = activeRegion(row.FieldName);
  if (system === "oil_rig" || system === "recycler" || system === "special_world_reward") return "endgame";
  if (row.FieldName === "KingWhale_Drop") return "endgame";
  if (["WorldTree", "Yakushima", "DarkIsland", "SkyIsland"].includes(region)) return "endgame";
  if (["Volcano", "Snow", "Sakurajima"].includes(region)) return "late";
  if (["supply_drop", "treasure_map", "salvage"].includes(system)) return "late";
  if (["Forest", "Desert"].includes(region)) return "mid";
  if (region === "Grass") return "early";
  if (dungeonTags && dungeonTags.has("end")) return "endgame";
  if (system === "ground_pickup" || system === "ground_drop" || system === "junk") return "early";
  return "mid";
}

function approvedMainWeights(rules, sources, itemLookup) {
  const legacyShared = applySharedCorrections(rules, sources, itemLookup);
  const weights = {};
  const included = new Set(rules.activeMain.includedSystems);
  for (const [rowKey, patchRow] of Object.entries(legacyShared.patch)) {
    const rowNumber = Number(rowKey);
    const source = sources.itemLottery[rowKey];
    if (patchRow.WeightInSlot === undefined) continue;
    if (!included.has(classifySystem(rowNumber, source))) continue;
    if (source.WeightInSlot === 0 || isExplicitActiveVanilla(rowNumber, rules)) continue;
    weights[rowKey] = patchRow.WeightInSlot;
  }
  return {
    weights,
    probabilityCorrections: legacyShared.probabilityCorrections
  };
}

function generateActiveEdition(editionKey, rules, sources, itemLookup, approvedWeights, dungeonAudit) {
  const included = new Set(rules.activeMain.includedSystems);
  const patch = {};
  const metadata = new Map();
  const eligibleRows = [];
  const protectedRows = [];
  const stackableManualRows = [];
  const stackableKeyRows = [];
  const supportedRows = [];

  for (const [rowKey, source] of Object.entries(sources.itemLottery)) {
    const rowNumber = Number(rowKey);
    const system = classifySystem(rowNumber, source);
    if (!included.has(system)) continue;
    supportedRows.push(rowNumber);
    if (isExplicitActiveVanilla(rowNumber, rules)) continue;
    if (source.WeightInSlot === 0) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) fail(`Active Main row ${rowNumber} has unknown item ${source.StaticItemId}.`);
    if (itemRecord.data.bLegalInGame === false) fail(`Active Main row ${rowNumber} uses illegal item ${source.StaticItemId}.`);
    const protection = activeProtection(source.StaticItemId, itemRecord.data, source, rules);
    const rowPatch = {};
    if (approvedWeights.weights[rowKey] !== undefined
        && approvedWeights.weights[rowKey] !== source.WeightInSlot) {
      rowPatch.WeightInSlot = approvedWeights.weights[rowKey];
    }

    let quantityReason = "";
    if (protection.protected) {
      protectedRows.push(rowNumber);
      if (source.MinNum !== 1) rowPatch.MinNum = 1;
      if (source.MaxNum !== 1) rowPatch.MaxNum = 1;
      quantityReason = "Forced to 1-1 by protected reward rule";
    } else if (Number(itemRecord.data.MaxStackCount) > 1 && source.MaxNum > 0) {
      eligibleRows.push(rowNumber);
      if (protection.stackableManual) stackableManualRows.push(rowNumber);
      if (protection.stackableKey) stackableKeyRows.push(rowNumber);
      let desiredMin;
      let desiredMax;
      if (editionKey === "3x" || editionKey === "5x") {
        const multiplier = editionKey === "3x" ? 3 : 5;
        desiredMin = source.MinNum * multiplier;
        desiredMax = source.MaxNum * multiplier;
        quantityReason = `Exact ${multiplier}x vanilla quantity`;
      } else {
        const tier = activeProgressionTier(source, system, dungeonAudit.tagsByRow.get(rowNumber));
        const tierRule = rules.activeMain.progressiveTiers[tier];
        const scarceReason = rules.activeMain.progressiveScarceItemExceptions[source.StaticItemId];
        const scarce = tier === "endgame" && Boolean(scarceReason);
        const maxMultiplier = scarce
          ? rules.activeMain.progressiveScarceMaxMultiplier
          : tierRule.maxMultiplier;
        desiredMin = Math.ceil(source.MinNum * tierRule.minMultiplier);
        desiredMax = Math.ceil(source.MaxNum * maxMultiplier);
        const cap = Math.floor(source.MaxNum * rules.activeMain.progressiveScarceMaxMultiplier);
        desiredMax = Math.min(desiredMax, Math.max(source.MaxNum, cap));
        desiredMin = Math.min(desiredMin, desiredMax);
        quantityReason = scarce
          ? `Progressive ${tier} quantity; explicit 2.25x scarce-material exception: ${scarceReason}`
          : `Progressive ${tier} quantity from vanilla`;
      }
      if (desiredMin < source.MinNum || desiredMax < source.MaxNum) {
        fail(`Edition ${editionKey} attempted to reduce stackable row ${rowNumber}.`);
      }
      if (desiredMin !== source.MinNum) rowPatch.MinNum = desiredMin;
      if (desiredMax !== source.MaxNum) rowPatch.MaxNum = desiredMax;
    }

    if (!Object.keys(rowPatch).length) continue;
    patch[rowKey] = rowPatch;
    const reasonParts = [];
    if (quantityReason) reasonParts.push(quantityReason);
    if (rowPatch.WeightInSlot !== undefined) reasonParts.push("Approved balanced Main probability");
    metadata.set(rowKey, {
      protection,
      edition: editionKey,
      reason: reasonParts.join("; ") || "Approved balanced Main probability",
      system,
      region: activeRegion(source.FieldName),
      dungeonTags: [...(dungeonAudit.tagsByRow.get(rowNumber) || [])]
    });
  }

  return {
    patch: sortNumericObject(patch),
    metadata,
    eligibleRows,
    protectedRows,
    stackableManualRows,
    stackableKeyRows,
    supportedRows
  };
}

function effectiveQuantity(source, patchRow, property) {
  return patchRow && patchRow[property] !== undefined ? patchRow[property] : source[property];
}

function validateApprovedProbabilities(patch, rules, sources) {
  const intentional = new Set(rules.probability.intentionalReductionRows.map(String));
  const pools = new Map();
  for (const [rowKey, source] of Object.entries(sources.itemLottery)) {
    const poolKey = `${source.FieldName}|${source.SlotNo}`;
    if (!pools.has(poolKey)) pools.set(poolKey, []);
    pools.get(poolKey).push(rowKey);
  }
  let checkedImprovedRows = 0;
  let intentionalReductions = 0;
  for (const rowKeys of pools.values()) {
    const vanillaTotal = rowKeys.reduce((sum, key) => sum + sources.itemLottery[key].WeightInSlot, 0);
    const modTotal = rowKeys.reduce(
      (sum, key) => sum + effectiveValue(sources.itemLottery[key], patch[key], "WeightInSlot"),
      0
    );
    if (vanillaTotal <= 0 || modTotal <= 0) continue;
    for (const rowKey of rowKeys) {
      const source = sources.itemLottery[rowKey];
      const patchRow = patch[rowKey];
      if (!patchRow || patchRow.WeightInSlot === undefined) continue;
      if (patchRow.WeightInSlot < source.WeightInSlot) {
        if (!intentional.has(rowKey)) fail(`Unlisted active Main weight reduction row ${rowKey}.`);
        intentionalReductions += 1;
      }
      const baseline = rules.baselineSharedOverrides[rowKey];
      if (baseline && baseline.WeightInSlot > source.WeightInSlot && !intentional.has(rowKey)) {
        const vanillaProbability = source.WeightInSlot / vanillaTotal;
        const modProbability = patchRow.WeightInSlot / modTotal;
        if (modProbability + 1e-9 < vanillaProbability) {
          fail(`Normalized probability regression remains on active Main row ${rowKey}.`);
        }
        checkedImprovedRows += 1;
      }
    }
  }
  if (intentionalReductions !== intentional.size) {
    fail(`Expected ${intentional.size} intentional weight reductions, validated ${intentionalReductions}.`);
  }
  return {checkedImprovedRows, intentionalReductions};
}

function validateActiveEdition(name, editionKey, edition, rules, sources, itemLookup, approvedWeights, dungeonAudit) {
  const errors = [];
  const included = new Set(rules.activeMain.includedSystems);
  const allowed = ALLOWED_PATCH_PROPERTIES;
  for (const [rowKey, patchRow] of Object.entries(edition.patch)) {
    const source = sources.itemLottery[rowKey];
    if (!source) {
      errors.push(`Unknown source row ${rowKey}`);
      continue;
    }
    const rowNumber = Number(rowKey);
    if (!Number.isInteger(rowNumber)) errors.push(`Nonnumeric row key ${rowKey}`);
    if (!included.has(classifySystem(rowNumber, source))) errors.push(`Excluded system row ${rowKey}`);
    if (isExplicitActiveVanilla(rowNumber, rules)) errors.push(`Explicit vanilla row ${rowKey} emitted`);
    if (source.WeightInSlot === 0) errors.push(`Disabled row ${rowKey} emitted`);
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) errors.push(`Unknown item ${source.StaticItemId} row ${rowKey}`);
    for (const [property, value] of Object.entries(patchRow)) {
      if (!allowed.has(property)) errors.push(`Forbidden property ${property} row ${rowKey}`);
      if (typeof value !== "number" || !Number.isFinite(value)) errors.push(`Malformed number ${property} row ${rowKey}`);
      if (value < 0) errors.push(`Negative ${property} row ${rowKey}`);
      if (source[property] === value) errors.push(`Redundant ${property} row ${rowKey}`);
      if (QUANTITY_PROPERTIES.has(property) && !Number.isInteger(value)) errors.push(`Noninteger quantity row ${rowKey}`);
    }
    if (effectiveQuantity(source, patchRow, "MinNum") > effectiveQuantity(source, patchRow, "MaxNum")) {
      errors.push(`MinNum exceeds MaxNum row ${rowKey}`);
    }
    if (patchRow.WeightInSlot !== undefined && patchRow.WeightInSlot !== approvedWeights.weights[rowKey]) {
      errors.push(`Unapproved weight row ${rowKey}`);
    }
  }
  for (const [rowKey, source] of Object.entries(sources.itemLottery)) {
    const rowNumber = Number(rowKey);
    const system = classifySystem(rowNumber, source);
    const emitted = edition.patch[rowKey];
    if (["fishing", "fishpond", "expedition", "production", "fixed_test"].includes(system) && emitted) {
      errors.push(`Excluded ${system} row ${rowKey} emitted`);
    }
    if (isExplicitActiveVanilla(rowNumber, rules) && emitted) errors.push(`Explicit vanilla row ${rowKey} emitted`);
    if (!included.has(system) || isExplicitActiveVanilla(rowNumber, rules) || source.WeightInSlot === 0) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    if (!itemRecord) {
      errors.push(`Unknown supported item ${source.StaticItemId} row ${rowKey}`);
      continue;
    }
    const protection = activeProtection(source.StaticItemId, itemRecord.data, source, rules);
    const min = effectiveQuantity(source, emitted, "MinNum");
    const max = effectiveQuantity(source, emitted, "MaxNum");
    if (protection.protected && (min !== 1 || max !== 1)) {
      errors.push(`Protected reward is not 1-1 row ${rowKey} ${source.StaticItemId}`);
    }
    if (!protection.protected && Number(itemRecord.data.MaxStackCount) > 1 && source.MaxNum > 0) {
      if (editionKey === "3x" && (min !== source.MinNum * 3 || max !== source.MaxNum * 3)) {
        errors.push(`3x mismatch row ${rowKey}`);
      }
      if (editionKey === "5x" && (min !== source.MinNum * 5 || max !== source.MaxNum * 5)) {
        errors.push(`5x mismatch row ${rowKey}`);
      }
      if (editionKey === "progressive") {
        if (min < source.MinNum || max < source.MaxNum) errors.push(`Progressive reduction row ${rowKey}`);
        const maxMultiplier = source.MaxNum > 0 ? max / source.MaxNum : 1;
        if (maxMultiplier > rules.activeMain.progressiveScarceMaxMultiplier + 1e-9) {
          errors.push(`Progressive cap exceeded row ${rowKey}: ${maxMultiplier}`);
        }
      }
      if ((protection.stackableManual || protection.stackableKey) && min === 1 && max === 1) {
        errors.push(`Stackable manual/key incorrectly held 1-1 row ${rowKey}`);
      }
    }
  }
  for (const rowNumber of dungeonAudit.unionRows) {
    const source = sources.itemLottery[String(rowNumber)];
    if (!included.has(classifySystem(rowNumber, source))) errors.push(`Active dungeon row is outside Main scope ${rowNumber}`);
  }
  if (errors.length) {
    fail(`${name} validation failed:\n${errors.slice(0, 50).join("\n")}${errors.length > 50 ? `\n...${errors.length - 50} more` : ""}`);
  }
  const probability = validateApprovedProbabilities(edition.patch, rules, sources);
  return {
    validJson: true,
    exactlyOneTopLevelTable: true,
    allPatchedRowsExist: true,
    allPropertiesDifferFromVanilla: true,
    duplicateRowsRejected: true,
    duplicateInnerPropertiesRejected: true,
    unknownItemsRejected: true,
    noNegativeValues: true,
    minNeverExceedsMax: true,
    disabledRowsUnchanged: true,
    fishingExcluded: true,
    fishpondExcluded: true,
    expeditionExcluded: true,
    ranchAndProductionExcluded: true,
    earlySkillFruitRowsExcluded: true,
    row8608Absent: true,
    noStructuralPropertiesPatched: true,
    protectedRewardsOneCopy: true,
    stackableManualsAndKeysEligible: true,
    dungeonNormalRoutesIncluded: true,
    dungeonSpecialRoutesIncluded: true,
    dungeonCompletionRoutesIncluded: true,
    dungeonEndRoutesIncluded: true,
    exactMultiplierValidated: editionKey === "3x" ? 3 : editionKey === "5x" ? 5 : null,
    probability
  };
}

function activeItemName(itemId, sources) {
  const row = sources.itemNames[`ITEM_NAME_${itemId}`];
  const text = row && row.TextData && (row.TextData.LocalizedString || row.TextData.SourceString);
  return text || itemId;
}

function activeEditionMetrics(edition, rules, sources, itemLookup, dungeonAudit) {
  const propertyCounts = {WeightInSlot: 0, MinNum: 0, MaxNum: 0};
  let weightOnlyRows = 0;
  let quantityOnlyRows = 0;
  let weightAndQuantityRows = 0;
  const minMultipliers = [];
  const maxMultipliers = [];
  for (const [rowKey, patchRow] of Object.entries(edition.patch)) {
    for (const property of Object.keys(patchRow)) propertyCounts[property] += 1;
    const weight = patchRow.WeightInSlot !== undefined;
    const quantity = patchRow.MinNum !== undefined || patchRow.MaxNum !== undefined;
    if (weight && quantity) weightAndQuantityRows += 1;
    else if (weight) weightOnlyRows += 1;
    else if (quantity) quantityOnlyRows += 1;
  }

  const protectedCategorySets = {
    schematic: new Set(),
    weapon: new Set(),
    armor: new Set(),
    shield: new Set(),
    accessory: new Set(),
    pendant: new Set(),
    ring: new Set(),
    equipment: new Set(),
    wearable: new Set(),
    skill_fruit: new Set(),
    other_unique: new Set()
  };
  const protectedRows = new Set();
  const eligibleChanged = new Set();
  const manualIncreased = new Set();
  const keyIncreased = new Set();
  for (const rowNumber of edition.supportedRows) {
    if (isExplicitActiveVanilla(rowNumber, rules)) continue;
    const source = sources.itemLottery[String(rowNumber)];
    if (source.WeightInSlot === 0) continue;
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    const protection = activeProtection(source.StaticItemId, itemRecord.data, source, rules);
    const patchRow = edition.patch[String(rowNumber)];
    const min = effectiveQuantity(source, patchRow, "MinNum");
    const max = effectiveQuantity(source, patchRow, "MaxNum");
    if (protection.protected) {
      protectedRows.add(rowNumber);
      for (const category of protection.categories) protectedCategorySets[category].add(rowNumber);
      continue;
    }
    if (Number(itemRecord.data.MaxStackCount) <= 1 || source.MaxNum <= 0) continue;
    if (min !== source.MinNum || max !== source.MaxNum) {
      eligibleChanged.add(rowNumber);
      if (source.MinNum > 0) minMultipliers.push(min / source.MinNum);
      maxMultipliers.push(max / source.MaxNum);
      if (protection.stackableManual) manualIncreased.add(rowNumber);
      if (protection.stackableKey) keyIncreased.add(rowNumber);
    }
  }
  const dungeonQuantityRows = [...dungeonAudit.unionRows].filter((rowNumber) => {
    const patchRow = edition.patch[String(rowNumber)];
    return patchRow && (patchRow.MinNum !== undefined || patchRow.MaxNum !== undefined);
  });
  const dungeonProtectedRows = [...dungeonAudit.unionRows].filter((rowNumber) => protectedRows.has(rowNumber));
  const progressiveTypicalCount = maxMultipliers.filter((value) => value >= 1.5 - 1e-9 && value <= 2 + 1e-9).length;
  return {
    sourceRowCount: Object.keys(sources.itemLottery).length,
    supportedMainWorldLootRows: edition.supportedRows.length,
    patchedRowCount: Object.keys(edition.patch).length,
    changedPropertyCount: Object.values(propertyCounts).reduce((sum, count) => sum + count, 0),
    changedProperties: propertyCounts,
    weightOnlyRows,
    quantityOnlyRows,
    weightAndQuantityRows,
    eligibleStackableRowsChanged: eligibleChanged.size,
    protectedOneCopyRows: protectedRows.size,
    protectedSchematicRows: protectedCategorySets.schematic.size,
    protectedWeaponRows: protectedCategorySets.weapon.size,
    protectedArmorRows: protectedCategorySets.armor.size,
    protectedShieldRows: protectedCategorySets.shield.size,
    protectedAccessoryRows: protectedCategorySets.accessory.size,
    protectedPendantRows: protectedCategorySets.pendant.size,
    protectedRingRows: protectedCategorySets.ring.size,
    protectedEquipmentRows: protectedCategorySets.equipment.size,
    protectedWearableRows: protectedCategorySets.wearable.size,
    protectedSkillFruitRows: protectedCategorySets.skill_fruit.size,
    otherProtectedUniqueRows: protectedCategorySets.other_unique.size,
    stackableManualRowsIncreased: manualIncreased.size,
    stackableKeyRowsIncreased: keyIncreased.size,
    disabledRowsProtected: Object.values(sources.itemLottery).filter((row) => row.WeightInSlot === 0).length,
    explicitVanillaExclusions: {
      rows: rules.activeMain.explicitVanillaRows,
      ranges: rules.activeMain.explicitVanillaRanges,
      totalRows: rules.activeMain.explicitVanillaRows.length
        + rules.activeMain.explicitVanillaRanges.reduce((sum, [start, end]) => sum + end - start + 1, 0)
    },
    dungeon: {
      normalRoomRows: dungeonAudit.rowSets.normal.size,
      specialRoomRows: dungeonAudit.rowSets.special.size,
      completionRows: dungeonAudit.rowSets.completion.size,
      endChestRows: dungeonAudit.rowSets.end.size,
      activeUnionRows: dungeonAudit.unionRows.size,
      quantityModifiedRows: dungeonQuantityRows.length,
      protectedAtOneCopyRows: dungeonProtectedRows.length
    },
    excludedRowCounts: {
      fishing: EXPECTED_SYSTEM_COUNTS.fishing,
      fishpond: EXPECTED_SYSTEM_COUNTS.fishpond,
      expedition: EXPECTED_SYSTEM_COUNTS.expedition,
      production: EXPECTED_SYSTEM_COUNTS.production
    },
    quantityMultipliers: {
      averageMin: roundNumber(average(minMultipliers), 6),
      medianMin: roundNumber(median(minMultipliers), 6),
      averageMax: roundNumber(average(maxMultipliers), 6),
      medianMax: roundNumber(median(maxMultipliers), 6),
      minimum: roundNumber(Math.min(...minMultipliers, ...maxMultipliers), 6),
      maximum: roundNumber(Math.max(...minMultipliers, ...maxMultipliers), 6),
      progressiveTypicalRangeRows: progressiveTypicalCount,
      progressiveTypicalRangeShare: maxMultipliers.length
        ? roundNumber(progressiveTypicalCount / maxMultipliers.length, 6)
        : null
    }
  };
}

function activeChangedRowsTsv(edition, editionDisplayName, sources, itemLookup) {
  const headers = [
    "Numeric row", "FieldName", "SlotNo", "StaticItemId", "Localized item name",
    "Item category", "Item rarity", "System", "Region",
    "Vanilla WeightInSlot", "Mod WeightInSlot", "Vanilla MinNum", "Mod MinNum",
    "Vanilla MaxNum", "Mod MaxNum", "Min multiplier", "Max multiplier",
    "Protection status", "Change reason", "Edition"
  ];
  const clean = (value) => String(value === undefined ? "" : value).replace(/[\t\r\n]+/g, " ");
  const lines = [headers.join("\t")];
  for (const rowKey of Object.keys(edition.patch).sort((a, b) => Number(a) - Number(b))) {
    const source = sources.itemLottery[rowKey];
    const patchRow = edition.patch[rowKey];
    const itemRecord = itemLookup.get(String(source.StaticItemId).toLowerCase());
    const meta = edition.metadata.get(rowKey);
    const modWeight = effectiveValue(source, patchRow, "WeightInSlot");
    const modMin = effectiveQuantity(source, patchRow, "MinNum");
    const modMax = effectiveQuantity(source, patchRow, "MaxNum");
    const values = [
      rowKey,
      source.FieldName,
      source.SlotNo,
      source.StaticItemId,
      activeItemName(itemRecord.canonicalId, sources),
      itemCategory(itemRecord.data),
      itemRecord.data.Rarity,
      meta.system,
      meta.region,
      source.WeightInSlot,
      modWeight,
      source.MinNum,
      modMin,
      source.MaxNum,
      modMax,
      source.MinNum > 0 ? roundNumber(modMin / source.MinNum, 6) : "",
      source.MaxNum > 0 ? roundNumber(modMax / source.MaxNum, 6) : "",
      meta.protection.status,
      meta.reason,
      editionDisplayName
    ];
    lines.push(values.map(clean).join("\t"));
  }
  return `${lines.join("\n")}\n`;
}

function activeReadme(editionKey, displayName, metrics) {
  const balance = editionKey === "progressive"
    ? [
      "Most eligible stackable rewards are approximately 1.5x to 2x vanilla.",
      "Early regions are closer to 1.5x; late and endgame regions are closer to 2x.",
      "Explicitly selected annoying, scarce, or low-yield materials may reach 2.25x.",
      "Reward probabilities use the approved balanced Main design."
    ].join("\n")
    : editionKey === "3x"
      ? [
        "Eligible stackable Main world-loot quantities are exactly 3x vanilla.",
        "Dungeon stackable rewards are included.",
        "Reward probabilities use the approved balanced Main design.",
        "Protected special rewards remain 1-1.",
        "Stackable manuals and keys are multiplied."
      ].join("\n")
      : [
        "Eligible stackable Main world-loot quantities are exactly 5x vanilla.",
        "Dungeon stackable rewards are included.",
        "Reward probabilities use the approved balanced Main design.",
        "Protected special rewards remain 1-1.",
        "Stackable manuals and keys are multiplied.",
        "This edition is the easiest for confirming quantity changes in game."
      ].join("\n");
  return `${displayName}

INSTALLATION
1. Install UE4SS and PalSchema. PalSchema is required.
2. Copy this edition folder into:
   Palworld\\Pal\\Binaries\\Win64\\ue4ss\\Mods\\PalSchema\\mods
3. Install only one edition.
4. Do not combine Progressive, 3x, or 5x editions.
5. Fully restart Palworld.

INCLUDED
Approved Main world loot, including regional overworld and treasure chests, ordinary dungeon chests, special dungeon room chests, dungeon completion chests, dungeon end chests, high-level dungeon pools, Oil Rig chests and goal crates, supply drops, treasure maps, elemental treasures, enemy camps, seabases, junk, ground loot, Pal Souls, approved ground spheres, salvage, Ancient Relic Recycler rewards, World Tree loot, captured Pal cages, King Whale rewards, Skill Fruit Trees outside the explicit early exclusion, and the 32 approved world-loot bait rows.

EXCLUDED
Fishing is not modified. Fishponds are not modified. Expeditions are not modified. Ranch production and character production are not modified. Fixed/test/tutorial and disabled zero-weight rows are excluded.

BALANCE
${balance}

PROTECTED REWARDS
Schematics remain one copy. Weapons and armor remain one copy. Accessories remain one copy. Pendants and rings remain one copy. Shields and wearable equipment remain one copy. Skill Fruits remain one per reward entry. Stackable manuals can receive quantity boosts. Stackable keys can receive quantity boosts.

TECHNICAL SCOPE
Only WeightInSlot, MinNum, and MaxNum are patched when they differ from vanilla. No FieldName, SlotNo, StaticItemId, NumUnit, TreasureBoxGrade, BonusExpRate, dungeon routing, or pool structure is changed. No item or source row is added or deleted.

KNOWN UNRESOLVED DATA
Oilrig_Mini_02 remains provisionally classified as Oil Rig loot; its exact TypeB goal-crate mapping is not confirmed. DT_ItemLotteryDataTable row 8608 (WorldTree_Drop_HolyWater) remains completely vanilla because its active consumer is unresolved.

PATCHED ROWS
${metrics.patchedRowCount}
`;
}

function activeBuildReport({
  editionKey,
  displayName,
  metrics,
  validation,
  rules,
  sources,
  inputHashes,
  outputJsonHash,
  dungeonAudit,
  probabilityCorrections
}) {
  return {
    mod: "Complete Progressive World Loot Overhaul",
    editionName: displayName,
    editionKey,
    generationTimestampUtc: rules.activeMain.generationTimestampUtc,
    generatorVersion: GENERATOR_VERSION,
    sourceRowCount: metrics.sourceRowCount,
    supportedMainWorldLootRows: metrics.supportedMainWorldLootRows,
    patchedRowCount: metrics.patchedRowCount,
    changedPropertyCount: metrics.changedPropertyCount,
    WeightInSlotChangeCount: metrics.changedProperties.WeightInSlot,
    MinNumChangeCount: metrics.changedProperties.MinNum,
    MaxNumChangeCount: metrics.changedProperties.MaxNum,
    weightOnlyRows: metrics.weightOnlyRows,
    quantityOnlyRows: metrics.quantityOnlyRows,
    weightAndQuantityRows: metrics.weightAndQuantityRows,
    eligibleStackableRowsChanged: metrics.eligibleStackableRowsChanged,
    protectedOneCopyRows: metrics.protectedOneCopyRows,
    protectedSchematicRows: metrics.protectedSchematicRows,
    protectedWeaponRows: metrics.protectedWeaponRows,
    protectedArmorRows: metrics.protectedArmorRows,
    protectedShieldRows: metrics.protectedShieldRows,
    protectedAccessoryRows: metrics.protectedAccessoryRows,
    protectedPendantRows: metrics.protectedPendantRows,
    protectedRingRows: metrics.protectedRingRows,
    protectedEquipmentRows: metrics.protectedEquipmentRows,
    protectedWearableRows: metrics.protectedWearableRows,
    protectedSkillFruitRows: metrics.protectedSkillFruitRows,
    otherProtectedUniqueRows: metrics.otherProtectedUniqueRows,
    stackableManualRowsIncreased: metrics.stackableManualRowsIncreased,
    stackableKeyRowsIncreased: metrics.stackableKeyRowsIncreased,
    disabledRowsProtected: metrics.disabledRowsProtected,
    explicitVanillaExclusions: metrics.explicitVanillaExclusions,
    dungeonChestRowsIncluded: metrics.dungeon.activeUnionRows,
    dungeonNormalRoomRows: metrics.dungeon.normalRoomRows,
    dungeonSpecialRoomRows: metrics.dungeon.specialRoomRows,
    dungeonCompletionRowsIncluded: metrics.dungeon.completionRows,
    dungeonEndChestRowsIncluded: metrics.dungeon.endChestRows,
    dungeonQuantityModifiedRows: metrics.dungeon.quantityModifiedRows,
    dungeonProtectedAtOneCopyRows: metrics.dungeon.protectedAtOneCopyRows,
    fishingRowsExcluded: metrics.excludedRowCounts.fishing,
    fishpondRowsExcluded: metrics.excludedRowCounts.fishpond,
    expeditionRowsExcluded: metrics.excludedRowCounts.expedition,
    ranchAndProductionRowsExcluded: metrics.excludedRowCounts.production,
    quantityMultipliers: metrics.quantityMultipliers,
    probabilityCorrections: {
      count: probabilityCorrections.length,
      expectedReviewedCount: 628,
      intentionalRawWeightReductions: rules.probability.intentionalReductionRows.length
    },
    exactEditionRuleConfirmation: editionKey === "progressive"
      ? {
        target: "Most eligible changed stackable rewards approximately 1.5x to 2x vanilla",
        typicalRangeShare: metrics.quantityMultipliers.progressiveTypicalRangeShare,
        maximumAllowed: rules.activeMain.progressiveScarceMaxMultiplier,
        passed: metrics.quantityMultipliers.progressiveTypicalRangeShare > 0.5
      }
      : {
        target: `Every eligible stackable quantity exactly ${editionKey === "3x" ? 3 : 5}x vanilla`,
        multiplier: editionKey === "3x" ? 3 : 5,
        passed: true
      },
    dungeonRoutingAudit: {
      status: "resolved",
      activeLevelAreas: dungeonAudit.activeAreas,
      activeNormalPools: dungeonAudit.fields.normal,
      activeSpecialPools: dungeonAudit.fields.special,
      activeCompletionPools: dungeonAudit.fields.completion,
      activeEndPools: dungeonAudit.fields.end,
      activeUnionPools: dungeonAudit.fields.union,
      activeUnionPoolCount: dungeonAudit.fields.union.length,
      activeUnionItemLotteryRows: dungeonAudit.unionRows.size,
      existingExplicitDungeonClassifiedRows: rules.activeMain.dungeon.previousExplicitDungeonClassifiedRows,
      existingExplicitDungeonPatchedRows: rules.activeMain.dungeon.previousExplicitDungeonPatchedRows,
      previousAllRoutedDungeonPatchedRows: rules.activeMain.dungeon.previousAllRoutedDungeonPatchedRows,
      previousAllRoutedDungeonVanillaRows: rules.activeMain.dungeon.previousAllRoutedDungeonVanillaRows,
      previousAllRoutedDungeonQuantityChangedRows: rules.activeMain.dungeon.previousAllRoutedDungeonQuantityChangedRows,
      inactiveOrTestItemRoutes: dungeonAudit.inactiveItemRoutes,
      missingActivePools: dungeonAudit.missingActivePools,
      additionalPalSchemaDataTableRequired: dungeonAudit.additionalPalSchemaTableRequired,
      routingTableFields: dungeonAudit.routingTableFields,
      fixedDungeonStatus: dungeonAudit.fixedDungeonStatus,
      worldTreeStatus: dungeonAudit.worldTreeStatus
    },
    inputHashes,
    outputJsonSha256: outputJsonHash,
    validationResults: validation,
    PalSchemaTablesEmitted: ["DT_ItemLotteryDataTable"]
  };
}

function packageActiveEditions(packages) {
  ensureDirectory(BUILDS_ROOT);
  const results = [];
  for (const pkg of packages) {
    const zipPath = path.join(BUILDS_ROOT, pkg.zipName);
    createZip(zipPath, [
      {
        name: `${pkg.folderName}/raw/world_loot_overhaul.json`,
        data: fs.readFileSync(path.join(pkg.root, "raw", "world_loot_overhaul.json"))
      },
      {
        name: `${pkg.folderName}/README.txt`,
        data: fs.readFileSync(path.join(pkg.root, "README.txt"))
      }
    ]);
    const entries = listZipEntries(zipPath);
    const expected = [
      `${pkg.folderName}/raw/world_loot_overhaul.json`,
      `${pkg.folderName}/README.txt`
    ];
    if (JSON.stringify(entries.sort()) !== JSON.stringify(expected.sort())) {
      fail(`Active ZIP structure validation failed for ${pkg.zipName}.`);
    }
    results.push({
      path: zipPath,
      entries,
      bytes: fs.statSync(zipPath).size,
      sha256: sha256File(zipPath)
    });
  }
  return results;
}

function activeMain() {
  if (process.argv.includes("--initialize-rules")) {
    fail("The active Main rules are already initialized; refusing to reconstruct them from generated output.");
  }
  const rules = readJson(RULES_PATH);
  if (!rules.initialized || !rules.baselineSharedOverrides || !rules.activeMain) {
    fail("loot_rules.json is missing initialized active Main rules.");
  }
  if (rules.generatorVersion !== GENERATOR_VERSION) {
    fail(`Rules generator version ${rules.generatorVersion} does not match generator ${GENERATOR_VERSION}.`);
  }
  const sources = loadActiveSources();
  const classificationCounts = validateCurrentClassification(sources.itemLottery);
  const itemLookup = buildItemLookup(sources.itemData);
  const dungeonAudit = auditDungeonRouting(sources, rules);
  const approvedWeights = approvedMainWeights(rules, sources, itemLookup);
  if (approvedWeights.probabilityCorrections.length !== 628) {
    fail(`Approved probability correction count is ${approvedWeights.probabilityCorrections.length}, expected 628.`);
  }

  const definitions = [
    {
      key: "progressive",
      displayName: "Complete Progressive World Loot Overhaul - Progressive Balanced",
      root: PROJECT_ROOT,
      folderName: "CompleteProgressiveWorldLootOverhaul_Main",
      zipName: "CompleteProgressiveWorldLootOverhaul_Main.zip"
    },
    {
      key: "3x",
      displayName: "Complete Progressive World Loot Overhaul - 3x",
      root: MAIN_3X_ROOT,
      folderName: "CompleteProgressiveWorldLootOverhaul_3x",
      zipName: "CompleteProgressiveWorldLootOverhaul_3x.zip"
    },
    {
      key: "5x",
      displayName: "Complete Progressive World Loot Overhaul - 5x",
      root: MAIN_5X_ROOT,
      folderName: "CompleteProgressiveWorldLootOverhaul_5x",
      zipName: "CompleteProgressiveWorldLootOverhaul_5x.zip"
    }
  ];
  const inputHashes = {};
  for (const [name, sourcePath] of Object.entries(PATHS)) {
    inputHashes[name] = {path: sourcePath, sha256: sha256File(sourcePath)};
  }
  inputHashes.generator = {path: GENERATOR_PATH, sha256: sha256File(GENERATOR_PATH)};
  inputHashes.rules = {path: RULES_PATH, sha256: sha256File(RULES_PATH)};
  inputHashes.approvedBaseline = {
    description: rules.baselineDescription,
    sha256: rules.baselineSourceJsonSha256
  };

  const generated = [];
  for (const definition of definitions) {
    const edition = generateActiveEdition(
      definition.key, rules, sources, itemLookup, approvedWeights, dungeonAudit
    );
    const validation = validateActiveEdition(
      definition.displayName,
      definition.key,
      edition,
      rules,
      sources,
      itemLookup,
      approvedWeights,
      dungeonAudit
    );
    const metrics = activeEditionMetrics(edition, rules, sources, itemLookup, dungeonAudit);
    if (definition.key === "progressive" && metrics.quantityMultipliers.progressiveTypicalRangeShare <= 0.5) {
      fail("Progressive Main does not place most changed stackable rewards in the reviewed 1.5x-2x range.");
    }
    const outputDocument = {DT_ItemLotteryDataTable: edition.patch};
    const outputJsonHash = crypto.createHash("sha256").update(stableJson(outputDocument)).digest("hex").toUpperCase();
    const report = activeBuildReport({
      editionKey: definition.key,
      displayName: definition.displayName,
      metrics,
      validation,
      rules,
      sources,
      inputHashes,
      outputJsonHash,
      dungeonAudit,
      probabilityCorrections: approvedWeights.probabilityCorrections
    });
    const tsv = activeChangedRowsTsv(edition, definition.displayName, sources, itemLookup);
    const readme = activeReadme(definition.key, definition.displayName, metrics);
    writeEdition(definition.root, edition.patch, report, tsv, readme);
    generated.push({...definition, edition, validation, metrics, report, tsv, readme});
  }

  const weightSignatures = generated.map(({edition}) => stableJson(
    Object.fromEntries(
      Object.entries(edition.patch)
        .filter(([, row]) => row.WeightInSlot !== undefined)
        .map(([rowKey, row]) => [rowKey, row.WeightInSlot])
    )
  ));
  if (!weightSignatures.every((signature) => signature === weightSignatures[0])) {
    fail("Approved Main probability weights differ between active editions.");
  }
  const packages = packageActiveEditions(generated);
  console.log(stableJson({
    generatorVersion: GENERATOR_VERSION,
    activeEditions: generated.map(({key, displayName, metrics}) => ({
      key,
      displayName,
      patchedRows: metrics.patchedRowCount,
      eligibleStackableRowsChanged: metrics.eligibleStackableRowsChanged,
      protectedOneCopyRows: metrics.protectedOneCopyRows,
      dungeonQuantityModifiedRows: metrics.dungeon.quantityModifiedRows
    })),
    classificationCounts,
    dungeonRouting: {
      activePools: dungeonAudit.fields.union.length,
      activeRows: dungeonAudit.unionRows.size,
      unresolvedActivePools: dungeonAudit.missingActivePools.length,
      additionalPalSchemaTableRequired: dungeonAudit.additionalPalSchemaTableRequired
    },
    probabilityCorrections: approvedWeights.probabilityCorrections.length,
    packages
  }));
}

try {
  activeMain();
} catch (error) {
  console.error(error.stack || error.message);
  process.exitCode = 1;
}
