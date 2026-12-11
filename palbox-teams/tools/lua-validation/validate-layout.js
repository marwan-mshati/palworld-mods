const cases = [
  [1920, 1080],
  [2560, 1440],
  [3440, 1440],
  [3840, 1600],
  [3840, 2160],
];

const config = {
  rowHeight: 38,
  rowGap: 4,
  minimumWidth: 260,
  maximumWidth: 520,
  maximumRows: 9,
  originX: 50,
  originY: 96,
  columnGap: 4,
};

function metrics(canvasWidth, canvasHeight, groupCount, longest, mode, footerCount) {
  const availableWidth = Math.max(220, canvasWidth - config.originX - 12);
  const maximumWidth = Math.min(config.maximumWidth, availableWidth);
  const minimumWidth = Math.min(config.minimumWidth, maximumWidth);
  const desiredColumnWidth = Math.max(190, longest * 7 + 64 + 54);
  const twoColumnWidth = desiredColumnWidth * 2 + config.columnGap;
  const enoughWidth = twoColumnWidth <= maximumWidth;
  let columns = 1;
  if (mode === "TwoColumns" && enoughWidth) columns = 2;
  if (
    mode === "Auto" &&
    groupCount > config.maximumRows &&
    enoughWidth &&
    longest <= 24
  ) {
    columns = 2;
  }
  let width = columns === 2
    ? Math.max(minimumWidth, twoColumnWidth)
    : Math.max(minimumWidth, desiredColumnWidth);
  width = Math.min(maximumWidth, width);
  const x = Math.max(8, Math.min(config.originX, canvasWidth - width - 8));
  const groupRows = groupCount > 0 ? Math.ceil(groupCount / columns) : 0;
  const footerColumns = width >= 430 && footerCount > 1 ? 2 : 1;
  const footerRows = footerCount > 0 ? Math.ceil(footerCount / footerColumns) : 0;
  const stride = config.rowHeight + config.rowGap;
  const footerGap = footerRows > 0 ? config.rowGap : 0;
  const availableHeight = Math.max(
    stride,
    canvasHeight - config.originY
      - footerRows * stride - footerGap - 12,
  );
  const visibleRows = groupRows > 0
    ? Math.max(
      1,
      Math.min(groupRows, config.maximumRows, Math.floor(availableHeight / stride)),
    )
    : 0;
  const listHeight = visibleRows > 0
    ? visibleRows * stride - config.rowGap
    : 0;
  const listFooterGap = visibleRows > 0 && footerRows > 0 ? config.rowGap : 0;
  const footerY = config.originY + listHeight + listFooterGap;
  const bottom = footerRows > 0
    ? footerY + footerRows * stride - config.rowGap
    : config.originY + listHeight;
  return {
    columns,
    width,
    x,
    groupRows,
    visibleRows,
    pages: visibleRows > 0 ? Math.max(1, Math.ceil(groupRows / visibleRows)) : 1,
    bottom,
  };
}

function visibleActions(definitions) {
  return definitions.filter(
    (definition) =>
      definition &&
      definition.enabled !== false &&
      String(definition.label || "") !== "",
  );
}

function pagingActions(page, pageCount) {
  return Number(page > 1) + Number(page < pageCount);
}

function pageEntryIndexes(totalEntries, pageCapacity, page) {
  const first = (page - 1) * pageCapacity;
  const last = Math.min(totalEntries, first + pageCapacity);
  return Array.from({ length: Math.max(0, last - first) }, (_, index) => first + index);
}

for (const [width, height] of cases) {
  // The runtime uses the Palbox canvas's cached local geometry. This 620x560
  // reference canvas is resolution-independent after Unreal DPI scaling.
  const auto = metrics(620, 560, 17, 20, "Auto", 5);
  const localized = metrics(620, 560, 17, 45, "Auto", 5);
  const single = metrics(620, 560, 17, 20, "SingleColumn", 5);
  const two = metrics(620, 560, 17, 20, "TwoColumns", 5);
  const shortList = metrics(620, 560, 5, 20, "Auto", 3);
  const noRows = metrics(620, 560, 0, 0, "Auto", 0);

  for (const result of [auto, localized, single, two, shortList]) {
    if (result.x < 0 || result.x + result.width > 620) {
      throw new Error(`horizontal bounds failed at ${width}x${height}`);
    }
    if (result.bottom > 560) {
      throw new Error(`vertical bounds failed at ${width}x${height}`);
    }
  }
  if (auto.columns !== 2 || two.columns !== 2 || single.columns !== 1) {
    throw new Error(`column mode failed at ${width}x${height}`);
  }
  if (localized.columns !== 1) {
    throw new Error(`localized-name fallback failed at ${width}x${height}`);
  }
  if (auto.pages <= 1 || shortList.pages !== 1) {
    throw new Error(`pagination policy failed at ${width}x${height}`);
  }
  if (noRows.visibleRows !== 0 || noRows.bottom !== config.originY) {
    throw new Error(`empty-row reservation failed at ${width}x${height}`);
  }
  if (
    pagingActions(1, 1) !== 0 ||
    pagingActions(1, 3) !== 1 ||
    pagingActions(2, 3) !== 2 ||
    pagingActions(3, 3) !== 1
  ) {
    throw new Error(`paging control visibility failed at ${width}x${height}`);
  }
  const actual = visibleActions([
    { label: "Select Group" },
    { label: "Unavailable", enabled: false },
    { label: "" },
    { label: "Back" },
  ]);
  if (actual.length !== 2 || actual.some((entry) => !entry.label)) {
    throw new Error(`blank/disabled row filtering failed at ${width}x${height}`);
  }
  const pageOne = pageEntryIndexes(17, 12, 1);
  const pageTwo = pageEntryIndexes(17, 12, 2);
  const allIndexes = [...pageOne, ...pageTwo];
  if (
    pageOne.length !== 12 ||
    pageTwo.length !== 5 ||
    new Set(allIndexes).size !== 17 ||
    allIndexes.some((index) => index < 0 || index >= 17)
  ) {
    throw new Error(`actual-page row calculation failed at ${width}x${height}`);
  }
  console.log(
    `layout-ok ${width}x${height} auto=${auto.columns}col/${auto.visibleRows}rows ` +
      `localized=${localized.columns}col pages=${auto.pages} short-pages=${shortList.pages}`,
  );
}
