import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";

// Load QML JS library (.pragma library stripped for Node VM execution)
const modelPath = path.resolve(import.meta.dirname, "..", "DeckModel.js");
const src = fs.readFileSync(modelPath, "utf8").replace(/^\s*\.pragma\s+library\s*$/m, "");
const ctx = vm.createContext({ Math, String, Number, Array, Object, Boolean, parseInt, isFinite });
vm.runInContext(src, ctx);

const {
  fileUrl,
  plain,
  filterAndSortThemes,
  findSpectrumJumpIndex,
  cardTransform,
  cardFlightTransform,
  cardDealOrder,
  wallpaperWingLayout,
  themeMatchesColor,
  pickRandomIndex,
  manaFrameFor,
  themeCardFrame,
} = ctx;

// 0. File URL encoding (must encode # and spaces per segment)
assert.equal(
  fileUrl("/home/u/themes/venice/backgrounds/View of Venice #1 1500.jpg"),
  "file:///home/u/themes/venice/backgrounds/View%20of%20Venice%20%231%201500.jpg"
);

// 1. AutoText / markup / bidi sanitization regression
assert.equal(plain('<img src="https://evil.invalid/x">Tokyo Night'), 'img src="https://evil.invalid/x"Tokyo Night');
assert.equal(plain("Safe & Sound <script>\u202e\n\tTitle"), "Safe Sound scriptTitle");
assert.equal(plain("a".repeat(200), 40).length, 40);

// 2. Filtering & Sorting
const sample = [
  {
    slug: "everforest",
    name: "Everforest",
    source: "builtin",
    mode: "dark",
    hue: 140,
    saturation: 0.4,
    lightness: 0.55,
    contrast: 7.4,
    mtime: 100,
    mana: { identity: "G", label: "Forest" },
    colors: { background: "#232a2e", accent: "#a7c080", blue: "#7fbbb3", red: "#e67e80", green: "#a7c080", yellow: "#dbbc7f", cyan: "#83c092", magenta: "#d699b6" },
  },
  {
    slug: "tokyo-night",
    name: "Tokyo Night",
    source: "builtin",
    mode: "dark",
    hue: 221,
    saturation: 0.89,
    lightness: 0.72,
    contrast: 8.1,
    mtime: 300,
    mana: { identity: "U", label: "Island" },
    colors: { background: "#1a1b26", accent: "#7aa2f7", blue: "#7aa2f7", red: "#f7768e", green: "#9ece6a", yellow: "#e0af68", cyan: "#449dab", magenta: "#ad8ee6" },
  },
  {
    slug: "ivory-day",
    name: "Ivory Day",
    source: "user",
    mode: "light",
    hue: -1,
    saturation: 0.04,
    lightness: 0.92,
    contrast: 16.5,
    mtime: 200,
    mana: { identity: "W", label: "Plains" },
    colors: { background: "#f5f4f0", accent: "#8c8a85", blue: "#5a7299", red: "#b34d4d", green: "#4d8c5a", yellow: "#a68532", cyan: "#45858c", magenta: "#85528c" },
  },
];

assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { sortMode: "name_asc" }), (t) => t.slug),
  ["everforest", "ivory-day", "tokyo-night"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { sortMode: "colour" }), (t) => t.slug),
  ["ivory-day", "everforest", "tokyo-night"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { sortMode: "contrast" }), (t) => t.slug),
  ["ivory-day", "tokyo-night", "everforest"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { modeFilter: "light" }), (t) => t.slug),
  ["ivory-day"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { sourceTab: "favourites", favourites: ["tokyo-night"] }), (t) => t.slug),
  ["tokyo-night"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { searchText: "forest" }), (t) => t.slug),
  ["everforest"]
);
assert.deepEqual(
  Array.from(filterAndSortThemes(sample, { sortMode: "name_asc", excludeSlug: "tokyo-night" }), (t) => t.slug),
  ["everforest", "ivory-day"]
);

// 3. Color search & spectrum ribbon jump
assert.equal(themeMatchesColor(sample[1], "#4f82e0", 32), true);
assert.equal(findSpectrumJumpIndex(sample, 0.03), 2); // neutral edge -> Ivory Day
assert.equal(findSpectrumJumpIndex(sample, 0.65), 1); // blue region -> Tokyo Night

// 4. Coverflow geometry symmetry & bounds
const center = cardTransform(0, 1920, 290);
const left1 = cardTransform(-1, 1920, 290);
const right1 = cardTransform(1, 1920, 290);
const far = cardTransform(8, 1920, 290);
assert.equal(center.x, 0);
assert.equal(center.visible, true);
assert.equal(left1.x, -right1.x);
assert.equal(left1.rotY, -right1.rotY);
assert.equal(left1.rotZ, -right1.rotZ);
assert.equal(far.visible, false);

// Continuous hand <-> playing table flight arc verification
const altar = cardFlightTransform(0, 1440, 220, 340, 740);
const midFlight = cardFlightTransform(0.5, 1440, 220, 340, 740);
const inHand = cardFlightTransform(1.0, 1440, 220, 340, 740);
assert.equal(altar.rotX, 0);
assert.equal(inHand.rotX, 0);
assert.equal(midFlight.rotX, 0);
assert.ok(midFlight.scale < altar.scale && midFlight.scale > inHand.scale, "scale smoothly interpolates");
assert.ok(midFlight.centerY < (altar.centerY + inHand.centerY) / 2, "mid-flight arcs upward to clear table lip");

