import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property string pluginDir: ""
  property bool active: false

  signal dismissRequested()

  property bool loading: false
  property bool dismissingAfterCast: false
  property string currentThemeSlug: ""
  property var allThemes: []
  property var filteredThemes: []
  property int selectedIndex: 0
  property real visualIndex: 0
  property int navDirection: 1

  // Persisted plugin preferences & state
  property var favourites: []
  property string sortMode: "name_asc"
  property string previewFit: "cover"
  property string modeFilter: "all"
  property string sourceTab: "all"
  property bool animateCard: true

  // Transient UI state ("none" | "deckBoxes" | "peek")
  property string activeModal: "none"
  property string searchText: ""
  property string colorFilterHex: ""
  property int colorTolerance: 32
  property var wallpaperIndices: ({})
  property bool pendingBoxFocusSearch: false
  property bool pendingBoxColorPopover: false
  property string lastCastSlug: ""
  property var pendingApplyCommand: []

  readonly property var favouritesMap: {
    var m = Object.create(null)
    for (var i = 0; i < favourites.length; i++) m[favourites[i]] = true
    return m
  }

  readonly property string resolvedPluginDir: {
    if (pluginDir) return pluginDir
    var u = String(Qt.resolvedUrl("."))
    if (u.indexOf("file://") === 0) u = u.slice(7)
    return u.replace(/\/$/, "")
  }
  readonly property string helperScript: resolvedPluginDir + "/bin/theme-deck.py"

  readonly property var selectedTheme: (filteredThemes && selectedIndex >= 0 && selectedIndex < filteredThemes.length)
    ? filteredThemes[selectedIndex]
    : null
  readonly property var activeThemeData: {
    if (!currentThemeSlug || !Array.isArray(allThemes)) return null
    for (var i = 0; i < allThemes.length; i++) {
      if (allThemes[i] && allThemes[i].slug === currentThemeSlug) return allThemes[i]
    }
    return null
  }

  readonly property int selectedWallpaperIndex: {
    if (!selectedTheme) return 0
    var idx = wallpaperIndices[selectedTheme.slug]
    return typeof idx === "number" ? idx : 0
  }

  readonly property string activePreviewPath: {
    if (!selectedTheme) return ""
    var wps = selectedTheme.wallpapers || []
    if (wps.length > 0) return wps[((selectedWallpaperIndex % wps.length) + wps.length) % wps.length]
    return selectedTheme.preview || ""
  }

  // ---- Snappy Theme-Synced Arena & Chrome Palette (150ms GPU transitions) ----
  readonly property bool focusedIsLight: !!(selectedTheme && selectedTheme.mode === "light")

  property color focusedBg: (selectedTheme && selectedTheme.colors && selectedTheme.colors.background)
    ? selectedTheme.colors.background : Commons.Color.background
  property color focusedSurface: (selectedTheme && selectedTheme.colors && selectedTheme.colors.surface)
    ? selectedTheme.colors.surface : Qt.tint(focusedBg, Qt.rgba(1, 1, 1, 0.08))
  property color focusedFg: (selectedTheme && selectedTheme.colors && selectedTheme.colors.foreground)
    ? selectedTheme.colors.foreground : Commons.Color.foreground
  property color focusedAccent: (selectedTheme && selectedTheme.colors && selectedTheme.colors.accent)
    ? selectedTheme.colors.accent : Commons.Color.accent

  Behavior on focusedBg      { ColorAnimation { duration: Commons.Style.duration(150); easing.type: Easing.OutCubic } }
  Behavior on focusedSurface { ColorAnimation { duration: Commons.Style.duration(150); easing.type: Easing.OutCubic } }
  Behavior on focusedFg      { ColorAnimation { duration: Commons.Style.duration(150); easing.type: Easing.OutCubic } }
  Behavior on focusedAccent  { ColorAnimation { duration: Commons.Style.duration(150); easing.type: Easing.OutCubic } }

  readonly property color chromeBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.92 : 0.88)
  readonly property color chromeHintBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.88 : 0.82)
  readonly property color chromeOutline: Qt.rgba(focusedAccent.r, focusedAccent.g, focusedAccent.b, focusedIsLight ? 0.58 : 0.52)
  readonly property color chromeFg: focusedFg
  readonly property color chromeMuted: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, 0.72)

  readonly property bool isPeek: activeModal === "peek"
  readonly property int handHeight: Math.round(Math.max(176, Math.min(220, root.height * 0.24)))

  // ---- Directional Sliding Panoramic Wallpaper Backdrop (Double-Buffered) ----
  // Slides incoming/outgoing wallpapers smoothly along `navDirection` with oversized
  // bounds (`+bgSlideDist` per side) so edges never clip or flash black.
  readonly property string bgTargetUrl: DeckModel.fileUrl(activePreviewPath)
  readonly property real bgSlideDist: Math.round(Math.min(160, Math.max(84, root.width * 0.085)))
  property string bgCommittedUrl: ""
  property string bgSourceA: ""
  property string bgSourceB: ""
  property bool bgShowingA: true
  property real bgOffsetA: 0
  property real bgOffsetB: 0
  property real bgOpacityA: 1
  property real bgOpacityB: 0
  property int bgPendingDir: 1

  function startBgSlide(toShowA, dir) {
    bgSlideAnim.stop()
    var d = dir >= 0 ? 1 : -1
    bgShowingA = toShowA
    if (Commons.Style.duration(100) === 0) {
      bgOffsetA = 0
      bgOffsetB = 0
      bgOpacityA = toShowA ? 1 : 0
      bgOpacityB = toShowA ? 0 : 1
      return
    }
    var inKey = toShowA ? "A" : "B"
    var outKey = toShowA ? "B" : "A"
    root["bgOffset" + inKey] = d * bgSlideDist
    root["bgOpacity" + inKey] = 0
    slideInAnim.target = root;  slideInAnim.property = "bgOffset" + inKey;   slideInAnim.from = d * bgSlideDist; slideInAnim.to = 0
    fadeInAnim.target = root;   fadeInAnim.property = "bgOpacity" + inKey;   fadeInAnim.from = 0;                fadeInAnim.to = 1
    slideOutAnim.target = root; slideOutAnim.property = "bgOffset" + outKey; slideOutAnim.from = root["bgOffset" + outKey]; slideOutAnim.to = -d * bgSlideDist
    fadeOutAnim.target = root;  fadeOutAnim.property = "bgOpacity" + outKey; fadeOutAnim.from = root["bgOpacity" + outKey]; fadeOutAnim.to = 0
    bgSlideAnim.restart()
  }

  ParallelAnimation {
    id: bgSlideAnim
    NumberAnimation {
      id: slideInAnim
      duration: Commons.Style.duration(260)
      easing.type: Easing.Bezier
      easing.bezierCurve: Commons.Style.easeOut
    }
    NumberAnimation {
      id: fadeInAnim
      duration: Commons.Style.duration(220)
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      id: slideOutAnim
      duration: Commons.Style.duration(260)
      easing.type: Easing.Bezier
      easing.bezierCurve: Commons.Style.easeOut
    }
    NumberAnimation {
      id: fadeOutAnim
      duration: Commons.Style.duration(220)
      easing.type: Easing.OutCubic
    }
  }

  function checkBackgroundReady() {
    if (!bgCommittedUrl) return
    if (bgShowingA) {
      if (bgSourceA === bgCommittedUrl) {
        if (bgOpacityA < 0.99 && !bgSlideAnim.running) {
          bgOpacityA = 1
          bgOffsetA = 0
          bgOpacityB = 0
        }
        return
      }
      if (bgSourceB === bgCommittedUrl && bgImgB.status === Image.Ready) {
        startBgSlide(false, bgPendingDir)
      }
    } else {
      if (bgSourceB === bgCommittedUrl) {
        if (bgOpacityB < 0.99 && !bgSlideAnim.running) {
          bgOpacityB = 1
          bgOffsetB = 0
          bgOpacityA = 0
        }
        return
      }
      if (bgSourceA === bgCommittedUrl && bgImgA.status === Image.Ready) {
        startBgSlide(true, bgPendingDir)
      }
    }
  }

  function commitBackgroundUrl(url) {
    bgCommittedUrl = url || ""
    bgPendingDir = navDirection
    if (!bgCommittedUrl) {
      bgSlideAnim.stop()
      bgOpacityA = 0
      bgOpacityB = 0
      return
    }
    if (!bgSourceA && !bgSourceB) {
      bgSourceA = bgCommittedUrl
      bgShowingA = true
      bgOffsetA = 0
      bgOpacityA = 1
      bgOpacityB = 0
      return
    }
    if (bgShowingA) {
      if (bgSourceA === bgCommittedUrl) {
        bgSlideAnim.stop()
        bgOffsetA = 0
        bgOpacityA = 1
        bgOpacityB = 0
        return
      }
      bgSourceB = bgCommittedUrl
    } else {
      if (bgSourceB === bgCommittedUrl) {
        bgSlideAnim.stop()
        bgOffsetB = 0
        bgOpacityB = 1
        bgOpacityA = 0
        return
      }
      bgSourceA = bgCommittedUrl
    }
    Qt.callLater(checkBackgroundReady)
  }

  Timer {
    id: bgDebounceTimer
    interval: 35
    repeat: false
    onTriggered: root.commitBackgroundUrl(root.bgTargetUrl)
  }

  onBgTargetUrlChanged: {
    if (!bgTargetUrl) {
      bgDebounceTimer.stop()
      commitBackgroundUrl("")
      return
    }
    if (!bgSourceA && !bgSourceB) {
      commitBackgroundUrl(bgTargetUrl)
    } else {
      bgDebounceTimer.restart()
    }
  }

  property bool snappingVisual: false

  // Silky exponential-out flight curve so cards glide effortlessly between hand and table
  Behavior on visualIndex {
    enabled: !root.snappingVisual
    NumberAnimation {
      id: visualIndexAnim
      duration: Commons.Style.duration(290)
      easing.type: Easing.BezierSpline
      easing.bezierCurve: [0.19, 1.0, 0.22, 1.0, 1.0, 1.0]
    }
  }
  onSelectedIndexChanged: {
    if (!snappingVisual) visualIndex = selectedIndex
  }

  function snapVisualIndex(idx) {
    snappingVisual = true
    visualIndexAnim.stop()
    selectedIndex = idx
    visualIndex = idx
    snappingVisual = false
  }

  Commons.Translations {
    id: i18nStrings
    directory: Qt.resolvedUrl("i18n")
  }

  function t(key, fallback) {
    var val = i18nStrings.t(key)
    return val === key && fallback ? fallback : val
  }

  // Deal animation state (dealing cards out of the left library stack on open & box selection)
  property real dealProgress: 1.0
  property bool dealing: false
  property bool pendingInitialDeal: false

  SequentialAnimation {
    id: dealAnim
    ScriptAction { script: { root.dealing = true; root.dealProgress = 0.0 } }
    NumberAnimation {
      target: root
      property: "dealProgress"
      from: 0.0
      to: 1.0
      duration: Commons.Style.duration(400)
      easing.type: Easing.Linear
    }
    ScriptAction { script: root.dealing = false }
  }

  function triggerDeal() {
    if (Commons.Style.duration(100) === 0 || filteredThemes.length === 0) {
      dealAnim.stop()
      dealing = false
      dealProgress = 1.0
      return
    }
    dealing = true
    dealProgress = 0.0
    dealAnim.restart()
  }

  property bool deckBoxWarm: false

  function openDeckBoxes(focusSearchField, openColorPopover) {
    if (battlefield.casting) return
    pendingBoxFocusSearch = !!focusSearchField
    pendingBoxColorPopover = !!openColorPopover
    deckBoxWarm = true
    activeModal = "deckBoxes"
    if (deckBoxLoader.item) syncDeckBoxOverlay(deckBoxLoader.item)
  }

  function syncDeckBoxOverlay(item) {
    item.openWithState(sourceTab, searchText, colorFilterHex, colorTolerance, modeFilter, sortMode)
    if (pendingBoxColorPopover) item.colorPopoverOpen = true
    var wantSearch = pendingBoxFocusSearch
    pendingBoxFocusSearch = false
    pendingBoxColorPopover = false
    if (wantSearch) Qt.callLater(function() { if (deckBoxLoader.item) deckBoxLoader.item.focusSearch() })
  }

  property bool hasPayloadSourceTab: false

  function prepareOpen(payloadJson) {
    dismissingAfterCast = false
    battlefield.resetCastState()
    dealAnim.stop()
    dealing = false
    dealProgress = 0.0
    if (lastCastSlug) {
      currentThemeSlug = lastCastSlug
      lastCastSlug = ""
    }
    var parsed = null
    if (payloadJson && typeof payloadJson === "string" && payloadJson.length <= 2048) {
      try { parsed = JSON.parse(payloadJson) } catch (e) { parsed = null }
    }
    hasPayloadSourceTab = !!(parsed && typeof parsed.tab === "string" && DeckModel.SOURCE_TABS.indexOf(parsed.tab) !== -1)
    if (hasPayloadSourceTab) {
      sourceTab = parsed.tab
    }
    activeModal = "none"
    if (allThemes.length > 0) {
      // Warm reopen: deal immediately on frame 0 while scanning in the background
      pendingInitialDeal = false
      rebuildDeck("", true)
      triggerDeal()
    } else {
      pendingInitialDeal = true
    }
    runScan()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function prepareClose() {
    launchPendingApply()
    dismissingAfterCast = false
    activeModal = "none"
    deckBoxWarm = false
    pendingInitialDeal = false
    pendingBoxFocusSearch = false
    pendingBoxColorPopover = false
    dealAnim.stop()
    dealing = false
    dealProgress = 1.0
    battlefield.resetCastState()
    if (lastCastSlug) {
      currentThemeSlug = lastCastSlug
      lastCastSlug = ""
    }
    // Release the inactive fullscreen wallpaper buffer while closed to halve idle VRAM
    bgSlideAnim.stop()
    if (bgShowingA) bgSourceB = ""
    else bgSourceA = ""
  }

  // ---- Navigation & Deck Actions ----
  function findSlugIndex(list, slug) {
    if (!slug || !Array.isArray(list)) return -1
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].slug === slug) return i
    }
    return -1
  }

  function rebuildDeck(preserveSlug, snapForDeal) {
    var keepSlug = preserveSlug || (selectedTheme ? selectedTheme.slug : "")
    var next = DeckModel.filterAndSortThemes(allThemes, {
      sourceTab: sourceTab,
      modeFilter: modeFilter,
      searchText: searchText,
      colorFilterHex: colorFilterHex,
      colorTolerance: colorTolerance,
      sortMode: sortMode,
      favourites: favourites
    })
    filteredThemes = next

    if (next.length === 0) {
      snapVisualIndex(0)
      return
    }

    var targetIdx
    if (snapForDeal) {
      var curIdx = findSlugIndex(next, currentThemeSlug)
      if (curIdx >= 0) {
        targetIdx = curIdx
      } else {
        var keepIdx = preserveSlug ? findSlugIndex(next, preserveSlug) : -1
        targetIdx = keepIdx >= 0 ? keepIdx : Math.floor(next.length / 2)
      }
      if (targetIdx !== selectedIndex) navDirection = targetIdx > selectedIndex ? 1 : -1
      snapVisualIndex(targetIdx)
      return
    }

    var found = findSlugIndex(next, keepSlug)
    targetIdx = found >= 0 ? found : Math.min(selectedIndex, next.length - 1)
    if (targetIdx < 0) targetIdx = 0
    if (targetIdx !== selectedIndex) navDirection = targetIdx > selectedIndex ? 1 : -1
    selectedIndex = targetIdx
  }

  function step(delta) {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n === 0) return
    var next = selectedIndex + delta
    if (next < 0) next = 0
    if (next >= n) next = n - 1
    if (next !== selectedIndex) {
      navDirection = next > selectedIndex ? 1 : -1
      selectedIndex = next
    }
  }

  function jumpTo(index) {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n === 0) return
    var clamped = Math.max(0, Math.min(n - 1, index))
    if (clamped !== selectedIndex) {
      navDirection = clamped > selectedIndex ? 1 : -1
      selectedIndex = clamped
    }
  }

  function jumpRandom() {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n <= 1) return
    jumpTo(DeckModel.pickRandomIndex(n, selectedIndex))
  }

  function cycleSortMode() {
    sortMode = DeckModel.cycleInList(DeckModel.SORT_MODES, sortMode)
    rebuildDeck()
    persistState()
  }

  function cyclePreviewFit() {
    previewFit = DeckModel.cycleInList(DeckModel.PREVIEW_FITS, previewFit)
    persistState()
  }

  function isFavouriteSlug(slug) {
    return !!slug && !!favouritesMap[slug]
  }

  function toggleFavourite(slug) {
    var s = slug || (selectedTheme ? selectedTheme.slug : "")
    if (!s) return
    var next = favourites.slice()
    var idx = next.indexOf(s)
    if (idx >= 0) next.splice(idx, 1)
    else next.push(s)
    favourites = next
    if (sourceTab === "favourites") rebuildDeck(s)
    persistState()
  }

  function selectCardWallpaper(index) {
    if (!selectedTheme) return
    var wps = selectedTheme.wallpapers || []
    if (wps.length === 0) return
    var target = Math.max(0, Math.min(wps.length - 1, index))
    var cur = wallpaperIndices[selectedTheme.slug] || 0
    if (target === cur) return
    navDirection = target > cur ? 1 : -1
    var copy = Object.assign({}, wallpaperIndices)
    copy[selectedTheme.slug] = target
    wallpaperIndices = copy
  }

  function cycleCardWallpaper(delta) {
    if (!selectedTheme) return
    var wps = selectedTheme.wallpapers || []
    if (wps.length <= 1) return
    navDirection = delta >= 0 ? 1 : -1
    var cur = wallpaperIndices[selectedTheme.slug] || 0
    var nextIdx = ((cur + delta) % wps.length + wps.length) % wps.length
    var copy = Object.assign({}, wallpaperIndices)
    copy[selectedTheme.slug] = nextIdx
    wallpaperIndices = copy
  }

  function isKnownThemeSlug(slug) {
    if (!slug || !/^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$/.test(slug) || slug.indexOf("..") !== -1) return false
    for (var i = 0; i < allThemes.length; i++) {
      if (allThemes[i] && allThemes[i].slug === slug) return true
    }
    return false
  }

  function launchPendingApply() {
    if (!pendingApplyCommand || pendingApplyCommand.length === 0 || applyProc.running) return
    applyBuf = ""
    applyProc.command = pendingApplyCommand
    pendingApplyCommand = []
    applyProc.running = true
    applyKillTimer.restart()
  }

  function applySelectedTheme() {
    if (!selectedTheme || battlefield.casting || applyProc.running || pendingApplyCommand.length > 0) return
    var slug = selectedTheme.slug
    if (!isKnownThemeSlug(slug)) return
    var wpIdx = wallpaperIndices[slug] || 0
    var wps = selectedTheme.wallpapers || []
    var customWp = (wpIdx > 0 && wpIdx < wps.length) ? wps[wpIdx] : ""
    // Keep opponent's active theme card intact while it dissolves in starlight during cast.
    // Defer omarchy-theme-set until the cast animation finishes so hyprctl reload, shell
    // palette retinting, and background app hooks never stall the 60 FPS cast arc.
    lastCastSlug = slug

    if (!customWp && omarchyPath) {
      pendingApplyCommand = [omarchyPath + "/bin/omarchy-theme-set", slug]
    } else {
      var args = ["/usr/bin/python3", "-I", "-S", helperScript, "apply", slug]
      if (customWp) args.push(customWp)
      pendingApplyCommand = args
    }

    battlefield.playCastAnimation()
  }

  function resetTransientFiltersAfterCast() {
    searchText = ""
    colorFilterHex = ""
    modeFilter = "all"
    persistState()
  }

  Timer {
    id: postCastDismissTimer
    interval: 120
    repeat: false
    onTriggered: {
      root.dismissingAfterCast = false
      root.launchPendingApply()
      root.resetTransientFiltersAfterCast()
      root.dismissRequested()
    }
  }

  // ---- Bounded Subprocess Execution ----
  readonly property int maxScanBytes: 524288
  readonly property int maxReplyBytes: 32768
  property string scanBuf: ""
  property string applyBuf: ""

  function runScan() {
    if (scanProc.running) scanProc.signal(15)
    loading = allThemes.length === 0
    scanBuf = ""
    scanProc.command = ["/usr/bin/python3", "-I", "-S", helperScript, "scan"]
    scanProc.running = true
    scanKillTimer.restart()
  }

  function handleScanOutput(raw) {
    loading = false
    if (!raw) return
    try {
      var doc = JSON.parse(raw)
      if (!doc || !Array.isArray(doc.themes)) return
      var prevCurrentSlug = currentThemeSlug
      currentThemeSlug = String(doc.currentTheme || "")
      if (doc.state) {
        if (Array.isArray(doc.state.favourites)) favourites = doc.state.favourites.slice(0, 256)
        if (DeckModel.SORT_MODES.indexOf(doc.state.sortMode) !== -1) sortMode = doc.state.sortMode
        if (DeckModel.PREVIEW_FITS.indexOf(doc.state.previewFit) !== -1) previewFit = doc.state.previewFit
        if (!hasPayloadSourceTab && DeckModel.SOURCE_TABS.indexOf(doc.state.sourceTab) !== -1) sourceTab = doc.state.sourceTab
        if (typeof doc.state.animateCard === "boolean") animateCard = doc.state.animateCard
      }
      var currentChangedExternally = !!(currentThemeSlug && currentThemeSlug !== prevCurrentSlug)
      var keepSlug = currentChangedExternally ? currentThemeSlug : (selectedTheme ? selectedTheme.slug : currentThemeSlug)
      allThemes = doc.themes.slice(0, 256)
      if (pendingInitialDeal) {
        pendingInitialDeal = false
        rebuildDeck("", true)
        triggerDeal()
      } else {
        rebuildDeck(keepSlug, currentChangedExternally)
      }
      if (bgTargetUrl && !bgCommittedUrl) commitBackgroundUrl(bgTargetUrl)
      Qt.callLater(checkBackgroundReady)
    } catch (e) {
      console.warn("theme-deck: failed to parse scan output:", e)
    }
  }

  Process {
    id: scanProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.scanBuf += chunk
        if (root.scanBuf.length > root.maxScanBytes) {
          scanProc.signal(15)
          root.scanBuf = ""
        }
      }
    }
    onExited: function(code) {
      scanKillTimer.stop()
      var payload = root.scanBuf
      root.scanBuf = ""
      if (code === 0) root.handleScanOutput(payload)
      else root.loading = false
    }
  }

  Timer {
    id: scanKillTimer
    interval: 10000
    repeat: false
    onTriggered: if (scanProc.running) scanProc.signal(9)
  }

  property string pendingStateJson: ""
  function persistState() {
    var payload = JSON.stringify({
      favourites: favourites,
      sortMode: sortMode,
      previewFit: previewFit,
      modeFilter: "all",
      sourceTab: sourceTab,
      animateCard: animateCard
    })
    if (saveStateProc.running) {
      pendingStateJson = payload
      return
    }
    saveStateProc.stdinEnabled = true
    saveStateProc.command = ["/usr/bin/python3", "-I", "-S", helperScript, "save-state"]
    saveStateProc.running = true
    saveStateProc.write(payload)
    saveStateProc.stdinEnabled = false
    saveStateKillTimer.restart()
  }

  Process {
    id: saveStateProc
    stdinEnabled: true
    onExited: function() {
      saveStateKillTimer.stop()
      saveStateProc.stdinEnabled = true
      if (root.pendingStateJson) {
        var next = root.pendingStateJson
        root.pendingStateJson = ""
        saveStateProc.command = ["/usr/bin/python3", "-I", "-S", root.helperScript, "save-state"]
        saveStateProc.running = true
        saveStateProc.write(next)
        saveStateProc.stdinEnabled = false
        saveStateKillTimer.restart()
      }
    }
  }

  Timer {
    id: saveStateKillTimer
    interval: 5000
    repeat: false
    onTriggered: if (saveStateProc.running) saveStateProc.signal(9)
  }

  Process {
    id: applyProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.applyBuf += chunk
        if (root.applyBuf.length > root.maxReplyBytes) { applyProc.signal(15); root.applyBuf = "" }
      }
    }
    onExited: function() {
      applyKillTimer.stop()
      root.applyBuf = ""
    }
  }

  Timer {
    id: applyKillTimer
    interval: 30000
    repeat: false
    onTriggered: if (applyProc.running) applyProc.signal(9)
  }

  Component.onDestruction: {
    if (scanProc.running) scanProc.signal(15)
    if (saveStateProc.running) saveStateProc.signal(15)
    if (applyProc.running) applyProc.signal(15)
  }

  opacity: dismissingAfterCast ? 0 : 1
  Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(85); easing.type: Easing.OutCubic } }

  // ---- 1. DIRECTIONAL SLIDING FULLSCREEN WALLPAPER PREVIEW ----
  Rectangle {
    anchors.fill: parent
    color: root.focusedBg
    clip: true

    Image {
      id: bgImgA
      x: Math.round(-root.bgSlideDist + root.bgOffsetA)
      y: -12
      width: parent.width + root.bgSlideDist * 2
      height: parent.height + 24
      source: root.bgSourceA
      fillMode: root.previewFit === "contain" ? Image.PreserveAspectFit
        : (root.previewFit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop)
      asynchronous: true
      cache: false
      smooth: true
      sourceSize.width: Math.min(1920, Math.max(1280, root.width))
      sourceSize.height: Math.min(1200, Math.max(720, root.height))
      opacity: root.bgOpacityA
      onStatusChanged: root.checkBackgroundReady()
    }

    Image {
      id: bgImgB
      x: Math.round(-root.bgSlideDist + root.bgOffsetB)
      y: -12
      width: parent.width + root.bgSlideDist * 2
      height: parent.height + 24
      source: root.bgSourceB
      fillMode: root.previewFit === "contain" ? Image.PreserveAspectFit
        : (root.previewFit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop)
      asynchronous: true
      cache: false
      smooth: true
      sourceSize.width: Math.min(1920, Math.max(1280, root.width))
      sourceSize.height: Math.min(1200, Math.max(720, root.height))
      opacity: root.bgOpacityB
      onStatusChanged: root.checkBackgroundReady()
    }

    // Theme-tinted atmospheric veil behind the angled playing table (vanishes in Peek mode)
    Rectangle {
      anchors.fill: parent
      opacity: root.isPeek ? 0 : 1
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
      gradient: Gradient {
        GradientStop { position: 0.00; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.50) }
        GradientStop { position: 0.38; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.22) }
        GradientStop { position: 0.74; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.44) }
        GradientStop { position: 1.00; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.84) }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        if (battlefield.casting) return
        if (root.activeModal !== "none") {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        } else {
          root.dismissRequested()
        }
      }
    }
  }

  // ---- 2. KEYBOARD & ULTRA-RESPONSIVE WHEEL HANDLER ----
  FocusScope {
    id: keyCatcher
    anchors.fill: parent
    focus: root.active

    Timer {
      id: wheelResetTimer
      interval: 120
      repeat: false
      onTriggered: wheelHandler.wheelAccum = 0
    }

    WheelHandler {
      id: wheelHandler
      property real wheelAccum: 0
      enabled: (root.activeModal === "none" || root.activeModal === "peek") && !battlefield.casting
      onWheel: function(event) {
        var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
        if (delta === 0) return
        wheelAccum += delta
        wheelResetTimer.restart()
        var steps = Math.trunc(wheelAccum / 36)
        if (steps !== 0) {
          root.step(-steps)
          wheelAccum -= steps * 36
        }
      }
    }

    Keys.onPressed: function(event) {
      if ((deckBoxLoader.item && deckBoxLoader.item.searchHasFocus) || battlefield.casting) return

      if (event.key === Qt.Key_Escape) {
        if (root.activeModal === "deckBoxes") {
          if (deckBoxLoader.item && deckBoxLoader.item.colorPopoverOpen) {
            deckBoxLoader.item.colorPopoverOpen = false
          } else {
            root.activeModal = "none"
            keyCatcher.forceActiveFocus()
          }
        } else if (root.activeModal !== "none") {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        } else {
          root.dismissRequested()
        }
        event.accepted = true
        return
      }

      if (root.activeModal === "deckBoxes") {
        if (!deckBoxLoader.item) return
        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
          deckBoxLoader.item.stepBox(-1); event.accepted = true
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab) {
          deckBoxLoader.item.stepBox(1); event.accepted = true
        } else if (event.key === Qt.Key_Backtab) {
          deckBoxLoader.item.stepBox(-1); event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          deckBoxLoader.item.confirmSelectedBox(); event.accepted = true
        } else if (event.key === Qt.Key_Slash) {
          deckBoxLoader.item.focusSearch(); event.accepted = true
        }
        return
      }

      if (root.activeModal === "peek") {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_P) {
          root.activeModal = "none"; event.accepted = true
        } else if (event.key === Qt.Key_V) {
          root.cyclePreviewFit(); event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
          root.step(-1); event.accepted = true
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
          root.step(1); event.accepted = true
        } else if (event.key === Qt.Key_W || event.key === Qt.Key_BracketRight) {
          root.cycleCardWallpaper(1); event.accepted = true
        } else if (event.key === Qt.Key_BracketLeft) {
          root.cycleCardWallpaper(-1); event.accepted = true
        }
        return
      }

      if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
        root.step(-1); event.accepted = true
      } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
        root.step(1); event.accepted = true
      } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_U || event.key === Qt.Key_PageUp) {
        root.step(-5); event.accepted = true
      } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_D || event.key === Qt.Key_PageDown) {
        root.step(5); event.accepted = true
      } else if (event.key === Qt.Key_Home) {
        root.jumpTo(0); event.accepted = true
      } else if (event.key === Qt.Key_End) {
        root.jumpTo(root.filteredThemes.length - 1); event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.applySelectedTheme(); event.accepted = true
      } else if (event.key === Qt.Key_Space || event.key === Qt.Key_P) {
        root.activeModal = "peek"; event.accepted = true
      } else if (event.key === Qt.Key_V) {
        root.cyclePreviewFit(); event.accepted = true
      } else if (event.key === Qt.Key_W || event.key === Qt.Key_BracketRight) {
        root.cycleCardWallpaper(1); event.accepted = true
      } else if (event.key === Qt.Key_BracketLeft) {
        root.cycleCardWallpaper(-1); event.accepted = true
      } else if (event.key === Qt.Key_F) {
        root.toggleFavourite(); event.accepted = true
      } else if (event.key === Qt.Key_S) {
        root.cycleSortMode(); event.accepted = true
      } else if (event.key === Qt.Key_R) {
        root.jumpRandom(); event.accepted = true
      } else if (event.key === Qt.Key_C) {
        root.openDeckBoxes(false, true)
        event.accepted = true
      } else if (event.key === Qt.Key_Tab) {
        root.openDeckBoxes(false, false)
        event.accepted = true
      } else if (event.key === Qt.Key_Slash) {
        root.openDeckBoxes(true, false)
        event.accepted = true
      }
    }

    // ---- 3. UNIFIED ANGLED 3D MTG ARENA PLAYING TABLE ----
    ArenaBattlefield {
      id: battlefield
      anchors.top: parent.top
      anchors.topMargin: 22
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(parent.width - 64, 1400)
      height: Math.max(460, parent.height - 178)
      opacity: root.isPeek ? 0 : 1
      visible: opacity > 0.01
      z: 10
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

      strings: i18nStrings
      active: root.active && root.activeModal === "none"
      selectedTheme: root.selectedTheme
      activeTheme: root.activeThemeData
      filteredThemes: root.filteredThemes
      activeThemeIsFavourite: !!(root.activeThemeData && root.isFavouriteSlug(root.activeThemeData.slug))
      wallpaperIndex: root.selectedWallpaperIndex
      animateCard: root.animateCard
      dealProgress: root.dealProgress
      loading: root.loading

      focusedBg: root.focusedBg
      focusedSurface: root.focusedSurface
      focusedFg: root.focusedFg
      focusedAccent: root.focusedAccent
      focusedIsLight: root.focusedIsLight
      chromeBg: root.chromeBg
      chromeOutline: root.chromeOutline
      chromeFg: root.chromeFg

      onWallpaperSelected: function(idx) {
        root.selectCardWallpaper(idx)
        keyCatcher.forceActiveFocus()
      }
      onFocusDeckRequested: keyCatcher.forceActiveFocus()
      onDeckStackClicked: root.openDeckBoxes(false, false)
      onCastAnimationFinished: {
        if (Commons.Style.duration(100) === 0) {
          root.launchPendingApply()
          root.resetTransientFiltersAfterCast()
          root.dismissRequested()
        } else {
          root.dismissingAfterCast = true
          postCastDismissTimer.restart()
        }
      }
    }

    // ---- 4. UNIFIED CARD FLIGHT LAYER (Hand <-> Central Angled Playing Table) ----
    // One 15-slot modulo ring buffer continuously arcs cards OUT of the bottom fanned hand
    // onto the angled Summoning Altar and smoothly back into the hand on arrow / wheel input!
    Item {
      id: cardFlightStage
      anchors.fill: parent
      opacity: root.isPeek ? 0 : 1
      visible: opacity > 0.01
      z: 20
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

      // Seat the played card close to the foreground hand so its lower quarter naturally
      // overlaps the top quarter of adjacent hand cards.
      readonly property real altarCenterY: battlefield.y + battlefield.altarCenterY + 34
      readonly property real handCenterY: root.height - Math.round(root.handHeight * 0.44)
      property real castDimFactor: battlefield.casting ? 0.35 : 1.0
      Behavior on castDimFactor {
        NumberAnimation {
          duration: Commons.Style.duration(220)
          easing.type: Easing.OutCubic
        }
      }

      Repeater {
        model: 15
        delegate: MtgThemeCard {
          id: slotCard
          required property int index

          readonly property int slotDeckIndex: {
            var base = Math.round(root.visualIndex)
            var diff = ((index - base) % 15 + 15) % 15
            if (diff > 7) diff -= 15
            return base + diff
          }
          readonly property bool inRange: slotDeckIndex >= 0 && slotDeckIndex < root.filteredThemes.length
          readonly property real signedOffset: slotDeckIndex - root.visualIndex
          readonly property bool isPlayedCard: inRange && slotDeckIndex === root.selectedIndex
          readonly property bool settledOnAltar: Math.abs(signedOffset) < 0.08
          readonly property var xform: DeckModel.cardFlightTransform(
            signedOffset,
            cardFlightStage.width,
            battlefield.playedCardWidth,
            cardFlightStage.altarCenterY,
            cardFlightStage.handCenterY
          )

          readonly property real dealOrder: DeckModel.cardDealOrder(
            slotDeckIndex,
            root.selectedIndex,
            root.filteredThemes.length,
            7
          )
          readonly property real dealDelay: dealOrder * 0.36
          readonly property real rawDeal: root.dealProgress >= 0.999 ? 1.0
            : Math.max(0, Math.min(1, (root.dealProgress - dealDelay) / 0.64))
          readonly property real dealS: rawDeal >= 0.999 ? 1.0
            : rawDeal * rawDeal * rawDeal * (rawDeal * (rawDeal * 6 - 15) + 10)
          readonly property real dealArc: rawDeal >= 0.999 || rawDeal <= 0.001 ? 0.0
            : Math.pow(Math.sin(rawDeal * Math.PI), 1.4) * 56
          readonly property bool dealFaceDown: root.dealProgress < 0.999 && rawDeal < 0.48
          readonly property real dealFlipY: {
            if (root.dealProgress >= 0.999) return 0
            if (rawDeal < 0.18) return 0
            if (rawDeal < 0.48) return ((rawDeal - 0.18) / 0.30) * 90
            if (rawDeal < 0.78) return 90 - ((rawDeal - 0.48) / 0.30) * 90
            return 0
          }
          readonly property real deckOriginX: battlefield.x + battlefield.deckStackScreenX
          readonly property real deckOriginY: battlefield.y + battlefield.deckStackScreenY
          readonly property real targetCenterX: cardFlightStage.width / 2 + xform.x
          readonly property real targetCenterY: xform.centerY + (isPlayedCard ? battlefield.castCardLiftY : 0)

          visible: inRange && xform.visible && (root.dealProgress >= 0.999 || rawDeal > 0.01)
          themeData: inRange ? root.filteredThemes[slotDeckIndex] : null
          deckIndex: inRange ? slotDeckIndex : 0
          deckCount: Math.max(1, root.filteredThemes.length)
          isCentered: isPlayedCard && settledOnAltar && !root.dealing
          isActiveTheme: !!(themeData && themeData.slug === root.currentThemeSlug)
          isFavourite: !!(themeData && root.isFavouriteSlug(themeData.slug))
          wallpaperIndex: (themeData && typeof root.wallpaperIndices[themeData.slug] === "number")
            ? root.wallpaperIndices[themeData.slug] : 0
          animateBob: root.active && root.activeModal === "none" && root.animateCard && isPlayedCard && settledOnAltar && !battlefield.casting && !root.dealing
          showBack: dealFaceDown
          backdropSource: (root.active && root.activeModal === "none" && isPlayedCard && settledOnAltar && !root.dealing) ? battlefield : null
          backdropRect: Qt.rect(slotCard.x - battlefield.x, slotCard.y - battlefield.y, slotCard.width, slotCard.height)

          width: battlefield.playedCardWidth
          height: battlefield.playedCardHeight
          transformOrigin: Item.Center

          x: (deckOriginX + (targetCenterX - deckOriginX) * dealS) - width / 2
          y: (deckOriginY + (targetCenterY - deckOriginY) * dealS - dealArc) - height / 2
          scale: (battlefield.deckStackScreenScale + (xform.scale - battlefield.deckStackScreenScale) * dealS) * (isPlayedCard ? battlefield.castCardScale : 1.0)
          opacity: (isPlayedCard ? xform.opacity : (xform.opacity * cardFlightStage.castDimFactor))
            * (root.dealProgress >= 0.999 ? 1.0 : Math.min(1.0, rawDeal * 5.0))
          z: root.dealing
            ? (isPlayedCard
              ? Math.round(220 + (1.0 - rawDeal) * 40)
              : Math.round(110 + (1.0 - rawDeal) * 60 - Math.abs(signedOffset) * 10))
            : xform.z

          transform: [
            Rotation {
              origin.x: slotCard.width / 2
              origin.y: slotCard.height / 2
              axis { x: 1; y: 0; z: 0 }
              angle: battlefield.tableTiltDeg * (1 - slotCard.dealS) + slotCard.xform.rotX + (slotCard.isPlayedCard ? battlefield.castTiltExtra : 0)
            },
            Rotation {
              origin.x: slotCard.width / 2
              origin.y: slotCard.height / 2
              axis { x: 0; y: 1; z: 0 }
              angle: slotCard.xform.rotY * slotCard.dealS + slotCard.dealFlipY
            },
            Rotation {
              origin.x: slotCard.width / 2
              origin.y: slotCard.height * 0.85
              axis { x: 0; y: 0; z: 1 }
              angle: -10 * (1 - slotCard.dealS) + slotCard.xform.rotZ * slotCard.dealS
            }
          ]

          onCardClicked: {
            if (!inRange || battlefield.casting) return
            if (slotDeckIndex === root.selectedIndex) {
              root.applySelectedTheme()
            } else {
              root.jumpTo(slotDeckIndex)
              keyCatcher.forceActiveFocus()
            }
          }

          onFavouriteToggled: {
            if (themeData && !battlefield.casting) root.toggleFavourite(themeData.slug)
          }
        }
      }
    }

    // ---- 5. PEEK-ONLY HINT PILL (Only shown when the table is hidden in Peek mode) ----
    Rectangle {
      visible: root.isPeek
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 16
      height: 28
      width: Math.min(root.width - 48, peekHintTxt.implicitWidth + 28)
      radius: 14
      color: root.chromeHintBg
      border.width: 1
      border.color: root.chromeOutline
      z: 30

      PlainText {
        id: peekHintTxt
        anchors.centerIn: parent
        text: root.t("peek.hint", "Peek mode · Press Space or Esc to return · V to cycle fit (%1)").arg(root.t("fit." + root.previewFit, root.previewFit))
        color: root.chromeMuted
        font.family: Commons.Style.font.family
        font.pixelSize: 11
      }
    }

    // ---- 5B. LAZY-LOADED FLAT DECK BOX SELECTOR OVERLAY (async load, 0 startup & idle cost) ----
    Loader {
      id: deckBoxLoader
      anchors.fill: parent
      asynchronous: true
      active: root.active && (root.activeModal === "deckBoxes" || root.deckBoxWarm)
      visible: root.activeModal === "deckBoxes"
      z: 280
      onLoaded: root.syncDeckBoxOverlay(item)
      sourceComponent: DeckBoxOverlay {
        anchors.fill: parent
        strings: i18nStrings
        allThemes: root.allThemes
        favourites: root.favourites
        currentThemeSlug: root.currentThemeSlug
        activeSourceTab: root.sourceTab
        draftSearchText: root.searchText
        draftColorHex: root.colorFilterHex
        draftColorTolerance: root.colorTolerance
        draftModeFilter: root.modeFilter
        draftSortMode: root.sortMode
        focusedAccent: root.focusedAccent

        onBoxSelected: function(tabId, search, colorHex, colorTol, mode, sort) {
          var prevSlug = root.selectedTheme ? root.selectedTheme.slug : ""
          root.sourceTab = tabId
          root.searchText = search
          root.colorFilterHex = colorHex
          root.colorTolerance = colorTol
          root.modeFilter = mode
          root.sortMode = sort
          root.activeModal = "none"
          root.rebuildDeck(prevSlug, true)
          root.persistState()
          root.triggerDeal()
          keyCatcher.forceActiveFocus()
        }

        onDismissed: {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        }

        onRandomRequested: {
          root.activeModal = "none"
          root.jumpRandom()
          keyCatcher.forceActiveFocus()
        }

        onSearchBlurred: keyCatcher.forceActiveFocus()
      }
    }
  }
}
