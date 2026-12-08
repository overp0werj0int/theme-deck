.pragma library

var SORT_MODES = ["name_asc", "name_desc", "colour", "contrast", "newest", "oldest"]
var PREVIEW_FITS = ["cover", "contain", "stretch"]
var SOURCE_TABS = ["all", "builtin", "user", "favourites"]
var MODE_FILTERS = ["all", "dark", "light"]

// MTG frame palettes keyed by mana identity (W, U, B, R, G, M, C)
var MANA_FRAMES = {
  W: {
    outer: "#141312",
    frameTop: "#ebe3d0",
    frameMid: "#d9ccb2",
    frameBot: "#bfb093",
    plateBg: "#f5efe2",
    plateBorder: "#a89878",
    oracleBg: "#f2eadb",
    titleInk: "#1d1a16",
    bodyInk: "#2b2620",
    mutedInk: "#5e564a",
    pipBg: "#f4edd9",
    pipInk: "#2d2619",
    glow: "#f0d799"
  },
  U: {
    outer: "#111318",
    frameTop: "#274d74",
    frameMid: "#1c3756",
    frameBot: "#12243b",
    plateBg: "#1b2e47",
    plateBorder: "#5b93c9",
    oracleBg: "#132236",
    titleInk: "#e8f2fc",
    bodyInk: "#d3e3f5",
    mutedInk: "#8db0d4",
    pipBg: "#4997d6",
    pipInk: "#091829",
    glow: "#6cb8ff"
  },
  B: {
    outer: "#0e0d10",
    frameTop: "#332c3a",
    frameMid: "#221e27",
    frameBot: "#151218",
    plateBg: "#1e1a24",
    plateBorder: "#6a5c78",
    oracleBg: "#17141c",
    titleInk: "#ece6f2",
    bodyInk: "#d5cde0",
    mutedInk: "#958aa3",
    pipBg: "#7d6b91",
    pipInk: "#120d17",
    glow: "#b08cd9"
  },
  R: {
    outer: "#161110",
    frameTop: "#7a2c24",
    frameMid: "#571e19",
    frameBot: "#381210",
    plateBg: "#3d1815",
    plateBorder: "#cf6855",
    oracleBg: "#291210",
    titleInk: "#fcebe6",
    bodyInk: "#f2d6ce",
    mutedInk: "#cf998c",
    pipBg: "#e35d49",
    pipInk: "#260906",
    glow: "#ff8166"
  },
  G: {
    outer: "#101411",
    frameTop: "#245437",
    frameMid: "#193c27",
    frameBot: "#102619",
    plateBg: "#183323",
    plateBorder: "#57a372",
    oracleBg: "#12261a",
    titleInk: "#e7f7ec",
    bodyInk: "#cde8d5",
    mutedInk: "#8ab899",
    pipBg: "#4fae6f",
    pipInk: "#071f0f",
    glow: "#72d996"
  },
  M: {
    outer: "#14120e",
    frameTop: "#8c7036",
    frameMid: "#665023",
    frameBot: "#403114",
    plateBg: "#382c16",
    plateBorder: "#d9b45b",
    oracleBg: "#261e10",
    titleInk: "#fcf3dc",
    bodyInk: "#f0e1be",
    mutedInk: "#c9b385",
    pipBg: "#e3bd5b",
    pipInk: "#241905",
    glow: "#ffd978"
  },
  C: {
    outer: "#121315",
    frameTop: "#4d525c",
    frameMid: "#363a42",
    frameBot: "#22252b",
    plateBg: "#2a2d33",
    plateBorder: "#8d95a3",
    oracleBg: "#1f2228",
    titleInk: "#eef0f5",
    bodyInk: "#d5dae3",
    mutedInk: "#9aa2b0",
    pipBg: "#9ca4b3",
    pipInk: "#13151a",
    glow: "#b8c4d9"
  }
}