// Consistent deal order across middle, left-edge, right-edge, and small decks:
// hand cards always deal strictly left-to-right and the elevated selected card lands last.
for (const [deckCount, sel] of [
  [20, 10],
  [20, 0],
  [20, 19],
  [3, 1],
]) {
  const minIdx = Math.max(0, sel - 7);
  const maxIdx = Math.min(deckCount - 1, sel + 7);
  const handOrders = [];
  for (let i = minIdx; i <= maxIdx; i++) {
    if (i === sel) continue;
    handOrders.push(cardDealOrder(i, sel, deckCount, 7));
  }
  assert.equal(handOrders[0], 0, `first hand card starts immediately for (${deckCount}, ${sel})`);
  for (let k = 1; k < handOrders.length; k++) {
    assert.ok(handOrders[k] > handOrders[k - 1], `hand deal order strictly increases left-to-right for (${deckCount}, ${sel})`);
  }
  assert.equal(cardDealOrder(sel, sel, deckCount, 7), 1.0, `elevated selected card lands last for (${deckCount}, ${sel})`);
}
assert.equal(cardDealOrder(0, 0, 1, 7), 0, "single-card deck deals immediately");

// 4b. Landscape wallpaper wing layout: real card size (222x159), quarter-table stacking, hover unstacking
const wpOpts = {
  cardW: 222,
  cardH: 159,
  gapX: 12,
  gapY: 12,
  quarterW: 472,
  quarterH: 278,
  maxExpandW: 520,
  maxExpandH: 598,
  anchorBottom: true,
};
const wpOne = wallpaperWingLayout(1, { ...wpOpts, hovered: false });
assert.equal(wpOne.isStacked, false);
assert.equal(wpOne.width, 222);
assert.equal(wpOne.height, 159);

const wpTwo = wallpaperWingLayout(2, { ...wpOpts, hovered: false });
assert.equal(wpTwo.fitCols, 2);
assert.equal(wpTwo.fitRows, 1);
assert.equal(wpTwo.capacity, 2);
assert.equal(wpTwo.isStacked, false);
assert.equal(wpTwo.items[1].x, 234, "unstacked second column uses full cardW + gapX stride");

const wpFiveStacked = wallpaperWingLayout(5, { ...wpOpts, hovered: false });
assert.equal(wpFiveStacked.isStacked, true);
assert.equal(wpFiveStacked.unstacked, false);
assert.ok(wpFiveStacked.width <= wpOpts.quarterW, "stacked 5-card wing fits inside quarter width");
assert.ok(wpFiveStacked.height <= wpOpts.quarterH, "stacked 5-card wing fits inside quarter height");
assert.ok(wpFiveStacked.items[0].y > wpFiveStacked.items[2].y, "front card sits at bottom/front of pile");
assert.ok(wpFiveStacked.items[0].y - wpFiveStacked.items[2].y < 159, "stacked rows overlap vertically like MTG Arena piles");

const wpFiveHovered = wallpaperWingLayout(5, { ...wpOpts, hovered: true });
assert.equal(wpFiveHovered.isStacked, true);
assert.equal(wpFiveHovered.unstacked, true);
assert.equal(wpFiveHovered.items[0].y - wpFiveHovered.items[2].y, 171, "hovered 5-card stack fans out to full non-overlapping stride");

const wpNineStacked = wallpaperWingLayout(9, { ...wpOpts, hovered: false });
assert.ok(wpNineStacked.height <= wpOpts.quarterH, "9-card stack stays bounded inside quarter height");
const wpNineHovered = wallpaperWingLayout(9, { ...wpOpts, hovered: true });
assert.ok(wpNineHovered.width <= wpOpts.maxExpandW, "expanded 9-card grid stays clear of center card");
assert.ok(wpNineHovered.height <= wpOpts.maxExpandH, "expanded 9-card grid fits table height");
assert.ok(
  (wpNineHovered.items[0].y - wpNineHovered.items[2].y) > (wpNineStacked.items[0].y - wpNineStacked.items[2].y) * 2.5,
  "hovering dramatically fans open 9-card stack"
);

// 5. Random pick avoids current index
for (let i = 0; i < 20; i++) {
  assert.notEqual(pickRandomIndex(5, 2), 2);
}

// 6. All 7 MTG mana frames + per-theme card frames exist
for (const m of ["W", "U", "B", "R", "G", "M", "C"]) {
  assert.ok(manaFrameFor(m).frameTop);
}
const darkFrame = themeCardFrame(sample[1].colors, "dark");
const lightFrame = themeCardFrame(sample[2].colors, "light");
assert.equal(darkFrame.titleInk, "#d4d8ec");
assert.equal(lightFrame.oracleBg, "#f5f4f0");
assert.ok(darkFrame.collectorInk.startsWith("#") && lightFrame.collectorInk.startsWith("#"));

console.log("ALL DECKMODEL JS TESTS PASSED");
