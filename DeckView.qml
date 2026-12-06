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

  // ---- Live Theme-Synced Chrome Palette (morphs smoothly as you browse cards) ----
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

  Behavior on focusedBg      { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedSurface { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedFg      { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedAccent  { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedRed     { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedYellow  { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
  Behavior on focusedGreen   { ColorAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }

  readonly property color chromeBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.92 : 0.88)
  readonly property color chromeModalBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, 0.96)
  readonly property color chromeHintBg: Qt.rgba(focusedBg.r, focusedBg.g, focusedBg.b, focusedIsLight ? 0.88 : 0.82)
  readonly property color chromeSurface: Qt.rgba(focusedSurface.r, focusedSurface.g, focusedSurface.b, focusedIsLight ? 0.92 : 0.82)
  readonly property color chromeOutline: Qt.rgba(focusedAccent.r, focusedAccent.g, focusedAccent.b, focusedIsLight ? 0.58 : 0.50)
  readonly property color chromeSubtleBorder: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, focusedIsLight ? 0.22 : 0.18)
  readonly property color chromeFg: focusedFg
  readonly property color chromeMuted: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, 0.72)
  readonly property color chromePlaceholder: Qt.rgba(focusedFg.r, focusedFg.g, focusedFg.b, 0.48)
  readonly property color chromeAccentFill: Qt.rgba(focusedAccent.r, focusedAccent.g, focusedAccent.b, focusedIsLight ? 0.20 : 0.26)
  readonly property color chromeAccentInk: DeckModel.hexToHsl(focusedAccent.toString()).l > 0.55 ? "#12141a" : "#ffffff"

  readonly property bool isPeek: activeModal === "peek"
  readonly property int cardHeight: Math.round(Math.max(320, Math.min(436, root.height * 0.44)))
  readonly property int cardWidth: Math.round(cardHeight / 1.397)

  // Double-buffered fullscreen background preview (zero flicker, race-free)
  readonly property string bgTargetUrl: DeckModel.fileUrl(activePreviewPath)
  property string bgSourceA: ""
  property string bgSourceB: ""
  property bool bgShowingA: true

  function checkBackgroundReady() {
    if (!bgTargetUrl) return
    if (bgShowingA && bgImgB.status === Image.Ready && String(bgImgB.source) === bgTargetUrl) {
      bgShowingA = false
    } else if (!bgShowingA && bgImgA.status === Image.Ready && String(bgImgA.source) === bgTargetUrl) {
      bgShowingA = true
    }
  }

  onBgTargetUrlChanged: {
    if (!bgTargetUrl) return
    if (!bgSourceA && !bgSourceB) {
      bgSourceA = bgTargetUrl
      bgShowingA = true
      return
    }
    if (bgShowingA) {
      if (bgSourceA === bgTargetUrl) return
      bgSourceB = bgTargetUrl
    } else {
      if (bgSourceB === bgTargetUrl) return
      bgSourceA = bgTargetUrl
    }
    Qt.callLater(checkBackgroundReady)
  }

  Behavior on visualIndex {
    NumberAnimation {
      duration: Commons.Style.duration(220)
      easing.type: Easing.Bezier
      easing.bezierCurve: Commons.Style.easeOut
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
    activeModal = "none"
    searchInput.focus = false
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
    var n = filteredThemes.length
    if (n === 0) return
    var next = selectedIndex + delta
    if (next < 0) next = 0
    if (next >= n) next = n - 1
    selectedIndex = next
  }

  function jumpTo(index) {
    var n = filteredThemes.length
    if (n === 0) return
    selectedIndex = Math.max(0, Math.min(n - 1, index))
  }

  function jumpRandom() {
    var n = filteredThemes.length
    if (n <= 1) return
    selectedIndex = DeckModel.pickRandomIndex(n, selectedIndex)
  }

  function jumpSpectrum(normPos) {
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

  function applySelectedTheme() {
    if (!selectedTheme || applyProc.running) return
    var slug = selectedTheme.slug
    var wpIdx = wallpaperIndices[slug] || 0
    var wps = selectedTheme.wallpapers || []
    var customWp = (wpIdx > 0 && wpIdx < wps.length) ? wps[wpIdx] : ""
    currentThemeSlug = slug
    var args = ["/usr/bin/python3", "-I", "-S", helperScript, "apply", slug]
    if (customWp) args.push(customWp)
    applyBuf = ""
    applyProc.command = args
    applyProc.running = true
    applyKillTimer.restart()
    dismissRequested()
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
      sourceSize.width: Math.max(1280, root.width)
      sourceSize.height: Math.max(720, root.height)
      opacity: root.bgShowingA ? 1 : 0
      onStatusChanged: root.checkBackgroundReady()
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(240); easing.type: Easing.OutCubic } }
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
      sourceSize.width: Math.max(1280, root.width)
      sourceSize.height: Math.max(720, root.height)
      opacity: root.bgShowingA ? 0 : 1
      onStatusChanged: root.checkBackgroundReady()
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(240); easing.type: Easing.OutCubic } }
    }

    // Theme-tinted gradient scrim (vanishes in Peek mode)
    Rectangle {
      anchors.fill: parent
      opacity: root.isPeek ? 0 : 1
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
      gradient: Gradient {
        GradientStop { position: 0.00; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.70) }
        GradientStop { position: 0.28; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.24) }
        GradientStop { position: 0.58; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.40) }
        GradientStop { position: 1.00; color: Qt.rgba(root.focusedBg.r, root.focusedBg.g, root.focusedBg.b, 0.86) }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        if (root.activeModal !== "none") {
          root.activeModal = "none"
          keyCatcher.forceActiveFocus()
        } else {
          root.dismissRequested()
        }
      }
    }
  }

  // ---- 2. KEYBOARD HANDLER ----
  FocusScope {
    id: keyCatcher
    anchors.fill: parent
    focus: root.active && root.activeModal !== "themeCreator"

    Keys.onPressed: function(event) {
      if (searchInput.activeFocus) {
        if (event.key === Qt.Key_Escape) {
          if (root.searchText) {
            root.searchText = ""
            root.rebuildDeck()
          } else {
            keyCatcher.forceActiveFocus()
          }
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Down) {
          keyCatcher.forceActiveFocus()
          event.accepted = true
        }
        return
      }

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
        searchInput.forceActiveFocus()
        searchInput.selectAll()
        event.accepted = true
      }
    }

    // ---- 3. TOP FLOATING CHROME + SPECTRUM RIBBON ----
    Column {
      id: topChrome
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.topMargin: 16
      anchors.leftMargin: 24
      anchors.rightMargin: 24
      spacing: 10
      opacity: root.isPeek ? 0 : 1
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }

      Rectangle {
        id: headerBar
        width: parent.width
        height: 48
        radius: 12
        color: root.chromeBg
        border.width: 1
        border.color: root.chromeOutline

        MouseArea { anchors.fill: parent }

        Row {
          id: leftGroup
          anchors.left: parent.left
          anchors.leftMargin: 12
          anchors.verticalCenter: parent.verticalCenter
          spacing: 10

          Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              text: "\u{F0638}"
              color: root.focusedAccent
              font.family: Commons.Style.font.family
              font.pixelSize: 17
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              text: root.t("app.title", "Theme Deck")
              color: root.chromeFg
              font.family: "Noto Serif"
              font.pixelSize: 14
              font.bold: true
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              height: 19
              width: deckCountTxt.implicitWidth + 10
              radius: 9.5
              color: root.chromeSurface
              border.width: 1
              border.color: root.chromeSubtleBorder

              PlainText {
                id: deckCountTxt
                anchors.centerIn: parent
                text: String(root.filteredThemes.length)
                color: root.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 10
              }
            }
          }

          Rectangle {
            width: Math.min(230, Math.max(150, root.width * 0.15))
            height: 30
            radius: 8
            anchors.verticalCenter: parent.verticalCenter
            color: root.chromeSurface
            border.width: 1
            border.color: searchInput.activeFocus ? root.focusedAccent : root.chromeSubtleBorder

            PlainText {
              id: searchIcon
              anchors.left: parent.left
              anchors.leftMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: "\u{F0349}"
              color: root.chromeMuted
              font.family: Commons.Style.font.family
              font.pixelSize: 12
            }

            PlainText {
              anchors.left: searchIcon.right
              anchors.leftMargin: 6
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              visible: !searchInput.text
              text: root.t("search.placeholder", "Search themes, mana, hex…")
              color: root.chromePlaceholder
              font.family: Commons.Style.font.family
              font.pixelSize: 11
              elide: Text.ElideRight
            }

            TextInput {
              id: searchInput
              anchors.left: searchIcon.right
              anchors.leftMargin: 6
              anchors.right: clearSearchBtn.visible ? clearSearchBtn.left : parent.right
              anchors.rightMargin: 6
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              verticalAlignment: TextInput.AlignVCenter
              text: root.searchText
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 12
              maximumLength: 64
              selectByMouse: true
              onTextEdited: {
                root.searchText = text
                root.rebuildDeck()
              }
            }

            PlainText {
              id: clearSearchBtn
              visible: root.searchText.length > 0
              anchors.right: parent.right
              anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter
              text: "✕"
              color: root.chromeMuted
              font.family: Commons.Style.font.family
              font.pixelSize: 10
              MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.searchText = ""
                  root.rebuildDeck()
                  keyCatcher.forceActiveFocus()
                }
              }
            }
          }

          Rectangle {
            id: colorSearchBtn
            height: 30
            width: colorBtnRow.implicitWidth + 16
            radius: 8
            anchors.verticalCenter: parent.verticalCenter
            color: (root.colorFilterHex || root.activeModal === "colorSearch")
              ? root.chromeAccentFill
              : root.chromeSurface
            border.width: 1
            border.color: (root.colorFilterHex || root.activeModal === "colorSearch")
              ? root.focusedAccent : root.chromeSubtleBorder

            Row {
              id: colorBtnRow
              anchors.centerIn: parent
              spacing: 6

              Rectangle {
                visible: root.colorFilterHex.length > 0
                width: 11
                height: 11
                radius: 5.5
                anchors.verticalCenter: parent.verticalCenter
                color: root.colorFilterHex || root.focusedAccent
                border.width: 1
                border.color: root.chromeFg
              }

              PlainText {
                visible: root.colorFilterHex.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F03D8}"
                color: root.focusedAccent
                font.family: Commons.Style.font.family
                font.pixelSize: 13
              }

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.colorFilterHex ? root.colorFilterHex.toUpperCase() : root.t("action.colorSearch", "Color")
                color: root.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 11
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.activeModal = (root.activeModal === "colorSearch" ? "none" : "colorSearch")
            }
          }
        }

        Row {
          anchors.centerIn: parent
          spacing: 4
          visible: root.width >= 1020

          Repeater {
            model: [
              { id: "all",        lbl: root.t("tab.all", "All") },
              { id: "builtin",    lbl: root.t("tab.builtin", "Built-In") },
              { id: "user",       lbl: root.t("tab.user", "User") },
              { id: "favourites", lbl: "★ " + root.t("tab.favourites", "Favourites") }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool sel: root.sourceTab === modelData.id
              height: 30
              width: tabTxt.implicitWidth + 18
              radius: 8
              color: sel ? root.chromeAccentFill : "transparent"
              border.width: sel ? 1 : 0
              border.color: root.focusedAccent

              PlainText {
                id: tabTxt
                anchors.centerIn: parent
                text: modelData.lbl
                color: sel ? root.chromeFg : root.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 12
                font.bold: sel
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.setSourceTab(modelData.id)
                  keyCatcher.forceActiveFocus()
                }
              }
            }
          }
        }

        Row {
          anchors.right: parent.right
          anchors.rightMargin: 12
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Rectangle {
            height: 30
            width: modeRow.implicitWidth + 6
            radius: 8
            color: root.chromeSurface
            border.width: 1
            border.color: root.chromeSubtleBorder

            Row {
              id: modeRow
              anchors.centerIn: parent
              spacing: 2

              Repeater {
                model: [
                  { id: "all",   lbl: root.t("mode.all", "All") },
                  { id: "dark",  lbl: "\u{F0594}" },
                  { id: "light", lbl: "\u{F0599}" }
                ]
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool sel: root.modeFilter === modelData.id
                  height: 24
                  width: Math.max(26, modeLbl.implicitWidth + 12)
                  radius: 6
                  color: sel ? root.chromeAccentFill : "transparent"
                  border.width: sel ? 1 : 0
                  border.color: root.focusedAccent

                  PlainText {
                    id: modeLbl
                    anchors.centerIn: parent
                    text: modelData.lbl
                    color: sel ? root.chromeFg : root.chromeMuted
                    font.family: Commons.Style.font.family
                    font.pixelSize: 11
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.setModeFilter(modelData.id)
                      keyCatcher.forceActiveFocus()
                    }
                  }
                }
              }
            }
          }

          Rectangle {
            height: 30
            width: sortRow.implicitWidth + 16
            radius: 8
            color: root.chromeSurface
            border.width: 1
            border.color: root.chromeSubtleBorder

            Row {
              id: sortRow
              anchors.centerIn: parent
              spacing: 5

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F04BA}"
                color: root.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 12
              }

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.t("sort." + root.sortMode, root.sortMode)
                color: root.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 11
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.cycleSortMode()
                keyCatcher.forceActiveFocus()
              }
            }
          }

          Rectangle {
            width: 30
            height: 30
            radius: 8
            color: root.chromeSurface
            border.width: 1
            border.color: root.chromeSubtleBorder

            PlainText {
              anchors.centerIn: parent
              text: "\u{F049F}"
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 13
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.jumpRandom()
                keyCatcher.forceActiveFocus()
              }
            }
          }

          Rectangle {
            height: 30
            width: forgeRow.implicitWidth + 14
            radius: 8
            color: root.chromeAccentFill
            border.width: 1
            border.color: root.focusedAccent

            Row {
              id: forgeRow
              anchors.centerIn: parent
              spacing: 4

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0415}"
                color: root.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 12
              }
              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.t("action.newTheme", "Forge")
                color: root.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 11
                font.bold: true
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.activeModal = "themeCreator"
                themeCreatorModal.resetForm()
              }
            }
          }

          Rectangle {
            width: 30
            height: 30
            radius: 8
            color: root.chromeSurface
            border.width: 1
            border.color: root.chromeSubtleBorder

            PlainText {
              anchors.centerIn: parent
              text: "✕"
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 11
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.dismissRequested()
            }
          }
        }
      }

      SpectrumRibbon {
        width: parent.width
        deck: root.filteredThemes
        selectedIndex: root.selectedIndex
        borderColor: root.chromeOutline
        needleFill: root.chromeFg
        needleBorder: root.focusedBg
        onJumpRequested: function(pos) {
          root.jumpSpectrum(pos)
          keyCatcher.forceActiveFocus()
        }
      }
    }

    // ---- 4. FLOATING MIDDLE ACTION BAR ABOVE CENTER CARD ----
    Rectangle {
      id: actionBar
      visible: !root.isPeek && root.selectedTheme !== null
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: deckStage.top
      anchors.bottomMargin: 18
      height: 36
      width: actionRow.implicitWidth + 16
      radius: 18
      color: root.chromeBg
      border.width: 1
      border.color: root.chromeOutline

      MouseArea { anchors.fill: parent }

      Row {
        id: actionRow
        anchors.centerIn: parent
        spacing: 6

        Rectangle {
          height: 26
          width: 30
          radius: 13
          readonly property bool fav: root.selectedTheme ? root.isFavouriteSlug(root.selectedTheme.slug) : false
          color: fav
            ? Qt.rgba(root.focusedYellow.r, root.focusedYellow.g, root.focusedYellow.b, 0.24)
            : root.chromeSurface
          border.width: 1
          border.color: fav ? root.focusedYellow : root.chromeSubtleBorder

          PlainText {
            anchors.centerIn: parent
            text: parent.fav ? "★" : "☆"
            color: parent.fav ? root.focusedYellow : root.chromeFg
            font.family: "Noto Serif"
            font.pixelSize: 13
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleFavourite()
          }
        }

        Rectangle {
          height: 26
          width: castTxt.implicitWidth + 24
          radius: 13
          readonly property bool isCurrent: root.selectedTheme && root.selectedTheme.slug === root.currentThemeSlug
          color: isCurrent
            ? Qt.rgba(root.focusedGreen.r, root.focusedGreen.g, root.focusedGreen.b, 0.26)
            : root.focusedAccent
          border.width: 1
          border.color: isCurrent ? root.focusedGreen : Qt.lighter(root.focusedAccent, 1.2)

          PlainText {
            id: castTxt
            anchors.centerIn: parent
            text: parent.isCurrent
              ? ("✓ " + root.t("action.applied", "Active"))
              : ("\u{F0068} " + root.t("action.apply", "Cast Theme"))
            color: parent.isCurrent ? root.chromeFg : root.chromeAccentInk
            font.family: "Noto Serif"
            font.pixelSize: 12
            font.bold: true
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.applySelectedTheme()
          }
        }

        Rectangle {
          visible: root.selectedTheme && root.selectedTheme.wallpapers && root.selectedTheme.wallpapers.length > 1
          height: 26
          width: wpRow.implicitWidth + 12
          radius: 13
          color: root.chromeSurface
          border.width: 1
          border.color: root.chromeSubtleBorder

          Row {
            id: wpRow
            anchors.centerIn: parent
            spacing: 6

            PlainText {
              text: "‹"
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 14
              MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cycleCardWallpaper(-1)
              }
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              text: "\u{F02E9} " + (root.selectedWallpaperIndex + 1) + "/" + (root.selectedTheme && root.selectedTheme.wallpapers ? root.selectedTheme.wallpapers.length : 1)
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 10
            }

            PlainText {
              text: "›"
              color: root.chromeFg
              font.family: Commons.Style.font.family
              font.pixelSize: 14
              MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cycleCardWallpaper(1)
              }
            }
          }
        }

        Rectangle {
          height: 26
          width: 30
          radius: 13
          color: root.chromeSurface
          border.width: 1
          border.color: root.chromeSubtleBorder

          PlainText {
            anchors.centerIn: parent
            text: "\u{F0208}"
            color: root.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activeModal = "peek"
          }
        }

        Rectangle {
          visible: !!(root.selectedTheme && root.selectedTheme.deletable)
          height: 26
          width: 30
          radius: 13
          color: Qt.rgba(root.focusedRed.r, root.focusedRed.g, root.focusedRed.b, 0.22)
          border.width: 1
          border.color: root.focusedRed

          PlainText {
            anchors.centerIn: parent
            text: "\u{F01B4}"
            color: root.focusedRed
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activeModal = "deleteConfirm"
          }
        }
      }
    }

    // ---- 5. TIERED 3D COVERFLOW MTG CARD DECK ----
    Item {
      id: deckStage
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: bottomHintBar.top
      anchors.bottomMargin: 12
      height: root.cardHeight + 60
      opacity: root.isPeek ? 0 : 1
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }

      WheelHandler {
        property real wheelAccum: 0
        onWheel: function(event) {
          var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
          if (delta === 0) return
          wheelAccum += delta
          if (Math.abs(wheelAccum) >= 60) {
            root.step(wheelAccum > 0 ? -1 : 1)
            wheelAccum = 0
          }
        }
      }

      Rectangle {
        visible: root.filteredThemes.length === 0
        anchors.centerIn: parent
        width: emptyTxt.implicitWidth + 44
        height: 52
        radius: 12
        color: root.chromeBg
        border.width: 1
        border.color: root.chromeOutline

        PlainText {
          id: emptyTxt
          anchors.centerIn: parent
          text: root.loading ? root.t("deck.loading", "Shuffling theme deck…") : root.t("deck.empty", "No theme cards match this filter.")
          color: root.chromeFg
          font.family: "Noto Serif"
          font.pixelSize: 14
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
          readonly property var xform: DeckModel.cardTransform(signedOffset, deckStage.width, root.cardWidth)

          visible: inRange && xform.visible
          themeData: inRange ? root.filteredThemes[slotDeckIndex] : null
          deckIndex: inRange ? slotDeckIndex : 0
          deckCount: Math.max(1, root.filteredThemes.length)
          isCentered: inRange && slotDeckIndex === root.selectedIndex
          isActiveTheme: !!(themeData && themeData.slug === root.currentThemeSlug)
          isFavourite: !!(themeData && root.isFavouriteSlug(themeData.slug))
          wallpaperIndex: (themeData && typeof root.wallpaperIndices[themeData.slug] === "number")
            ? root.wallpaperIndices[themeData.slug] : 0
          animateBob: root.animateCard

          width: root.cardWidth
          height: root.cardHeight
          x: Math.round((deckStage.width - width) / 2 + xform.x)
          y: Math.round(28 + xform.y)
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
              origin.y: slotCard.height * 0.85
              axis { x: 0; y: 0; z: 1 }
              angle: slotCard.xform.rotZ
            }
          ]

          onCardClicked: {
            if (!inRange) return
            if (slotDeckIndex === root.selectedIndex) {
              root.applySelectedTheme()
            } else {
              root.jumpTo(slotDeckIndex)
              keyCatcher.forceActiveFocus()
            }
          }

          onFavouriteToggled: {
            if (themeData) root.toggleFavourite(themeData.slug)
          }
        }
      }
    }

    // ---- 6. BOTTOM KEYBINDING HINT BAR ----
    Rectangle {
      id: bottomHintBar
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 12
      height: 26
      width: Math.min(root.width - 48, hintTxt.implicitWidth + 28)
      radius: 13
      color: root.chromeHintBg
      border.width: 1
      border.color: root.chromeOutline

      PlainText {
        id: hintTxt
        anchors.centerIn: parent
        width: parent.width - 20
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.isPeek
          ? root.t("peek.hint", "Peek mode · Press Space or Esc to return · V to cycle fit (%1)").arg(root.t("fit." + root.previewFit, root.previewFit))
          : root.t("deck.hints", "←/→ Browse · ↑/↓ Jump 5 · Enter Cast · Space Peek · W Wallpaper · F Fav · S Sort · R Random · C Color · N Forge · / Search · Esc Close")
        color: root.chromeMuted
        font.family: Commons.Style.font.family
        font.pixelSize: 10
      }
    }

    // ---- 7. COLOR SEARCH POPOVER ----
    ColorSearchPopover {
      id: colorSearchPopover
      visible: root.activeModal === "colorSearch"
      anchors.top: topChrome.bottom
      anchors.left: parent.left
      anchors.topMargin: 8
      anchors.leftMargin: 24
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

    // ---- 8. CUSTOM THEME CREATOR MODAL ----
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

    // ---- 9. DELETE FORGED THEME CONFIRMATION DIALOG ----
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
