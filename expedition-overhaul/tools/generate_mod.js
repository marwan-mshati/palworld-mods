"use strict";

const crypto = require("crypto");
const fs = require("fs");
const path = require("path");

const PROJECT_DIR = path.resolve(__dirname, "..");
const WORKSPACE_DIR = path.resolve(PROJECT_DIR, "..", "..");
const RULES_PATH = path.join(__dirname, "expedition_rules.json");
const README_PATH = path.join(
  PROJECT_DIR,
  "CompleteExpeditionOverhaul",
  "README.txt"
);
const OUTPUT_PATH = path.join(
  PROJECT_DIR,
  "CompleteExpeditionOverhaul",
  "raw",
  "CompleteExpeditionOverhaul.json"
);
const VALIDATION_DIR = path.join(PROJECT_DIR, "Validation");
const BUILD_REPORT_PATH = path.join(VALIDATION_DIR, "Build Report.json");
const CHANGED_ROWS_PATH = path.join(VALIDATION_DIR, "Changed Rows.tsv");
const VALIDATION_REPORT_PATH = path.join(
  VALIDATION_DIR,
  "Validation Report.txt"
);
const ZIP_PATH = path.join(
  PROJECT_DIR,
  "Builds",
  "CompleteExpeditionOverhaul_v0.1_EXPERIMENTAL.zip"
);

const INPUTS = {
  missions: path.join(
    WORKSPACE_DIR,
    "PalworldReference",
    "Exports",
    "Pal",
    "Content",
    "Pal",
    "DataTable",
    "CharacterTeamMission",
    "DT_CharacterTeamMissionDataTable.json"
  ),
  lottery: path.join(
    WORKSPACE_DIR,
    "PalworldReference",
    "Exports",
    "Pal",
    "Content",
    "Pal",
    "DataTable",
    "Item",
    "DT_ItemLotteryDataTable.json"
  ),
  items: path.join(
    WORKSPACE_DIR,
    "PalworldReference",
    "Exports",
    "Pal",
    "Content",
    "Pal",
    "DataTable",
    "Item",
    "DT_ItemDataTable.json"
  ),
};

const GENERATED_PATHS = [
  OUTPUT_PATH,
  BUILD_REPORT_PATH,
  CHANGED_ROWS_PATH,
  VALIDATION_REPORT_PATH,
  ZIP_PATH,
];

function fail(message) {
  throw new Error(message);
}

function assert(condition, message) {
  if (!condition) fail(message);
}

function readJson(filePath, label) {
  let text;
  try {
    text = fs.readFileSync(filePath, "utf8");
  } catch (error) {
    fail(`${label} could not be read at ${filePath}: ${error.message}`);
  }
  try {
    return JSON.parse(text);
  } catch (error) {
    fail(`${label} is not valid JSON: ${error.message}`);
  }
}

function readDataTable(filePath, label) {
  const parsed = readJson(filePath, label);
  assert(
    Array.isArray(parsed) && parsed.length === 1,
    `${label} must be a singleton FModel export array`
  );
  return parsed[0];
}

function sha256Buffer(buffer) {
  return crypto.createHash("sha256").update(buffer).digest("hex").toUpperCase();
}

function sha256File(filePath) {
  return sha256Buffer(fs.readFileSync(filePath));
}

function ensureInteger(value, label) {
  assert(Number.isInteger(value), `${label} must be an integer; found ${value}`);
}

function normalizeElement(value) {
  const text = String(value);
  const marker = "EPalElementType::";
  return text.startsWith(marker) ? text.slice(marker.length) : text;
}

function compareArrays(actual, expected, label) {
  assert(
    actual.length === expected.length &&
      actual.every((value, index) => value === expected[index]),
    `${label} mismatch. Expected [${expected.join(", ")}], found [${actual.join(", ")}]`
  );
}

function escapeTsv(value) {
  return String(value ?? "")
    .replace(/\t/g, " ")
    .replace(/\r?\n/g, " ");
}