// Curated swatches for Color Search popover (MTG 5 + chromatic wheel + neutral)
var COLOR_SEARCH_SWATCHES = [
  { name: "Crimson", hex: "#e04f5f" },
  { name: "Ember", hex: "#e87e4d" },
  { name: "Gold", hex: "#e0b548" },
  { name: "Lime", hex: "#8ec458" },
  { name: "Forest", hex: "#3fa368" },
  { name: "Teal", hex: "#38a8a0" },
  { name: "Cyan", hex: "#45b7d9" },
  { name: "Cobalt", hex: "#4f82e0" },
  { name: "Indigo", hex: "#7368e0" },
  { name: "Violet", hex: "#a868e0" },
  { name: "Magenta", hex: "#d95fb2" },
  { name: "Rose", hex: "#e06c8e" },
  { name: "Ivory", hex: "#ede6d6" },
  { name: "Slate", hex: "#6e7785" },
  { name: "Obsidian", hex: "#1b1d24" }
]

function fileUrl(absPath) {
  var s = String(absPath || "")
  if (!s) return ""
  var parts = s.split("/")
  for (var i = 0; i < parts.length; i++) {
    parts[i] = encodeURIComponent(parts[i])
  }
  return "file://" + parts.join("/")
}

// Strip markup characters, control characters, and bidi overrides for host-owned sinks.
function plain(value, maxLen) {
  var limit = maxLen > 0 ? maxLen : 120
  var s = String(value === undefined || value === null ? "" : value)
  s = s.replace(/[\x00-\x1f\x7f\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, "")
  s = s.replace(/[<>&]/g, "")
  s = s.replace(/\s+/g, " ").trim()
  if (s.length > limit) s = s.slice(0, limit)
  return s
}

function isValidHex(hex) {
  return typeof hex === "string" && /^#[0-9A-Fa-f]{6}$/.test(hex.trim())
}

function normalizeHex(hex, fallback) {
  var s = String(hex || "").trim()
  if (/^[0-9A-Fa-f]{6}$/.test(s)) s = "#" + s
  return isValidHex(s) ? s.toLowerCase() : (fallback || "#7aa2f7")
}

function hexToRgb(hex) {
  var h = normalizeHex(hex, "#000000").slice(1)
  return {
    r: parseInt(h.slice(0, 2), 16) / 255,
    g: parseInt(h.slice(2, 4), 16) / 255,
    b: parseInt(h.slice(4, 6), 16) / 255
  }
}

function hexToHsl(hex) {
  var rgb = hexToRgb(hex)
  var max = Math.max(rgb.r, rgb.g, rgb.b)
  var min = Math.min(rgb.r, rgb.g, rgb.b)
  var l = (max + min) / 2
  var d = max - min
  var h = 0
  var s = 0
  if (d !== 0) {
    s = d / (1 - Math.abs(2 * l - 1))
    if (max === rgb.r) h = ((rgb.g - rgb.b) / d) % 6
    else if (max === rgb.g) h = (rgb.b - rgb.r) / d + 2
    else h = (rgb.r - rgb.g) / d + 4
    h = Math.round(h * 60)
    if (h < 0) h += 360
  }
  return { h: h % 360, s: s, l: l }
}

function hueDistance(h1, h2) {
  var d = Math.abs(h1 - h2) % 360
  return d > 180 ? 360 - d : d
}

function rgbDistance(hexA, hexB) {
  var a = hexToRgb(hexA)
  var b = hexToRgb(hexB)
  var dr = a.r - b.r
  var dg = a.g - b.g
  var db = a.b - b.b
  return Math.sqrt(dr * dr + dg * dg + db * db)
}

function rgbToHex(r, g, b) {
  function c(v) {
    var n = Math.max(0, Math.min(255, Math.round(v * 255)))
    var s = n.toString(16)
    return s.length < 2 ? "0" + s : s
  }
  return "#" + c(r) + c(g) + c(b)
}

function mixHex(hexA, hexB, t) {
  var a = hexToRgb(hexA)
  var b = hexToRgb(hexB)
  var k = Math.max(0, Math.min(1, Number(t) || 0))
  return rgbToHex(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k)
}

// Build an authentic MTG card frame palette directly from the theme's own colors.
function themeCardFrame(colors, mode) {
  var c = colors || {}
  var bg = normalizeHex(c.background, "#161822")
  var fg = normalizeHex(c.foreground, "#d4d8ec")
  var accent = normalizeHex(c.accent, "#7aa2f7")
  var isLight = mode === "light" || hexToHsl(bg).l > 0.50
  var surface = normalizeHex(c.surface, mixHex(bg, fg, isLight ? 0.08 : 0.12))

  // Ensure surface is visibly distinct from bg when a theme sets them identically
  if (rgbDistance(bg, surface) < 0.04) {
    surface = mixHex(bg, fg, isLight ? 0.10 : 0.12)
  }

  var outer = isLight ? mixHex(fg, bg, 0.16) : mixHex(bg, "#050608", 0.56)
  var collectorInk = isLight ? mixHex(bg, "#ffffff", 0.35) : mixHex(fg, bg, 0.34)
  var frameTop = isLight
    ? mixHex(surface, accent, 0.30)
    : mixHex(surface, accent, 0.38)
  var frameMid = isLight
    ? mixHex(surface, accent, 0.20)
    : mixHex(surface, accent, 0.26)
  var frameBot = isLight
    ? mixHex(mixHex(surface, fg, 0.10), accent, 0.22)
    : mixHex(bg, accent, 0.22)
  var plateBg = isLight
    ? mixHex(bg, "#ffffff", 0.56)
    : mixHex(bg, accent, 0.10)
  var plateBorder = mixHex(accent, fg, isLight ? 0.24 : 0.18)
  var oracleBg = isLight ? bg : mixHex(bg, surface, 0.18)
  var mutedInk = mixHex(fg, bg, 0.30)

  return {
    outer: outer,
    collectorInk: collectorInk,
    frameTop: frameTop,
    frameMid: frameMid,
    frameBot: frameBot,
    plateBg: plateBg,
    plateBorder: plateBorder,
    oracleBg: oracleBg,
    titleInk: fg,
    bodyInk: fg,
    mutedInk: mutedInk,
    glow: accent
  }
}

function manaFrameFor(identity) {
  return MANA_FRAMES[identity] || MANA_FRAMES.U
}

function cycleInList(list, current) {
  var idx = list.indexOf(current)
  return list[(idx + 1 + list.length) % list.length]
}

function themeMatchesColor(theme, targetHex, toleranceDeg) {
  if (!isValidHex(targetHex) || !theme || !theme.colors) return true
  var target = hexToHsl(targetHex)
  var tol = toleranceDeg > 0 ? toleranceDeg : 32
  var roles = ["accent", "blue", "red", "green", "yellow", "cyan", "magenta", "background"]

  // Neutral / grayscale target matches low-saturation palettes with matching luminance
  if (target.s < 0.14) {
    if (theme.hue === -1) {
      var bgL = hexToHsl(theme.colors.background || "#161822").l
      return Math.abs(bgL - target.l) < 0.45
    }
    return rgbDistance(theme.colors.background || "#161822", targetHex) < 0.28 ||
      rgbDistance(theme.colors.accent || "#7aa2f7", targetHex) < 0.28
  }

  for (var i = 0; i < roles.length; i++) {
    var roleHex = theme.colors[roles[i]]
    if (!isValidHex(roleHex)) continue
    var hsl = hexToHsl(roleHex)
    if (hsl.s < 0.15) continue
    // Give accent slightly more generosity since it defines card identity
    var effTol = roles[i] === "accent" ? tol * 1.15 : tol * 0.85
    if (hueDistance(hsl.h, target.h) <= effTol) return true
  }
  return false
}

function filterAndSortThemes(themes, opts) {
  if (!Array.isArray(themes)) return []
  var o = opts || {}
  var tab = o.sourceTab || "all"
  var mode = o.modeFilter || "all"
  var query = String(o.searchText || "").trim().toLowerCase()
  var colorHex = o.colorFilterHex || ""
  var colorTol = o.colorTolerance || 32
  var sortMode = o.sortMode || "name_asc"
  var excludeSlug = String(o.excludeSlug || "").trim()
  var favSet = Object.create(null)
  if (Array.isArray(o.favourites)) {
    for (var f = 0; f < o.favourites.length; f++) favSet[o.favourites[f]] = true
  }

  var out = []
  for (var i = 0; i < themes.length; i++) {
    var t = themes[i]
    if (!t || !t.slug) continue
    if (excludeSlug && t.slug === excludeSlug) continue

    if (tab === "builtin" && t.source !== "builtin") continue
    if (tab === "user" && t.source !== "user") continue
    if (tab === "favourites" && !favSet[t.slug]) continue

    if (mode !== "all" && t.mode !== mode) continue

    if (query) {
      var haystack = (
        String(t.name || "") + " " +
        String(t.slug || "") + " " +
        String(t.source || "") + " " +
        String(t.mode || "") + " " +
        String(t.mana && t.mana.label || "") + " " +
        String(t.mana && t.mana.identity || "") + " " +
        String(t.colors && t.colors.accent || "")
      ).toLowerCase()
      if (haystack.indexOf(query) === -1) continue
    }

    if (colorHex && !themeMatchesColor(t, colorHex, colorTol)) continue

    out.push(t)
  }

  out.sort(function(a, b) {
    if (sortMode === "name_desc") return String(b.name).localeCompare(String(a.name))
    if (sortMode === "colour") {
      // Neutral/monochrome themes sit at the left edge (-1), chromatic themes follow 0..359
      var ha = typeof a.hue === "number" ? a.hue : -1
      var hb = typeof b.hue === "number" ? b.hue : -1
      if (ha !== hb) return ha - hb
      return (b.lightness || 0) - (a.lightness || 0)
    }
    if (sortMode === "contrast") {
      var ca = Number(a.contrast) || 0
      var cb = Number(b.contrast) || 0
      if (cb !== ca) return cb - ca
      return String(a.name).localeCompare(String(b.name))
    }
    if (sortMode === "newest") {
      var ma = Number(a.mtime) || 0
      var mb = Number(b.mtime) || 0
      if (mb !== ma) return mb - ma
      return String(a.name).localeCompare(String(b.name))
    }
    if (sortMode === "oldest") {
      var oa = Number(a.mtime) || 0
      var ob = Number(b.mtime) || 0
      if (oa !== ob) return oa - ob
      return String(a.name).localeCompare(String(b.name))
    }
    return String(a.name).localeCompare(String(b.name))
  })

  return out
}

// Find the best index in `deck` for a clicked position `t` in [0, 1] along the spectrum ribbon.
// t < 0.08 targets neutral/monochrome themes; t >= 0.08 maps linearly to 0..360 deg hue.
function findSpectrumJumpIndex(deck, t) {
  if (!Array.isArray(deck) || deck.length === 0) return -1
  var clamped = Math.max(0, Math.min(1, Number(t) || 0))
  var wantNeutral = clamped < 0.08
  var targetHue = wantNeutral ? -1 : ((clamped - 0.08) / 0.92) * 360

  var bestIdx = 0
  var bestScore = 1e9
  for (var i = 0; i < deck.length; i++) {
    var item = deck[i]
    var h = typeof item.hue === "number" ? item.hue : -1
    var score
    if (wantNeutral) {
      score = h === -1 ? 0 : (100 + (item.saturation || 0) * 100)
    } else if (h === -1) {
      score = 220
    } else {
      score = hueDistance(h, targetHue)
    }
    if (score < bestScore) {
      bestScore = score
      bestIdx = i
    }
  }
  return bestIdx
}

function spectrumPositionForHue(hue) {
  if (typeof hue !== "number" || hue < 0) return 0.04
  return 0.08 + ((hue % 360) / 360) * 0.92
}

function pickRandomIndex(count, currentIndex) {
  if (count <= 0) return 0
  if (count === 1) return 0
  var next = Math.floor(Math.random() * (count - 1))
  if (next >= currentIndex) next += 1
  return next
}

// Unified continuous card flight between the foreground fanned hand and the
// central angled MTG Arena playing table (offset = slotDeckIndex - visualIndex).
// At offset == 0 the card rests parallel (rotX = 22) on the central altar;
// as |offset| moves 0 -> 1 it smoothly arcs down into the hand (and vice versa).
function cardFlightTransform(offset, stageWidth, cardWidth, altarCenterY, handCenterY) {
  var absOff = Math.abs(offset)
  var sign = offset < 0 ? -1 : (offset > 0 ? 1 : 0)
  var maxVisible = 7

  if (absOff > maxVisible + 0.5) {
    return {
      visible: false,
      x: sign * stageWidth * 0.58,
      centerY: handCenterY + 64,
      scale: 0.42,
      rotX: 0,
      rotY: sign * -18,
      rotZ: sign * 12,
      opacity: 0,
      z: 0
    }
  }

  // Hand layout geometry (compact fanned cards scaled to ~0.68 -> 0.48 of the played card).
  // Tighter center gap lets the lowered played card naturally overlap ~1/4 of adjacent hand cards.
  var handSlot1Scale = 0.68
  var handCardW = cardWidth * handSlot1Scale
  var centerGap = handCardW * 0.64
  var baseGap = Math.min(handCardW * 0.70, Math.max(70, (stageWidth * 0.84 - handCardW) / 13.0))

  // Compute hand target pose for |offset| >= 1 (evaluated at clampedEff >= 1)
  var eff = Math.max(1, absOff)
  var extraSteps = eff - 1
  var handX = sign * (centerGap + Math.pow(extraSteps, 0.92) * baseGap * 0.86)
  var handY = handCenterY + Math.pow(eff, 1.32) * 5.2
  var handScale = Math.max(0.48, handSlot1Scale - extraSteps * 0.032)
  var handRotY = sign * -Math.min(18, eff * 3.0)
  var handRotZ = sign * Math.min(11, eff * 1.85)
  var handOpacity = Math.max(0.40, 0.96 - extraSteps * 0.085)

  if (absOff >= 1) {
    return {
      visible: true,
      x: handX,
      centerY: handY,
      scale: handScale,
      rotX: 0,
      rotY: handRotY,
      rotZ: handRotZ,
      opacity: handOpacity,
      z: Math.round(110 - absOff * 10)
    }
  }

  // C2-continuous quintic smootherstep (0 = on altar, 1 = seated in hand slot +-1)
  var u = absOff
  var s = u * u * u * (u * (u * 6 - 15) + 10)
  // Smooth C2 lift arc as the card leaves the hand to clear the front table lip
  var liftArc = Math.pow(Math.sin(u * Math.PI), 1.6) * 28

  return {
    visible: true,
    x: handX * s,
    centerY: altarCenterY + (handY - altarCenterY) * s - liftArc,
    scale: 1.0 + (handScale - 1.0) * s,
    rotX: 0,
    rotY: handRotY * s,
    rotZ: handRotZ * s,
    opacity: 1.0 + (handOpacity - 1.0) * s,
    z: Math.round(220 - u * 110)
  }
}

// Legacy wrapper retained for symmetry tests
function cardTransform(offset, deckWidth, cardWidth) {
  var r = cardFlightTransform(offset, deckWidth, cardWidth, 260, 620)
  return {
    visible: r.visible,
    x: r.x,
    y: r.centerY - 260,
    scale: r.scale,
    rotX: r.rotX,
    rotY: r.rotY,
    rotZ: r.rotZ,
    opacity: r.opacity,
    z: r.z
  }
}

// Compute the bounded window of deck indices around `selectedIndex` to instantiate in the Repeater.
function visibleDeckSlice(deck, selectedIndex, radius) {
  if (!Array.isArray(deck) || deck.length === 0) return []
  var r = radius > 0 ? radius : 6
  var out = []
  var start = Math.max(0, selectedIndex - r)
  var end = Math.min(deck.length - 1, selectedIndex + r)
  for (var i = start; i <= end; i++) {
    out.push({
      deckIndex: i,
      offset: i - selectedIndex,
      theme: deck[i]
    })
  }
  return out
}

// Normalized deal order in [0, 1] for a visible card at `slotDeckIndex`.
// Deals visible hand cards consistently left-to-right, then lands the elevated
// selected card last onto the Summoning Altar regardless of deck position.
function cardDealOrder(slotDeckIndex, selectedIndex, deckCount, maxVisible) {
  if (deckCount <= 1) return 0
  var radius = maxVisible > 0 ? maxVisible : 7
  var minIdx = Math.max(0, selectedIndex - radius)
  var maxIdx = Math.min(deckCount - 1, selectedIndex + radius)
  if (slotDeckIndex < minIdx || slotDeckIndex > maxIdx) return 1
  var totalVisible = maxIdx - minIdx + 1
  if (totalVisible <= 1) return 0
  if (slotDeckIndex === selectedIndex) return 1.0
  var rank = slotDeckIndex < selectedIndex
    ? (slotDeckIndex - minIdx)
    : (slotDeckIndex - minIdx - 1)
  return rank / (totalVisible - 1)
}

// Fixed-size landscape wallpaper card layout with MTG Arena vertical stacking when
// cards exceed the available quarter of the table, and temporary unstacking on hover.
function wallpaperWingLayout(count, opts) {
  var o = opts || {}
  var n = Math.max(0, Math.floor(count || 0))
  var cardW = Math.max(24, Math.round(o.cardW || 130))
  var cardH = Math.max(16, Math.round(o.cardH || 86))
  var gapX = Math.max(0, Math.round(o.gapX !== undefined ? o.gapX : 10))
  var gapY = Math.max(0, Math.round(o.gapY !== undefined ? o.gapY : 10))
  var quarterW = Math.max(cardW, Math.round(o.quarterW || 416))
  var quarterH = Math.max(cardH, Math.round(o.quarterH || 240))
  var maxExpandW = Math.max(quarterW, Math.round(o.maxExpandW || quarterW))
  var maxExpandH = Math.max(quarterH, Math.round(o.maxExpandH || quarterH))
  var hovered = !!o.hovered

  var fitCols = Math.max(1, Math.floor((quarterW + gapX) / (cardW + gapX)))
  var fitRows = Math.max(1, Math.floor((quarterH + gapY) / (cardH + gapY)))
  var capacity = fitCols * fitRows
  var isStacked = n > capacity

  if (n === 0) {
    return {
      cols: 0, rows: 0, fitCols: fitCols, fitRows: fitRows, capacity: capacity,
      isStacked: false, unstacked: false, width: 0, height: 0, items: []
    }
  }

  var cols = 1
  var rows = 1
  var stepX = cardW + gapX
  var stepY = cardH + gapY
  var staggerX = 0
  var unstacked = isStacked && hovered

  if (!isStacked) {
    cols = Math.min(n, fitCols)
    rows = Math.ceil(n / cols)
  } else if (!hovered) {
    // Stacked inside the quarter: vertical MTG Arena card piles in fitCols columns
    cols = fitCols
    rows = Math.ceil(n / cols)
    var maxStackStep = Math.max(16, Math.round(cardH * 0.34))
    var availSpan = Math.max(0, quarterH - cardH)
    stepY = rows > 1 ? Math.max(14, Math.min(maxStackStep, Math.floor(availSpan / (rows - 1)))) : 0
    var maxStagger = rows > 1
      ? Math.floor(Math.max(0, quarterW - ((cols - 1) * stepX + cardW)) / (rows - 1))
      : 0
    staggerX = Math.min(3, maxStagger)
  } else {
    // Temporarily unstacked on hover: fan rows open cleanly inside maxExpandW x maxExpandH
    var maxExpandCols = Math.max(fitCols, Math.floor((maxExpandW + gapX) / (cardW + gapX)))
    cols = fitCols
    rows = Math.ceil(n / cols)
    while (cols < maxExpandCols && (rows * cardH + Math.max(0, rows - 1) * gapY) > maxExpandH) {
      cols++
      rows = Math.ceil(n / cols)
    }
    var fullH = rows * cardH + Math.max(0, rows - 1) * gapY
    if (rows > 1 && fullH > maxExpandH) {
      stepY = Math.max(24, Math.floor((maxExpandH - cardH) / (rows - 1)))
    }
  }

  var rowStaggerSpan = Math.max(0, rows - 1) * staggerX
  var totalW = Math.max(0, cols - 1) * stepX + cardW + rowStaggerSpan
  var totalH = Math.max(0, rows - 1) * stepY + cardH
  var anchorBottom = o.anchorBottom !== undefined ? !!o.anchorBottom : true
  var items = []
  for (var i = 0; i < n; i++) {
    var col = i % cols
    var row = Math.floor(i / cols)
    // When stacked (or bottom-anchored unstacked), keep index 0..cols-1 at the front/bottom
    // of each pile so cards behind peek upward cleanly and front cards stay planted on hover!
    var visualRow = (isStacked && (anchorBottom || !hovered)) ? ((rows - 1) - row) : row
    items.push({
      index: i,
      col: col,
      row: visualRow,
      x: col * stepX + visualRow * staggerX,
      y: visualRow * stepY,
      z: visualRow * cols + col + 1
    })
  }

  return {
    cols: cols,
    rows: rows,
    fitCols: fitCols,
    fitRows: fitRows,
    capacity: capacity,
    isStacked: isStacked,
    unstacked: unstacked,
    width: totalW,
    height: totalH,
    items: items
  }
}
