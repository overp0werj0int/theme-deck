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

  // Persisted plugin preferences & state
  property var favourites: []
  property string sortMode: "name_asc"
  property string previewFit: "cover"
  property string modeFilter: "all"
  property string sourceTab: "all"
  property bool animateCard: true

  // Transient UI state ("none" | "colorSearch" | "themeCreator" | "peek" | "deleteConfirm")
  property string activeModal: "none"
  property string searchText: ""
  property string colorFilterHex: ""
  property int colorTolerance: 32
  property var wallpaperIndices: ({})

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

  // ---- Snappy Theme-Synced Arena & Chrome Palette (140ms GPU transitions) ----
  readonly property bool focusedIsLight: !!(selectedTheme && selectedTheme.mode === "light")

  property color focusedBg: (selectedTheme && selectedTheme.colors && selectedTheme.colors.background)
    ? selectedTheme.colors.background : Commons.Color.background
  property color focusedSurface: (selectedTheme && selectedTheme.colors && selectedTheme.colors.surface)
    ? selectedTheme.colors.surface : Qt.tint(focusedBg, Qt.rgba(1, 1, 1, 0.08))
  property color focusedFg: (selectedTheme && selectedTheme.colors && selectedTheme.colors.foreground)
    ? selectedTheme.colors.foreground : Commons.Color.foreground
  property color focusedAccent: (selectedTheme && selectedTheme.colors && selectedTheme.colors.accent)
    ? selectedTheme.colors.accent : Commons.Color.accent
  property color focusedRed: (selectedTheme && selectedTheme.colors && selectedTheme.colors.red)
    ? selectedTheme.colors.red : Commons.Color.urgent
  property color focusedYellow: (selectedTheme && selectedTheme.colors && selectedTheme.colors.yellow)
    ? selectedTheme.colors.yellow : Commons.Color.warning
  property color focusedGreen: (selectedTheme && selectedTheme.colors && selectedTheme.colors.green)
    ? selectedTheme.colors.green : "#69d494"

  Behavior on focusedBg      { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedSurface { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedFg      { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedAccent  { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedRed     { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedYellow  { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
  Behavior on focusedGreen   { ColorAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

  readonly property color chromeBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.92 : 0.88)
  readonly property color chromeModalBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, 0.96)
  readonly property color chromeHintBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.88 : 0.82)
  readonly property color chromeSurface: Qt.rgba(focusedSurface.r, focusedSurface.g, focusedSurface.b, focusedIsLight ? 0.92 : 0.82)
  readonly property color chromeOutline: Qt.rgba(focusedAccent.r, focusedAccent.g, focusedAccent.b, focusedIsLight ? 0.58 : 0.52)
  readonly property color chromeSubtleBorder: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, focusedIsLight ? 0.22 : 0.18)
  readonly property color chromeFg: focusedFg
  readonly property color chromeMuted: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, 0.72)
  readonly property color chromePlaceholder: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, 0.48)
  readonly property color chromeAccentFill: Qt.rgba(focusedAccent.r, focusedAccent.g, focusedAccent.b, focusedIsLight ? 0.20 : 0.26)
  readonly property color chromeAccentInk: DeckModel.hexToHsl(focusedAccent.toString()).l > 0.55 ? "#12141a" : "#ffffff"

  readonly property bool isPeek: activeModal === "peek"
  readonly property int cardHeight: Math.round(Math.max(296, Math.min(378, root.height * 0.42)))
  readonly property int cardWidth: Math.round(cardHeight / 1.397)

  // Double-buffered fullscreen background preview with 55ms scrub debounce so rapid wheel/key
  // flicking never clogs Qt's image decode thread pool with skipped intermediate wallpapers.
  readonly property string bgTargetUrl: DeckModel.fileUrl(activePreviewPath)
  property string bgCommittedUrl: ""
  property string bgSourceA: ""
  property string bgSourceB: ""
  property bool bgShowingA: true

  function checkBackgroundReady() {
    if (!bgCommittedUrl) return
    if (bgShowingA && bgImgB.status === Image.Ready && String(bgImgB.source) === bgCommittedUrl) {
      bgShowingA = false
    } else if (!bgShowingA && bgImgA.status === Image.Ready && String(bgImgA.source) === bgCommittedUrl) {
      bgShowingA = true
    }
  }

  function commitBackgroundUrl(url) {
    if (!url) return
    bgCommittedUrl = url
    if (!bgSourceA && !bgSourceB) {
      bgSourceA = url
      bgShowingA = true
      return
    }
    if (bgShowingA) {
      if (bgSourceA === url) return
      bgSourceB = url
    } else {
      if (bgSourceB === url) return
      bgSourceA = url
    }
    Qt.callLater(checkBackgroundReady)
  }

  Timer {
    id: bgDebounceTimer
    interval: 55
    repeat: false
    onTriggered: root.commitBackgroundUrl(root.bgTargetUrl)
  }

  onBgTargetUrlChanged: {
    if (!bgTargetUrl) return
    if (!bgSourceA && !bgSourceB) {
      commitBackgroundUrl(bgTargetUrl)
    } else {
      bgDebounceTimer.restart()
    }
  }

  // Crisp 125ms glide for ultra-responsive keyboard hold and mouse wheel flicks
  Behavior on visualIndex {
    NumberAnimation {
      duration: Commons.Style.duration(125)
      easing.type: Easing.OutCubic
    }
  }
  onSelectedIndexChanged: visualIndex = selectedIndex

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function t(key, fallback) {
    var val = strings.t(key)
    return val === key && fallback ? fallback : val
  }

  function prepareOpen(payloadJson) {
    dismissingAfterCast = false
    battlefield.resetCastState()
    var parsed = null
    if (payloadJson && typeof payloadJson === "string" && payloadJson.length <= 2048) {
      try { parsed = JSON.parse(payloadJson) } catch (e) { parsed = null }
    }
    if (parsed && typeof parsed.tab === "string" && DeckModel.SOURCE_TABS.indexOf(parsed.tab) !== -1) {
      sourceTab = parsed.tab
    }
    activeModal = "none"
    runScan()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function prepareClose() {
    dismissingAfterCast = false
    activeModal = "none"
    battlefield.blurSearch()
    battlefield.resetCastState()
  }

  // ---- Navigation & Deck Actions ----
  function rebuildDeck(preserveSlug) {
    var keepSlug = preserveSlug || (selectedTheme ? selectedTheme.slug : currentThemeSlug)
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
      selectedIndex = 0
      visualIndex = 0
      return
    }

    var found = -1
    if (keepSlug) {
      for (var i = 0; i < next.length; i++) {
        if (next[i].slug === keepSlug) { found = i; break }
      }
    }
    var targetIdx = found >= 0 ? found : Math.min(selectedIndex, next.length - 1)
    if (targetIdx < 0) targetIdx = 0
    selectedIndex = targetIdx
  }

  function step(delta) {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n === 0) return
    var next = selectedIndex + delta
    if (next < 0) next = 0
    if (next >= n) next = n - 1
    selectedIndex = next
  }

  function jumpTo(index) {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n === 0) return
    selectedIndex = Math.max(0, Math.min(n - 1, index))
  }

  function jumpRandom() {
    if (battlefield.casting) return
    var n = filteredThemes.length
    if (n <= 1) return
    selectedIndex = DeckModel.pickRandomIndex(n, selectedIndex)
  }

  function jumpSpectrum(normPos) {
    if (battlefield.casting) return
    var idx = DeckModel.findSpectrumJumpIndex(filteredThemes, normPos)
    if (idx >= 0) selectedIndex = idx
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

  function cycleSourceTab() {
    sourceTab = DeckModel.cycleInList(DeckModel.SOURCE_TABS, sourceTab)
    rebuildDeck()
    persistState()
  }

  function setSourceTab(tab) {
    if (DeckModel.SOURCE_TABS.indexOf(tab) === -1) return
    sourceTab = tab
    rebuildDeck()
    persistState()
  }

  function setModeFilter(mode) {
    if (DeckModel.MODE_FILTERS.indexOf(mode) === -1) return
    modeFilter = mode
    rebuildDeck()
    persistState()
  }

  function isFavouriteSlug(slug) {
    return !!slug && favourites.indexOf(slug) !== -1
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

  function cycleCardWallpaper(delta) {
    if (!selectedTheme) return
    var wps = selectedTheme.wallpapers || []
    if (wps.length <= 1) return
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

  // Kick off omarchy-theme-set IMMEDIATELY while playing the ~300ms card-slam cast animation!
  function applySelectedTheme() {
    if (!selectedTheme || battlefield.casting || applyProc.running) return
    var slug = selectedTheme.slug
    if (!isKnownThemeSlug(slug)) return
    var wpIdx = wallpaperIndices[slug] || 0
    var wps = selectedTheme.wallpapers || []
    var customWp = (wpIdx > 0 && wpIdx < wps.length) ? wps[wpIdx] : ""
    currentThemeSlug = slug
    applyBuf = ""

    // Fast path: invoke omarchy-theme-set directly via argv array (zero Python startup latency!)
    if (!customWp && omarchyPath) {
      applyProc.command = [omarchyPath + "/bin/omarchy-theme-set", slug]
    } else {
      var args = ["/usr/bin/python3", "-I", "-S", helperScript, "apply", slug]
      if (customWp) args.push(customWp)
      applyProc.command = args
    }
    applyProc.running = true
    applyKillTimer.restart()

    // Play the quick card-onto-table cast animation concurrently with the theme switch
    battlefield.playCastAnimation()
  }

  Timer {
    id: postCastDismissTimer
    interval: 85
    repeat: false
    onTriggered: {
      root.dismissingAfterCast = false
      root.dismissRequested()
    }
  }

  // ---- Bounded Subprocess Execution ----
  readonly property int maxScanBytes: 524288
  readonly property int maxReplyBytes: 32768
  property string scanBuf: ""
  property string applyBuf: ""
  property string createBuf: ""
  property string deleteBuf: ""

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
      currentThemeSlug = String(doc.currentTheme || "")
      if (doc.state) {
        if (Array.isArray(doc.state.favourites)) favourites = doc.state.favourites.slice(0, 256)
        if (DeckModel.SORT_MODES.indexOf(doc.state.sortMode) !== -1) sortMode = doc.state.sortMode
        if (DeckModel.PREVIEW_FITS.indexOf(doc.state.previewFit) !== -1) previewFit = doc.state.previewFit
        if (DeckModel.MODE_FILTERS.indexOf(doc.state.modeFilter) !== -1) modeFilter = doc.state.modeFilter
        if (typeof doc.state.animateCard === "boolean") animateCard = doc.state.animateCard
      }
      var keepSlug = selectedTheme ? selectedTheme.slug : currentThemeSlug
      allThemes = doc.themes.slice(0, 256)
      rebuildDeck(keepSlug)
      if (bgTargetUrl && !bgCommittedUrl) commitBackgroundUrl(bgTargetUrl)
      Qt.callLater(checkBackgroundReady)
    } catch (e) {
      console.warn("mtg-theme-switcher: failed to parse scan output:", e)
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
      modeFilter: modeFilter,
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

  function submitCreateTheme(spec) {
    if (createProc.running) return
    createBuf = ""
    createProc.stdinEnabled = true
    createProc.command = ["/usr/bin/python3", "-I", "-S", helperScript, "create-theme"]
    createProc.running = true
    createProc.write(JSON.stringify(spec))
    createProc.stdinEnabled = false
    createKillTimer.restart()
  }

  Process {
    id: createProc
    stdinEnabled: true
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.createBuf += chunk
        if (root.createBuf.length > root.maxReplyBytes) { createProc.signal(15); root.createBuf = "" }
      }
    }
    onExited: function(code) {
      createKillTimer.stop()
      createProc.stdinEnabled = true
      var raw = root.createBuf
      root.createBuf = ""
      themeCreatorModal.saving = false
      if (code !== 0 || !raw) {
        themeCreatorModal.errorMessage = root.t("creator.errorSave", "Could not save theme.")
        return
      }
      try {
        var res = JSON.parse(raw)
        if (res.ok && res.slug) {
          root.activeModal = "none"
          root.sourceTab = "all"
          root.modeFilter = "all"
          root.searchText = ""
          root.colorFilterHex = ""
          root.currentThemeSlug = res.slug
          root.runScan()
          Qt.callLater(function() { keyCatcher.forceActiveFocus() })
        } else if (res.error === "exists") {
          themeCreatorModal.errorMessage = root.t("creator.errorExists", "A theme with this name already exists.")
        } else {
          themeCreatorModal.errorMessage = root.t("creator.errorName", "Enter a name with letters or numbers (2-40 chars).")
        }
      } catch (e) {
        themeCreatorModal.errorMessage = root.t("creator.errorSave", "Could not save theme.")
      }
    }
  }

  Timer {
    id: createKillTimer
    interval: 15000
    repeat: false
    onTriggered: if (createProc.running) createProc.signal(9)
  }

  function confirmDeleteSelected() {
    if (!selectedTheme || !selectedTheme.deletable || deleteProc.running) return
    deleteBuf = ""
    deleteProc.command = ["/usr/bin/python3", "-I", "-S", helperScript, "delete-theme", selectedTheme.slug]
    deleteProc.running = true
    deleteKillTimer.restart()
  }

  Process {
    id: deleteProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.deleteBuf += chunk
        if (root.deleteBuf.length > root.maxReplyBytes) { deleteProc.signal(15); root.deleteBuf = "" }
      }
    }
    onExited: function() {
      deleteKillTimer.stop()
      root.deleteBuf = ""
      root.activeModal = "none"
      root.runScan()
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
  }

  Timer {
    id: deleteKillTimer
    interval: 10000
    repeat: false
    onTriggered: if (deleteProc.running) deleteProc.signal(9)
  }

  Component.onDestruction: {
    if (scanProc.running) scanProc.signal(15)
    if (saveStateProc.running) saveStateProc.signal(15)
    if (applyProc.running) applyProc.signal(15)
    if (createProc.running) createProc.signal(15)
    if (deleteProc.running) deleteProc.signal(15)
  }

  // Smooth fade-out after card-cast animation finishes
  opacity: dismissingAfterCast ? 0 : 1
  Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(85); easing.type: Easing.OutCubic } }

  // ---- 1. LIVE FULLSCREEN WALLPAPER PREVIEW (Double-Buffered) ----
  Rectangle {
    anchors.fill: parent
    color: root.focusedBg

    Image {
      id: bgImgA
      anchors.fill: parent
      source: root.bgSourceA
      fillMode: root.previewFit === "contain" ? Image.PreserveAspectFit
        : (root.previewFit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop)
      asynchronous: true
      cache: true
      smooth: true
      sourceSize.width: Math.min(1920, Math.max(1280, root.width))
      sourceSize.height: Math.min(1200, Math.max(720, root.height))
      opacity: root.bgShowingA ? 1 : 0
      onStatusChanged: root.checkBackgroundReady()
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(170); easing.type: Easing.OutCubic } }
    }

    Image {
      id: bgImgB
      anchors.fill: parent
      source: root.bgSourceB
      fillMode: root.previewFit === "contain" ? Image.PreserveAspectFit
        : (root.previewFit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop)
      asynchronous: true
      cache: true
      smooth: true
      sourceSize.width: Math.min(1920, Math.max(1280, root.width))
      sourceSize.height: Math.min(1200, Math.max(720, root.height))
      opacity: root.bgShowingA ? 0 : 1
      onStatusChanged: root.checkBackgroundReady()
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(170); easing.type: Easing.OutCubic } }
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
    focus: root.active && root.activeModal !== "themeCreator"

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
          root.step(steps > 0 ? -steps : -steps)
          wheelAccum -= steps * 36
        }
      }
    }

    Keys.onPressed: function(event) {
      if (battlefield.searchHasFocus || battlefield.casting) return

      if (event.key === Qt.Key_Escape) {
        if (root.activeModal !== "none") {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        } else if (root.searchText || root.colorFilterHex) {
          root.searchText = ""
          root.colorFilterHex = ""
          root.rebuildDeck()
        } else {
          root.dismissRequested()
        }
        event.accepted = true
        return
      }

      if (root.activeModal === "themeCreator") return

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
        root.activeModal = (root.activeModal === "colorSearch" ? "none" : "colorSearch")
        event.accepted = true
      } else if (event.key === Qt.Key_N) {
        root.activeModal = "themeCreator"
        themeCreatorModal.resetForm()
        event.accepted = true
      } else if (event.key === Qt.Key_Tab) {
        root.cycleSourceTab(); event.accepted = true
      } else if (event.key === Qt.Key_Slash) {
        battlefield.focusSearch()
        event.accepted = true
      }
    }

    // ---- 3. UNIFIED ANGLED 3D MTG ARENA PLAYING TABLE (Includes Topbar & Bottom Keybar!) ----
    ArenaBattlefield {
      id: battlefield
      anchors.top: parent.top
      anchors.topMargin: 28
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(parent.width - 72, 1380)
      height: Math.max(430, parent.height - handStage.height - 46)
      opacity: root.isPeek ? 0 : 1
      visible: opacity > 0.01
      z: 10
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

      strings: strings
      selectedTheme: root.selectedTheme
      filteredThemes: root.filteredThemes
      selectedIndex: root.selectedIndex
      currentThemeSlug: root.currentThemeSlug
      isFavourite: !!(root.selectedTheme && root.isFavouriteSlug(root.selectedTheme.slug))
      wallpaperIndex: root.selectedWallpaperIndex
      animateCard: root.animateCard
      loading: root.loading
      isPeek: root.isPeek
      previewFit: root.previewFit

      searchText: root.searchText
      colorFilterHex: root.colorFilterHex
      sourceTab: root.sourceTab
      modeFilter: root.modeFilter
      sortMode: root.sortMode
      activeModal: root.activeModal

      focusedBg: root.focusedBg
      focusedSurface: root.focusedSurface
      focusedFg: root.focusedFg
      focusedAccent: root.focusedAccent
      focusedRed: root.focusedRed
      focusedYellow: root.focusedYellow
      focusedGreen: root.focusedGreen
      focusedIsLight: root.focusedIsLight
      chromeBg: root.chromeBg
      chromeSurface: root.chromeSurface
      chromeOutline: root.chromeOutline
      chromeSubtleBorder: root.chromeSubtleBorder
      chromeFg: root.chromeFg
      chromeMuted: root.chromeMuted
      chromePlaceholder: root.chromePlaceholder
      chromeAccentFill: root.chromeAccentFill
      chromeAccentInk: root.chromeAccentInk

      onSearchEdited: function(text) {
        root.searchText = text
        root.rebuildDeck()
      }
      onSearchCleared: {
        root.searchText = ""
        root.rebuildDeck()
        keyCatcher.forceActiveFocus()
      }
      onSearchSubmitted: keyCatcher.forceActiveFocus()
      onColorSearchToggled: root.activeModal = (root.activeModal === "colorSearch" ? "none" : "colorSearch")
      onSourceTabSelected: function(tab) {
        root.setSourceTab(tab)
        keyCatcher.forceActiveFocus()
      }
      onModeFilterSelected: function(mode) {
        root.setModeFilter(mode)
        keyCatcher.forceActiveFocus()
      }
      onSortCycled: {
        root.cycleSortMode()
        keyCatcher.forceActiveFocus()
      }
      onRandomRequested: {
        root.jumpRandom()
        keyCatcher.forceActiveFocus()
      }
      onForgeRequested: {
        root.activeModal = "themeCreator"
        themeCreatorModal.resetForm()
      }
      onDismissRequested: root.dismissRequested()
      onSpectrumJumpRequested: function(pos) {
        root.jumpSpectrum(pos)
        keyCatcher.forceActiveFocus()
      }
      onFavouriteToggled: root.toggleFavourite()
      onApplyRequested: root.applySelectedTheme()
      onWallpaperCycled: function(delta) { root.cycleCardWallpaper(delta) }
      onPeekRequested: root.activeModal = "peek"
      onDeleteRequested: root.activeModal = "deleteConfirm"
      onFocusDeckRequested: keyCatcher.forceActiveFocus()
      onCastAnimationFinished: {
        if (Commons.Style.duration(100) === 0) {
          root.dismissRequested()
        } else {
          root.dismissingAfterCast = true
          postCastDismissTimer.restart()
        }
      }
    }

    // ---- 4. COMPACT FANNED HAND ALONG THE FOREGROUND ----
    Item {
      id: handStage
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 8
      height: Math.round(root.cardHeight * 0.56) + 12
      opacity: root.isPeek ? 0 : (battlefield.casting ? 0.35 : 1)
      visible: opacity > 0.01
      z: 20
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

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
          readonly property var xform: DeckModel.cardTransform(signedOffset, handStage.width, root.cardWidth)

          visible: inRange && xform.visible && Math.abs(signedOffset) > 0.12
          themeData: inRange ? root.filteredThemes[slotDeckIndex] : null
          deckIndex: inRange ? slotDeckIndex : 0
          deckCount: Math.max(1, root.filteredThemes.length)
          isCentered: false
          isActiveTheme: !!(themeData && themeData.slug === root.currentThemeSlug)
          isFavourite: !!(themeData && root.isFavouriteSlug(themeData.slug))
          wallpaperIndex: (themeData && typeof root.wallpaperIndices[themeData.slug] === "number")
            ? root.wallpaperIndices[themeData.slug] : 0
          animateBob: false

          width: root.cardWidth
          height: root.cardHeight
          transformOrigin: Item.Top
          x: Math.round((handStage.width - width) / 2 + xform.x)
          y: Math.round(4 + xform.y)
          scale: xform.scale
          opacity: xform.opacity
          z: xform.z

          transform: [
            Rotation {
              origin.x: slotCard.width / 2
              origin.y: slotCard.height / 2
              axis { x: 0; y: 1; z: 0 }
              angle: slotCard.xform.rotY
            },
            Rotation {
              origin.x: slotCard.width / 2
              origin.y: slotCard.height * 0.9
              axis { x: 0; y: 0; z: 1 }
              angle: slotCard.xform.rotZ
            }
          ]

          onCardClicked: {
            if (!inRange) return
            root.jumpTo(slotDeckIndex)
            keyCatcher.forceActiveFocus()
          }

          onFavouriteToggled: {
            if (themeData) root.toggleFavourite(themeData.slug)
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

    // ---- 6. COLOR SEARCH POPOVER ----
    ColorSearchPopover {
      id: colorSearchPopover
      visible: root.activeModal === "colorSearch"
      anchors.top: battlefield.top
      anchors.left: battlefield.left
      anchors.topMargin: 86
      anchors.leftMargin: 84
      z: 300
      strings: strings
      activeHex: root.colorFilterHex
      tolerance: root.colorTolerance
      bgColor: root.chromeModalBg
      surfaceColor: root.chromeSurface
      outlineColor: root.chromeOutline
      subtleBorderColor: root.chromeSubtleBorder
      fgColor: root.chromeFg
      mutedColor: root.chromeMuted
      accentColor: root.focusedAccent
      accentFillColor: root.chromeAccentFill
      urgentColor: root.focusedRed
      onColorSelected: function(hex) {
        root.colorFilterHex = hex
        root.rebuildDeck()
      }
      onToleranceSelected: function(deg) {
        root.colorTolerance = deg
        if (root.colorFilterHex) root.rebuildDeck()
      }
      onCleared: {
        root.colorFilterHex = ""
        root.rebuildDeck()
      }
      onCloseRequested: {
        root.activeModal = "none"
        keyCatcher.forceActiveFocus()
      }
    }

    // ---- 7. CUSTOM THEME CREATOR MODAL ----
    Rectangle {
      visible: root.activeModal === "themeCreator"
      anchors.fill: parent
      color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.56)
      z: 400

      MouseArea {
        anchors.fill: parent
        onClicked: {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        }
      }

      ThemeCreatorModal {
        id: themeCreatorModal
        anchors.centerIn: parent
        strings: strings
        existingThemes: root.allThemes
        activeWallpaperPath: root.activePreviewPath
        bgColor: root.chromeModalBg
        surfaceColor: root.chromeSurface
        outlineColor: root.chromeOutline
        subtleBorderColor: root.chromeSubtleBorder
        fgColor: root.chromeFg
        mutedColor: root.chromeMuted
        placeholderColor: root.chromePlaceholder
        accentColor: root.focusedAccent
        accentFillColor: root.chromeAccentFill
        accentInkColor: root.chromeAccentInk
        urgentColor: root.focusedRed
        onCreateRequested: function(spec) { root.submitCreateTheme(spec) }
        onCloseRequested: {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        }
      }
    }

    // ---- 8. DELETE FORGED THEME CONFIRMATION DIALOG ----
    Rectangle {
      visible: root.activeModal === "deleteConfirm" && root.selectedTheme !== null
      anchors.fill: parent
      color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.56)
      z: 450

      MouseArea {
        anchors.fill: parent
        onClicked: {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        }
      }

      Rectangle {
        anchors.centerIn: parent
        width: 360
        height: delCol.implicitHeight + 32
        radius: 14
        color: root.chromeModalBg
        border.width: 1
        border.color: root.focusedRed

        MouseArea { anchors.fill: parent }

        Column {
          id: delCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: 16
          spacing: 12

          PlainText {
            text: root.t("delete.confirmTitle", "Delete forged theme?")
            color: root.chromeFg
            font.family: "Noto Serif"
            font.pixelSize: 15
            font.bold: true
          }

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.t("delete.confirmBody", "Remove %1 from ~/.config/omarchy/themes/?").arg(root.selectedTheme ? root.selectedTheme.name : "")
            color: root.chromeMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          Row {
            anchors.right: parent.right
            spacing: 8

            Rectangle {
              height: 30
              width: delCancelTxt.implicitWidth + 22
              radius: 7
              color: root.chromeSurface
              border.width: 1
              border.color: root.chromeSubtleBorder

              PlainText {
                id: delCancelTxt
                anchors.centerIn: parent
                text: root.t("action.cancel", "Cancel")
                color: root.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 12
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.activeModal = "none"
                  keyCatcher.forceActiveFocus()
                }
              }
            }

            Rectangle {
              height: 30
              width: delConfirmTxt.implicitWidth + 22
              radius: 7
              color: root.focusedRed

              PlainText {
                id: delConfirmTxt
                anchors.centerIn: parent
                text: root.t("action.delete", "Delete")
                color: DeckModel.hexToHsl(root.focusedRed.toString()).l > 0.55 ? "#12141a" : "#ffffff"
                font.family: Commons.Style.font.family
                font.pixelSize: 12
                font.bold: true
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.confirmDeleteSelected()
              }
            }
          }
        }
      }
    }
  }
}