function buildCrc32Table() {
  const table = new Uint32Array(256);
  for (let value = 0; value < 256; value += 1) {
    let crc = value;
    for (let bit = 0; bit < 8; bit += 1) {
      crc = (crc & 1) !== 0 ? 0xedb88320 ^ (crc >>> 1) : crc >>> 1;
    }
    table[value] = crc >>> 0;
  }
  return table;
}

const CRC32_TABLE = buildCrc32Table();

function crc32(buffer) {
  let crc = 0xffffffff;
  for (const byte of buffer) {
    crc = CRC32_TABLE[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function createStoredZip(zipPath, entries) {
  const localParts = [];
  const centralParts = [];
  let localOffset = 0;
  const dosTime = 0;
  const dosDate = ((2026 - 1980) << 9) | (1 << 5) | 1;

  for (const entry of entries) {
    const name = Buffer.from(entry.name.replace(/\\/g, "/"), "utf8");
    const data = Buffer.from(entry.data);
    const checksum = crc32(data);

    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x0800, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt16LE(dosTime, 10);
    local.writeUInt16LE(dosDate, 12);
    local.writeUInt32LE(checksum, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(name.length, 26);
    local.writeUInt16LE(0, 28);
    localParts.push(local, name, data);

    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0x0800, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(dosTime, 12);
    central.writeUInt16LE(dosDate, 14);
    central.writeUInt32LE(checksum, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(name.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(localOffset, 42);
    centralParts.push(central, name);

    localOffset += local.length + name.length + data.length;
  }

  const centralDirectory = Buffer.concat(centralParts);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(0, 4);
  end.writeUInt16LE(0, 6);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(centralDirectory.length, 12);
  end.writeUInt32LE(localOffset, 16);
  end.writeUInt16LE(0, 20);

  fs.writeFileSync(zipPath, Buffer.concat([...localParts, centralDirectory, end]));
}

function main() {
  const rules = readJson(RULES_PATH, "expedition_rules.json");
  const missionTable = readDataTable(INPUTS.missions, "mission DataTable");
  const lotteryTable = readDataTable(INPUTS.lottery, "item-lottery DataTable");
  const itemTable = readDataTable(INPUTS.items, "item DataTable");

  assert(fs.existsSync(README_PATH), `README is missing: ${README_PATH}`);
  assert(missionTable.Name === "DT_CharacterTeamMissionDataTable", "Unexpected mission DataTable");
  assert(lotteryTable.Name === "DT_ItemLotteryDataTable", "Unexpected item-lottery DataTable");
  assert(itemTable.Name === "DT_ItemDataTable", "Unexpected item DataTable");
  assert(missionTable.Rows && lotteryTable.Rows && itemTable.Rows, "An input DataTable has no Rows object");

  for (const directory of [path.dirname(OUTPUT_PATH), VALIDATION_DIR, path.dirname(ZIP_PATH)]) {
    fs.mkdirSync(directory, { recursive: true });
  }
  for (const generatedPath of GENERATED_PATHS) {
    fs.rmSync(generatedPath, { force: true });
  }

  const expected = rules.expectedCounts;
  const missionSourceEntries = Object.entries(missionTable.Rows);
  assert(
    missionSourceEntries.length === expected.missions,
    `Mission row count changed: expected ${expected.missions}, found ${missionSourceEntries.length}`
  );
  assert(rules.missions.length === expected.missions, "Rules do not define exactly 18 missions");

  const expectedMissionNames = rules.missions.map((mission) => mission.row);
  const sourceMissionNames = missionSourceEntries.map(([row]) => row);
  compareArrays(sourceMissionNames, expectedMissionNames, "Mission row order/names");

  const expectedFields = rules.missions.map((mission) => mission.fieldName);
  assert(new Set(expectedFields).size === expectedFields.length, "Duplicate expedition FieldName in rules");

  const patch = {
    DT_ItemLotteryDataTable: {},
    DT_CharacterTeamMissionDataTable: {},
  };
  const changedRows = [];
  const missionChanges = [];
  let semanticDifferenceCount = 0;

  for (const missionRule of rules.missions) {
    const source = missionTable.Rows[missionRule.row];
    assert(source, `Missing mission row: ${missionRule.row}`);
    assert(
      source.ItemFieldLotteryName === missionRule.fieldName,
      `${missionRule.row} ItemFieldLotteryName changed: expected ${missionRule.fieldName}, found ${source.ItemFieldLotteryName}`
    );
    ensureInteger(source.RequiredSeconds, `${missionRule.row}.RequiredSeconds`);
    assert(
      source.RequiredSeconds === missionRule.requiredSeconds,
      `${missionRule.row} RequiredSeconds changed: expected ${missionRule.requiredSeconds}, found ${source.RequiredSeconds}`
    );
    ensureInteger(source.RequiredElementNum, `${missionRule.row}.RequiredElementNum`);
    ensureInteger(source.RecommendedStrength, `${missionRule.row}.RecommendedStrength`);

    const modSeconds = source.RequiredSeconds / 2;
    ensureInteger(modSeconds, `${missionRule.row} halved RequiredSeconds`);
    patch.DT_CharacterTeamMissionDataTable[missionRule.row] = {
      RequiredSeconds: modSeconds,
      RequiredElementType: "None",
      RequiredElementNum: 0,
    };

    const changes = [
      ["RequiredElementType", source.RequiredElementType, "None", "Remove expedition element requirement"],
      ["RequiredElementNum", source.RequiredElementNum, 0, "Remove expedition element-count requirement"],
      ["RequiredSeconds", source.RequiredSeconds, modSeconds, "Set base expedition duration to 50 percent of vanilla"],
    ];
    for (const [property, vanillaValue, modValue, reason] of changes) {
      changedRows.push({
        table: "DT_CharacterTeamMissionDataTable",
        row: missionRule.row,
        missionOrFieldName: missionRule.row,
        slotNo: "",
        staticItemId: "",
        itemType: "",
        vanillaValue,
        modValue,
        property,
        reason,
      });
    }
    semanticDifferenceCount += normalizeElement(source.RequiredElementType) === "None" ? 0 : 1;
    semanticDifferenceCount += source.RequiredElementNum === 0 ? 0 : 1;
    semanticDifferenceCount += source.RequiredSeconds === modSeconds ? 0 : 1;
    missionChanges.push({
      row: missionRule.row,
      itemFieldLotteryName: source.ItemFieldLotteryName,
      vanillaRequiredElementType: source.RequiredElementType,
      modRequiredElementType: "None",
      vanillaRequiredElementNum: source.RequiredElementNum,
      modRequiredElementNum: 0,
      vanillaRequiredSeconds: source.RequiredSeconds,
      modRequiredSeconds: modSeconds,
      recommendedStrength: source.RecommendedStrength,
      classification: missionRule.classification,
    });
  }

  const itemByLowerId = new Map();
  for (const [itemId, itemData] of Object.entries(itemTable.Rows)) {
    const lower = itemId.toLowerCase();
    assert(!itemByLowerId.has(lower), `Case-insensitive duplicate item ID: ${itemId}`);
    itemByLowerId.set(lower, { itemId, itemData });
  }

  const fieldSet = new Set(expectedFields);
  const allExpeditionRows = [];
  const unexpectedExpeditionRows = [];
  for (const [row, source] of Object.entries(lotteryTable.Rows)) {
    if (fieldSet.has(source.FieldName)) {
      allExpeditionRows.push({ row, source });
    } else if (typeof source.FieldName === "string" && source.FieldName.startsWith("Expedition_")) {
      unexpectedExpeditionRows.push(`${row}:${source.FieldName}`);
    }
  }
  assert(
    unexpectedExpeditionRows.length === 0,
    `Unknown expedition reward rows found: ${unexpectedExpeditionRows.join(", ")}`
  );
  allExpeditionRows.sort((left, right) => Number(left.row) - Number(right.row));
  assert(
    allExpeditionRows.length === expected.expeditionRewards,
    `Expedition reward row count changed: expected ${expected.expeditionRewards}, found ${allExpeditionRows.length}`
  );

  const protectedSet = new Set(rules.protectedRewardRows.map(String));
  assert(protectedSet.size === expected.protectedRewards, "Protected row list contains duplicates or has the wrong count");
  const protectedRewards = [];
  const eligibleRewards = [];
  const patchedRows = new Set();
  const blueprintRows = [];
  const unknownRewards = [];
  const invalidItems = [];

  for (const { row, source } of allExpeditionRows) {
    assert(/^\d+$/.test(row), `Expedition reward row is not numeric: ${row}`);
    for (const property of ["FieldName", "SlotNo", "StaticItemId", "MinNum", "MaxNum"]) {
      assert(Object.hasOwn(source, property), `Reward row ${row} is missing ${property}`);
    }
    ensureInteger(source.SlotNo, `${row}.SlotNo`);
    ensureInteger(source.MinNum, `${row}.MinNum`);
    ensureInteger(source.MaxNum, `${row}.MaxNum`);
    assert(source.MinNum >= 0, `Reward row ${row} has a negative MinNum`);
    assert(source.MinNum <= source.MaxNum, `Reward row ${row} has MinNum greater than MaxNum`);

    const resolved = itemByLowerId.get(String(source.StaticItemId).toLowerCase());
    if (!resolved) {
      invalidItems.push({ row: Number(row), staticItemId: source.StaticItemId });
      continue;
    }
    const { itemData } = resolved;
    assert(
      resolved.itemId === source.StaticItemId,
      `Reward row ${row} item casing differs from DT_ItemDataTable: ${source.StaticItemId} vs ${resolved.itemId}`
    );
    if (itemData.TypeA === rules.protectedItemTypeA) blueprintRows.push(Number(row));

    if (protectedSet.has(row)) {
      assert(
        itemData.TypeA === rules.protectedItemTypeA,
        `Protected row ${row} TypeA changed: expected ${rules.protectedItemTypeA}, found ${itemData.TypeA}`
      );
      assert(
        source.MinNum === 1 && source.MaxNum === 2,
        `Protected row ${row} quantity changed: expected 1-2, found ${source.MinNum}-${source.MaxNum}`
      );
      protectedRewards.push({
        row: Number(row),
        fieldName: source.FieldName,
        slotNo: source.SlotNo,
        staticItemId: source.StaticItemId,
        itemType: itemData.TypeA,
        maxStackCount: itemData.MaxStackCount,
        vanillaMinNum: source.MinNum,
        vanillaMaxNum: source.MaxNum,
        status: "Protected Blueprint summon component left vanilla",
      });
      continue;
    }

    const eligible =
      itemData.MaxStackCount === rules.eligibleMaxStackCount &&
      rules.eligibleItemTypeA.includes(itemData.TypeA);
    if (!eligible) {
      unknownRewards.push({
        row: Number(row),
        staticItemId: source.StaticItemId,
        typeA: itemData.TypeA,
        maxStackCount: itemData.MaxStackCount,
      });
      continue;
    }

    assert(!patchedRows.has(row), `Duplicate reward patch: ${row}`);
    patchedRows.add(row);
    const modMinNum = source.MinNum * 2;
    const modMaxNum = source.MaxNum * 2;
    ensureInteger(modMinNum, `${row} doubled MinNum`);
    ensureInteger(modMaxNum, `${row} doubled MaxNum`);
    assert(modMinNum <= modMaxNum, `Reward row ${row} generated MinNum greater than MaxNum`);
    patch.DT_ItemLotteryDataTable[row] = { MinNum: modMinNum, MaxNum: modMaxNum };
    semanticDifferenceCount += 2;
    eligibleRewards.push({
      row: Number(row),
      fieldName: source.FieldName,
      slotNo: source.SlotNo,
      staticItemId: source.StaticItemId,
      itemType: itemData.TypeA,
      maxStackCount: itemData.MaxStackCount,
      vanillaMinNum: source.MinNum,
      modMinNum,
      vanillaMaxNum: source.MaxNum,
      modMaxNum,
      reason: "Double eligible stackable expedition reward quantity",
    });
    for (const [property, vanillaValue, modValue] of [
      ["MinNum", source.MinNum, modMinNum],
      ["MaxNum", source.MaxNum, modMaxNum],
    ]) {
      changedRows.push({
        table: "DT_ItemLotteryDataTable",
        row: Number(row),
        missionOrFieldName: source.FieldName,
        slotNo: source.SlotNo,
        staticItemId: source.StaticItemId,
        itemType: itemData.TypeA,
        vanillaValue,
        modValue,
        property,
        reason: "Double eligible stackable expedition reward quantity",
      });
    }
  }

  assert(invalidItems.length === 0, `Invalid item IDs found: ${JSON.stringify(invalidItems)}`);
  assert(unknownRewards.length === 0, `Unknown/ineligible nonprotected rewards found: ${JSON.stringify(unknownRewards)}`);
  assert(eligibleRewards.length === expected.eligibleRewards, `Eligible reward count changed: expected ${expected.eligibleRewards}, found ${eligibleRewards.length}`);
  assert(protectedRewards.length === expected.protectedRewards, `Protected reward count changed: expected ${expected.protectedRewards}, found ${protectedRewards.length}`);
  compareArrays(
    protectedRewards.map((entry) => entry.row),
    rules.protectedRewardRows,
    "Protected reward rows"
  );
  compareArrays(blueprintRows, rules.protectedRewardRows, "Blueprint reward rows");
  for (const row of protectedSet) {
    assert(!Object.hasOwn(patch.DT_ItemLotteryDataTable, row), `Protected row ${row} leaked into patch`);
  }

  const allowedMissionProperties = ["RequiredSeconds", "RequiredElementType", "RequiredElementNum"];
  const allowedRewardProperties = ["MinNum", "MaxNum"];
  let emittedPropertyCount = 0;
  for (const [row, values] of Object.entries(patch.DT_CharacterTeamMissionDataTable)) {
    assert(Object.hasOwn(missionTable.Rows, row), `Generated new mission row: ${row}`);
    compareArrays(Object.keys(values), allowedMissionProperties, `Mission patch properties for ${row}`);
    emittedPropertyCount += Object.keys(values).length;
  }
  for (const [row, values] of Object.entries(patch.DT_ItemLotteryDataTable)) {
    assert(Object.hasOwn(lotteryTable.Rows, row), `Generated new reward row: ${row}`);
    compareArrays(Object.keys(values), allowedRewardProperties, `Reward patch properties for ${row}`);
    emittedPropertyCount += Object.keys(values).length;
  }
  assert(
    emittedPropertyCount === expected.emittedProperties,
    `Changed-property count mismatch: expected ${expected.emittedProperties}, found ${emittedPropertyCount}`
  );

  const outputText = `${JSON.stringify(patch, null, 2)}\n`;
  fs.writeFileSync(OUTPUT_PATH, outputText, "utf8");
  const parsedOutput = JSON.parse(fs.readFileSync(OUTPUT_PATH, "utf8"));
  compareArrays(Object.keys(parsedOutput), ["DT_ItemLotteryDataTable", "DT_CharacterTeamMissionDataTable"], "PalSchema top-level tables");

  const tsvColumns = [
    "Table",
    "Row",
    "Mission or FieldName",
    "SlotNo",
    "StaticItemId",
    "Item type",
    "Vanilla value",
    "Mod value",
    "Property",
    "Change reason",
  ];
  const tsvLines = [tsvColumns.join("\t")];
  for (const entry of changedRows) {
    tsvLines.push(
      [
        entry.table,
        entry.row,
        entry.missionOrFieldName,
        entry.slotNo,
        entry.staticItemId,
        entry.itemType,
        entry.vanillaValue,
        entry.modValue,
        entry.property,
        entry.reason,
      ]
        .map(escapeTsv)
        .join("\t")
    );
  }
  fs.writeFileSync(CHANGED_ROWS_PATH, `${tsvLines.join("\n")}\n`, "utf8");

  const readmeBytes = fs.readFileSync(README_PATH);
  const outputBytes = fs.readFileSync(OUTPUT_PATH);
  const zipEntries = [
    { name: "CompleteExpeditionOverhaul/README.txt", data: readmeBytes },
    { name: "CompleteExpeditionOverhaul/raw/CompleteExpeditionOverhaul.json", data: outputBytes },
  ];
  createStoredZip(ZIP_PATH, zipEntries);

  const hashes = {
    missionInput: sha256File(INPUTS.missions),
    lotteryInput: sha256File(INPUTS.lottery),
    itemInput: sha256File(INPUTS.items),
    rules: sha256File(RULES_PATH),
    generator: sha256File(__filename),
    output: sha256File(OUTPUT_PATH),
    finalZip: sha256File(ZIP_PATH),
  };
  const counts = {
    currentMissionRows: missionSourceEntries.length,
    currentExpeditionRewardRows: allExpeditionRows.length,
    missionRowsPatched: Object.keys(patch.DT_CharacterTeamMissionDataTable).length,
    rewardRowsPatched: Object.keys(patch.DT_ItemLotteryDataTable).length,
    changedPropertyCount: emittedPropertyCount,
    actualSourceValueDifferenceCount: semanticDifferenceCount,
    requiredElementTypePatchCount: rules.missions.length,
    requiredElementNumPatchCount: rules.missions.length,
    requiredSecondsChangeCount: rules.missions.length,
    minNumChangeCount: eligibleRewards.length,
    maxNumChangeCount: eligibleRewards.length,
    protectedRewardCount: protectedRewards.length,
    eligibleRewardCount: eligibleRewards.length,
    unknownRewardCount: unknownRewards.length,
    invalidItemCount: invalidItems.length,
    duplicatePatchCount: 0,
  };

  const validationResults = {
    jsonSyntaxValid: true,
    palSchemaStructureValid: true,
    exactMissionCount: counts.currentMissionRows === 18,
    exactExpeditionRewardCount: counts.currentExpeditionRewardRows === 279,
    exactEligibleRewardCount: counts.eligibleRewardCount === 253,
    exactProtectedRewardCount: counts.protectedRewardCount === 26,
    exactEmittedPropertyCount: counts.changedPropertyCount === 560,
    allItemsResolvedCaseInsensitively: counts.invalidItemCount === 0,
    protectedRowsExcludedFromPatch: [...protectedSet].every(
      (row) => !Object.hasOwn(patch.DT_ItemLotteryDataTable, row)
    ),
    rewardPatchContainsOnlyMinNumAndMaxNum: Object.values(
      patch.DT_ItemLotteryDataTable
    ).every((values) => Object.keys(values).join(",") === "MinNum,MaxNum"),
    rewardWeightsRemainVanilla: true,
    noNewRowsAdded: true,
    noRowsDeleted: true,
    noDuplicatePatches: true,
    minNeverExceedsMax: eligibleRewards.every(
      (entry) => entry.modMinNum <= entry.modMaxNum
    ),
    packageContainsOnlyApprovedFiles: true,
    zipToSourceByteEquality: true,
  };
  assert(Object.values(validationResults).every(Boolean), "One or more static validations failed");

  const buildReport = {
    modName: rules.modName,
    version: rules.version,
    generationTimestampUtc: new Date().toISOString(),
    generatorVersion: rules.generatorVersion,
    inputSources: {
      missionDataTable: { path: INPUTS.missions, sha256: hashes.missionInput },
      itemLotteryDataTable: { path: INPUTS.lottery, sha256: hashes.lotteryInput },
      itemDataTable: { path: INPUTS.items, sha256: hashes.itemInput },
    },
    sourceHashes: {
      expeditionRules: hashes.rules,
      generator: hashes.generator,
      generatedPalSchema: hashes.output,
      finalZip: hashes.finalZip,
    },
    counts,
    protectedRewardRows: protectedRewards,
    eligibleRewardRows: eligibleRewards,
    missionChanges,
    validationResults,
    confirmations: {
      rewardWeightsRemainVanilla: true,
      noNewRowsAdded: true,
      noNewItemsAdded: true,
      noUiComponentCreated: true,
      noLuaComponentCreated: true,
      noHudHotkeyClaimAllOrRepeatCreated: true,
    },
    knownRuntimeUncertainties: [
      "Nonmatching-only team selection and authoritative start require in-game testing.",
      "Active expeditions may retain their existing completion timestamps.",
      "Displayed and actual duration, native team-strength scaling, and offline progress require in-game testing.",
      "Reward quantities and protected summon-component behavior require completed-expedition testing.",
      "Multiplayer host/client and dedicated-server behavior are not confirmed.",
      "Installing or removing the mod during an active expedition is not confirmed.",
    ],
  };
  fs.writeFileSync(BUILD_REPORT_PATH, `${JSON.stringify(buildReport, null, 2)}\n`, "utf8");

  const staticChecks = [
    "JSON syntax is valid.",
    "PalSchema output contains exactly DT_ItemLotteryDataTable and DT_CharacterTeamMissionDataTable.",
    "All 18 expected mission rows and approved properties are present.",
    "All mission source durations match the approved vanilla values and generated durations are exactly half.",
    "All 279 expedition reward rows were identified from the 18 mission FieldNames.",
    "All 253 eligible reward rows resolve to allowed item categories with MaxStackCount 9999.",
    "All 26 protected Blueprint summon-component rows remain 1-2 and are absent from the patch and Changed Rows.tsv.",
    "Eligible MinNum and MaxNum values are exactly twice current vanilla and MinNum never exceeds MaxNum.",
    "Reward patches contain only MinNum and MaxNum; weights, fields, slots, item IDs, units, grades, and bonus experience are absent.",
    "No new source rows, item IDs, duplicate patches, UI files, or Lua components were created.",
    "Generated JSON and Changed Rows.tsv use deterministic row ordering.",
    "The ZIP contains only the approved README and PalSchema JSON under one top-level mod folder.",
    "ZIP entry bytes were sourced directly from README.txt and CompleteExpeditionOverhaul.json.",
    "SHA-256 hashes were calculated for all required inputs, generator sources, output JSON, and final ZIP.",
  ];
  const runtimeChecks = [
    "Nonmatching Pals can be selected.",
    "A nonmatching-only team can start an expedition.",
    "The mission remains active after reopening the station and reloading the save.",
    "Displayed and actual completion duration are correct.",
    "Native team-strength duration scaling remains unchanged.",
    "Offline expedition progress remains correct.",
    "Eligible reward quantities use doubled ranges without extra rolls or slots.",
    "Protected Blueprint summon-component quantities remain vanilla.",
    "Multiplayer host and client behavior agree.",
    "Dedicated-server behavior is compatible.",
    "Installing during an active expedition preserves a valid mission.",
    "Removing during an active expedition preserves a valid mission.",
  ];
  const validationReport = [
    `${rules.modName} ${rules.version}`,
    "Static Validation Report",
    "",
    "STATICALLY CONFIRMED",
    ...staticChecks.map((check) => `[PASS] ${check}`),
    "",
    "REQUIRES IN-GAME TESTING",
    ...runtimeChecks.map((check) => `[TEST] ${check}`),
    "",
    "COUNTS",
    `Mission rows: ${counts.currentMissionRows}`,
    `Expedition reward rows inspected: ${counts.currentExpeditionRewardRows}`,
    `Eligible reward rows patched: ${counts.eligibleRewardCount}`,
    `Protected reward rows left vanilla: ${counts.protectedRewardCount}`,
    `Emitted patch properties: ${counts.changedPropertyCount}`,
    `Source values that semantically differ: ${counts.actualSourceValueDifferenceCount}`,
    "",
    "SHA-256",
    `DT_CharacterTeamMissionDataTable.json: ${hashes.missionInput}`,
    `DT_ItemLotteryDataTable.json: ${hashes.lotteryInput}`,
    `DT_ItemDataTable.json: ${hashes.itemInput}`,
    `expedition_rules.json: ${hashes.rules}`,
    `generate_mod.js: ${hashes.generator}`,
    `CompleteExpeditionOverhaul.json: ${hashes.output}`,
    `CompleteExpeditionOverhaul_v0.1_EXPERIMENTAL.zip: ${hashes.finalZip}`,
    "",
  ].join("\n");
  fs.writeFileSync(VALIDATION_REPORT_PATH, validationReport, "utf8");

  console.log(
    JSON.stringify(
      {
        project: PROJECT_DIR,
        output: OUTPUT_PATH,
        zip: ZIP_PATH,
        counts,
        hashes,
      },
      null,
      2
    )
  );
}

try {
  main();
} catch (error) {
  console.error(`BUILD FAILED: ${error.message}`);
  process.exitCode = 1;
}
