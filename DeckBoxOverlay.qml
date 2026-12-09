import QtQuick
import QtQuick.Effects
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: overlay

  property var strings: null
  property var allThemes: []
  property var favourites: []
  property string currentThemeSlug: ""
  property string activeSourceTab: "all"

  // Draft filter state (editing updates the boxes live without changing the current hand)
  property string draftSearchText: ""
  property string draftColorHex: ""
  property int draftColorTolerance: 32
  property string draftModeFilter: "all"
  property string draftSortMode: "name_asc"
  property bool colorPopoverOpen: false
  // Stable per-collection seed so empty-box fallback art stays cached across reopens
  readonly property real fallbackArtSeed: 0.37
  property color focusedAccent: "#7aa2f7"
  property int selectedBoxIndex: 0

  // Fixed MTG Arena gilded-obsidian overlay palette (intentionally independent of active theme)
  readonly property color barBg: Qt.rgba(0.08, 0.08, 0.11, 0.90)
  readonly property color barControlBg: Qt.rgba(0.13, 0.14, 0.19, 0.80)
  readonly property color barHoverBg: Qt.rgba(0.95, 0.88, 0.72, 0.09)
  readonly property color barGold: "#d6b268"
  readonly property color barGoldFill: Qt.rgba(0.84, 0.70, 0.41, 0.20)
  readonly property color barGoldBorder: Qt.rgba(0.84, 0.70, 0.41, 0.48)
  readonly property color barFg: "#f3ecdc"
  readonly property color barMuted: "#a8a092"
  readonly property color barPlaceholder: "#7d766b"
  readonly property color barHairline: Qt.rgba(0.95, 0.88, 0.72, 0.16)
  readonly property color barDivider: Qt.rgba(0.95, 0.88, 0.72, 0.14)
  readonly property color barUrgent: "#e07a6b"

  signal boxSelected(string tabId, string search, string colorHex, int colorTol, string mode, string sort)
  signal dismissed()
  signal randomRequested()
  signal searchBlurred()

  readonly property bool searchHasFocus: overlaySearchInput.activeFocus

  function t(key, fallback) {
    if (!strings) return fallback
    var val = strings.t(key)
    return val === key && fallback ? fallback : val
  }

  function boxIndexForTab(tabId) {
    for (var i = 0; i < boxSpecs.length; i++) {
      if (boxSpecs[i].id === tabId) return i
    }
    return 0
  }

  function ensureValidSelectedBox(preferredIndex) {
    var specs = boxSpecs
    if (!specs || specs.length === 0) return
    var idx = (typeof preferredIndex === "number" && preferredIndex >= 0 && preferredIndex < specs.length)
      ? preferredIndex : selectedBoxIndex
    if (specs[idx] && specs[idx].themes && specs[idx].themes.length > 0) {
      selectedBoxIndex = idx
      return
    }
    for (var i = 0; i < specs.length; i++) {
      if (specs[i] && specs[i].themes && specs[i].themes.length > 0) {
        selectedBoxIndex = i
        return
      }
    }
    selectedBoxIndex = idx
  }

  function stepBox(delta) {
    var specs = boxSpecs
    if (!specs || specs.length === 0) return
    var n = specs.length
    var step = delta >= 0 ? 1 : -1
    for (var tries = 1; tries <= n; tries++) {
      var next = ((selectedBoxIndex + step * tries) % n + n) % n
      if (specs[next] && specs[next].themes && specs[next].themes.length > 0) {
        selectedBoxIndex = next
        return
      }
    }
  }

  function confirmSelectedBox() {
    var specs = boxSpecs
    if (!specs || selectedBoxIndex < 0 || selectedBoxIndex >= specs.length) return
    var spec = specs[selectedBoxIndex]
    if (!spec || !spec.themes || spec.themes.length === 0) return
    overlay.boxSelected(
      spec.id,
      overlay.draftSearchText,
      overlay.draftColorHex,
      overlay.draftColorTolerance,
      overlay.draftModeFilter,
      overlay.draftSortMode
    )
  }

  function openWithState(tab, search, colorHex, colorTol, mode, sort) {
    activeSourceTab = tab || "all"
    draftSearchText = search || ""
    draftColorHex = colorHex || ""
    draftColorTolerance = colorTol > 0 ? colorTol : 32
    draftModeFilter = mode || "all"
    draftSortMode = sort || "name_asc"
    colorPopoverOpen = false
    ensureValidSelectedBox(boxIndexForTab(activeSourceTab))
  }

  onBoxSpecsChanged: ensureValidSelectedBox(selectedBoxIndex)
  Component.onCompleted: ensureValidSelectedBox(boxIndexForTab(activeSourceTab))

  function randomFallbackArtPath(salt) {
    if (!Array.isArray(allThemes) || allThemes.length === 0) return ""
    var candidates = []
    for (var i = 0; i < allThemes.length; i++) {
      var th = allThemes[i]
      if (!th) continue
      var wps = th.wallpapers || []
      var art = wps.length > 0 ? wps[0] : (th.preview || "")
      if (art) candidates.push(art)
    }
    if (candidates.length === 0) return ""
    var idx = Math.floor((((fallbackArtSeed + salt) % 1) + 1) % 1 * candidates.length)
    return candidates[Math.max(0, Math.min(candidates.length - 1, idx))]
  }

  function focusSearch() {
    overlaySearchInput.forceActiveFocus()
    overlaySearchInput.selectAll()
  }

  function blurSearch() {
    overlaySearchInput.focus = false
  }

  function themesForBox(boxId) {
    return DeckModel.filterAndSortThemes(allThemes, {
      sourceTab: boxId,
      modeFilter: draftModeFilter,
      searchText: draftSearchText,
      colorFilterHex: draftColorHex,
      colorTolerance: draftColorTolerance,
      sortMode: draftSortMode,
      favourites: favourites
    })
  }

  readonly property var allBoxThemes: themesForBox("all")
  readonly property var userBoxThemes: themesForBox("user")
  readonly property var favBoxThemes: themesForBox("favourites")

  readonly property var boxSpecs: [
    {
      id: "all",
      title: overlay.t("box.allTitle", "All Themes"),
      subtitle: overlay.t("box.allDesc", "Every installed built-in and user theme ready to cast."),
      accent: String(overlay.focusedAccent),
      themes: overlay.allBoxThemes
    },
    {
      id: "user",
      title: overlay.t("box.userTitle", "User Themes"),
      subtitle: overlay.t("box.userDesc", "Personal and community themes in your collection."),
      accent: "#e58a54",
      themes: overlay.userBoxThemes
    },
    {
      id: "favourites",
      title: overlay.t("box.favTitle", "Favourites"),
      subtitle: overlay.t("box.favDesc", "Your starred mythic themes kept close at hand."),
      accent: "#e8c15a",
      themes: overlay.favBoxThemes
    }
  ]

  // Flat full-screen dimmed backdrop (no 3D angle)
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0.03, 0.04, 0.07, 0.84)

    MouseArea {
      anchors.fill: parent
      onClicked: {
        if (overlay.colorPopoverOpen) {
          overlay.colorPopoverOpen = false
        } else {
          overlay.dismissed()
        }
      }
    }
  }

  // ---- 1. SIMPLIFIED GILDED FLOATING TOP FILTER BAR (Centered between top edge & heading) ----
  Rectangle {
    id: topBar
    y: Math.max(16, Math.round((boxGallery.y - height) * 0.5))
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(parent.width - 64, Math.round(barContentRow.implicitWidth) + 20)
    height: 44
    radius: 22
    color: overlay.barBg
    border.width: 1
    border.color: Qt.rgba(0.84, 0.70, 0.41, 0.30)
    z: 40

    SoftShadow {
      anchors.fill: parent
      offset: Qt.vector2d(0, 10)
      radius: parent.radius
      blur: 28
      spread: 1
      color: Qt.rgba(0, 0, 0, 0.56)
      z: -1
    }

    MouseArea { anchors.fill: parent }

    Row {
      id: barContentRow
      anchors.centerIn: parent
      spacing: 6

      // Search pill (live filters the 3 boxes below)
      Rectangle {
        width: Math.min(248, Math.max(136, Math.round(overlay.width * 0.175)))
        height: 30
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: overlay.barControlBg
        border.width: 1
        border.color: overlaySearchInput.activeFocus ? overlay.barGold : overlay.barHairline

        PlainText {
          id: searchIcon
          anchors.left: parent.left
          anchors.leftMargin: 11
          anchors.verticalCenter: parent.verticalCenter
          text: "\u{F0349}"
          color: overlaySearchInput.activeFocus ? overlay.barGold : overlay.barMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 12
        }

        PlainText {
          anchors.left: searchIcon.right
          anchors.leftMargin: 7
          anchors.right: parent.right
          anchors.rightMargin: 12
          anchors.verticalCenter: parent.verticalCenter
          visible: !overlaySearchInput.text
          text: overlay.t("search.placeholder", "Search themes, mana, hex…")
          color: overlay.barPlaceholder
          font.family: "Noto Serif"
          font.pixelSize: 12
          elide: Text.ElideRight
        }

        TextInput {
          id: overlaySearchInput
          anchors.left: searchIcon.right
          anchors.leftMargin: 7
          anchors.right: clearOverlaySearch.visible ? clearOverlaySearch.left : parent.right
          anchors.rightMargin: clearOverlaySearch.visible ? 6 : 12
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          verticalAlignment: TextInput.AlignVCenter
          text: overlay.draftSearchText
          color: overlay.barFg
          selectionColor: overlay.barGoldFill
          selectedTextColor: overlay.barFg
          font.family: "Noto Serif"
          font.pixelSize: 12
          maximumLength: 64
          selectByMouse: true
          onTextEdited: overlay.draftSearchText = text
          Keys.onEscapePressed: {
            if (overlay.draftSearchText) overlay.draftSearchText = ""
            else overlay.dismissed()
          }
          Keys.onReturnPressed: {
            overlaySearchInput.focus = false
            overlay.searchBlurred()
          }
        }

        PlainText {
          id: clearOverlaySearch
          visible: overlay.draftSearchText.length > 0
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: "✕"
          color: overlay.barMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 10
          MouseArea {
            anchors.fill: parent
            anchors.margins: -5
            cursorShape: Qt.PointingHandCursor
            onClicked: overlay.draftSearchText = ""
          }
        }
      }

      // Color filter toggle
      Rectangle {
        id: colorFilterBtn
        readonly property bool isActive: overlay.draftColorHex.length > 0 || overlay.colorPopoverOpen
        height: 30
        width: Math.round(colorBtnRow.implicitWidth) + 20
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: isActive ? overlay.barGoldFill : (colorMouse.containsMouse ? overlay.barHoverBg : "transparent")
        border.width: isActive ? 1 : 0
        border.color: overlay.barGoldBorder

        Row {
          id: colorBtnRow
          anchors.centerIn: parent
          spacing: 6

          Rectangle {
            visible: overlay.draftColorHex.length > 0
            width: 10
            height: 10
            radius: 5
            anchors.verticalCenter: parent.verticalCenter
            color: overlay.draftColorHex || overlay.barGold
            border.width: 1
            border.color: overlay.barFg
          }

          PlainText {
            visible: overlay.draftColorHex.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F03D8}"
            color: overlay.barGold
            font.family: Commons.Style.font.family
            font.pixelSize: 13
          }

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: overlay.draftColorHex ? overlay.draftColorHex.toUpperCase() : overlay.t("action.colorSearch", "Color")
            color: (colorFilterBtn.isActive || colorMouse.containsMouse) ? overlay.barFg : overlay.barMuted
            font.family: "Noto Serif"
            font.pixelSize: 12
          }
        }

        MouseArea {
          id: colorMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.colorPopoverOpen = !overlay.colorPopoverOpen
        }
      }

      Rectangle {
        width: 1
        height: 18
        anchors.verticalCenter: parent.verticalCenter
        color: overlay.barDivider
      }

      // Mode segmented filter (All / Dark / Light)
      Rectangle {
        height: 30
        width: modeRow.implicitWidth + 8
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: overlay.barControlBg
        border.width: 1
        border.color: overlay.barHairline

        Row {
          id: modeRow
          anchors.centerIn: parent
          spacing: 2

          Repeater {
            model: [
              { id: "all",   lbl: overlay.t("mode.all", "All"), isGlyph: false },
              { id: "dark",  lbl: "\u{F0594}", isGlyph: true },
              { id: "light", lbl: "\u{F0599}", isGlyph: true }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool sel: overlay.draftModeFilter === modelData.id
              height: 22
              width: Math.max(26, Math.round(modeLbl.implicitWidth) + 14)
              radius: 11
              color: sel ? overlay.barGoldFill : (modeMouse.containsMouse ? overlay.barHoverBg : "transparent")
              border.width: sel ? 1 : 0
              border.color: overlay.barGoldBorder

              PlainText {
                id: modeLbl
                anchors.centerIn: parent
                anchors.verticalCenterOffset: modelData.isGlyph ? 0.5 : 0
                text: modelData.lbl
                color: sel ? overlay.barFg : (modeMouse.containsMouse ? overlay.barFg : overlay.barMuted)
                font.family: modelData.isGlyph ? Commons.Style.font.family : "Noto Serif"
                font.pixelSize: modelData.isGlyph ? 11 : 12
              }

              MouseArea {
                id: modeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: overlay.draftModeFilter = modelData.id
              }
            }
          }
        }
      }

      // Sort cycle button
      Rectangle {
        height: 30
        width: Math.round(sortRow.implicitWidth) + 20
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: sortMouse.containsMouse ? overlay.barHoverBg : "transparent"

        Row {
          id: sortRow
          anchors.centerIn: parent
          spacing: 6

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F04BA}"
            color: overlay.barMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: overlay.t("sort." + overlay.draftSortMode, overlay.draftSortMode)
            color: sortMouse.containsMouse ? overlay.barFg : overlay.barMuted
            font.family: "Noto Serif"
            font.pixelSize: 12
          }
        }

        MouseArea {
          id: sortMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.draftSortMode = DeckModel.cycleInList(DeckModel.SORT_MODES, overlay.draftSortMode)
        }
      }

      // Random deck button
      Rectangle {
        width: 30
        height: 30
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: randomMouse.containsMouse ? overlay.barHoverBg : "transparent"

        PlainText {
          anchors.centerIn: parent
          text: "\u{F049F}"
          color: randomMouse.containsMouse ? overlay.barFg : overlay.barMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 13
        }

        MouseArea {
          id: randomMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.randomRequested()
        }
      }

      Rectangle {
        width: 1
        height: 18
        anchors.verticalCenter: parent.verticalCenter
        color: overlay.barDivider
      }

      // Dismiss overlay button
      Rectangle {
        width: 30
        height: 30
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        color: closeMouse.containsMouse ? overlay.barHoverBg : "transparent"

        PlainText {
          anchors.centerIn: parent
          text: "✕"
          color: closeMouse.containsMouse ? overlay.barFg : overlay.barMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 11
        }

        MouseArea {
          id: closeMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.dismissed()
        }
      }
    }
  }

  // Lazy-loaded Color Search Popover anchored directly below the Color button
  Loader {
    active: overlay.colorPopoverOpen
    anchors.top: topBar.bottom
    anchors.topMargin: 10
    x: Math.max(24, Math.min(overlay.width - width - 24, topBar.x + barContentRow.x + colorFilterBtn.x))
    z: 90
    sourceComponent: ColorSearchPopover {
      strings: overlay.strings
      activeHex: overlay.draftColorHex
      tolerance: overlay.draftColorTolerance
      bgColor: Qt.rgba(0.08, 0.08, 0.11, 0.96)
      surfaceColor: overlay.barControlBg
      outlineColor: overlay.barGoldBorder
      subtleBorderColor: overlay.barHairline
      fgColor: overlay.barFg
      mutedColor: overlay.barMuted
      accentColor: overlay.barGold
      accentFillColor: overlay.barGoldFill
      urgentColor: overlay.barUrgent
      onColorSelected: function(hex) { overlay.draftColorHex = hex }
      onToleranceSelected: function(deg) { overlay.draftColorTolerance = deg }
      onCleared: overlay.draftColorHex = ""
      onCloseRequested: overlay.colorPopoverOpen = false
    }
  }

  // ---- 2. CENTERED FLAT MTG DECK BOXES GALLERY (All · User · Favourites) ----
  Column {
    id: boxGallery
    anchors.centerIn: parent
    anchors.verticalCenterOffset: 18
    spacing: 26
    z: 20

    Column {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 6

      PlainText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: overlay.t("boxes.heading", "Select Theme Deck")
        color: "#f7f3e8"
        font.family: "Noto Serif"
        font.pixelSize: 30
        font.bold: true
      }

      PlainText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: overlay.t("boxes.subheading", "←/→ to choose a deck · Enter or click to redeal · Esc to keep current hand")
        color: overlay.barMuted
        font.family: "Noto Serif"
        font.pixelSize: 13
      }
    }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Math.min(44, Math.max(22, Math.round(overlay.width * 0.03)))

      Repeater {
        model: overlay.boxSpecs
        delegate: Item {
          id: deckBoxItem
          required property var modelData
          required property int index

          readonly property var boxThemes: modelData.themes || []
          readonly property int cardCount: boxThemes.length
          readonly property bool isEmpty: cardCount === 0
          readonly property bool isCurrentBox: modelData.id === overlay.activeSourceTab
          readonly property color boxAccent: Qt.color(modelData.accent)
          // Spread preview cards across the deck for "All" so each box shows distinct artwork
          readonly property var previewCards: {
            if (cardCount === 0) return []
            if (cardCount === 1) return [boxThemes[0]]
            if (cardCount === 2) return [boxThemes[0], boxThemes[1]]
            if (modelData.id === "all" && cardCount >= 9) {
              return [
                boxThemes[Math.floor(cardCount * 0.48)],
                boxThemes[Math.floor(cardCount * 0.16)],
                boxThemes[Math.floor(cardCount * 0.80)]
              ]
            }
            return [boxThemes[0], boxThemes[1], boxThemes[2]]
          }
          readonly property var heroTheme: previewCards.length > 0 ? previewCards[0] : null
          readonly property string heroArtPath: {
            if (heroTheme) {
              var wps = heroTheme.wallpapers || []
              var directArt = wps.length > 0 ? wps[0] : (heroTheme.preview || "")
              if (directArt) return directArt
            }
            return overlay.randomFallbackArtPath(index * 0.37)
          }
          readonly property bool isSelected: !isEmpty && overlay.selectedBoxIndex === index

          width: Math.min(286, Math.max(230, Math.round((overlay.width - 180) / 3.4)))
          height: 364

          // Warm luminous elevation halo behind the selected deck box
          SoftShadow {
            anchors.horizontalCenter: parent.horizontalCenter
            y: deckBoxItem.isSelected ? 54 : 70
            width: parent.width - 28
            height: 176
            offset: Qt.vector2d(0, deckBoxItem.isSelected ? 16 : 6)
            radius: 26
            blur: deckBoxItem.isSelected ? 54 : 20
            spread: deckBoxItem.isSelected ? 9 : 0
            color: Qt.rgba(deckBoxItem.boxAccent.r, deckBoxItem.boxAccent.g, deckBoxItem.boxAccent.b,
              deckBoxItem.isSelected ? 0.54 : 0.14)
            Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
            Behavior on blur { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
          }

          // ---- BOX & CARDS STAGE ----
          Item {
            id: boxVisual
            width: parent.width
            height: 256
            y: deckBoxItem.isSelected ? -16 : 2
            scale: deckBoxItem.isSelected ? 1.05 : 0.98
            Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }

            // Dark interior back wall of the straight-on open deck box (flush with frontSleeve, no outline)
            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              y: 124
              width: frontSleeve.width
              height: 122
              radius: 8
              antialiasing: true
              color: "#0c0d14"
              z: 1
            }

            // ---- FANNED REAL THEME CARDS STICKING OUT OF THE BOX ----
            Item {
              id: fannedCards
              anchors.fill: parent
              z: 10
              clip: false
              readonly property int fanOffset: Math.min(46, Math.round(frontSleeve.width * 0.178))

              // Empty box fallback: single face-down card back
              DeckCardBack {
                visible: deckBoxItem.isEmpty
                anchors.horizontalCenter: parent.horizontalCenter
                y: 26
                width: 140
                height: 196
              }

              // Fanned preview cards sticking out of the box (back-right, back-left, front-center)
              Repeater {
                model: [
                  { slot: 2, dir:  1, scale: 0.68, baseY: 21, hoverY: 11, rot:  6, hoverRot:  9, z: 2, centered: false },
                  { slot: 1, dir: -1, scale: 0.68, baseY: 21, hoverY: 11, rot: -6, hoverRot: -9, z: 3, centered: false },
                  { slot: 0, dir:  0, scale: 0.74, baseY: 12, hoverY:  0, rot:  0, hoverRot:  0, z: 5, centered: true }
                ]
                delegate: MtgThemeCard {
                  required property var modelData
                  visible: deckBoxItem.previewCards.length > modelData.slot
                  width: 214
                  height: 299
                  scale: modelData.scale
                  transformOrigin: Item.Top
                  x: Math.round(parent.width * 0.50 - width / 2 + modelData.dir * (fannedCards.fanOffset + (deckBoxItem.isSelected ? 10 : 0)))
                  y: deckBoxItem.isSelected ? modelData.hoverY : modelData.baseY
                  rotation: deckBoxItem.isSelected ? modelData.hoverRot : modelData.rot
                  z: modelData.z
                  themeData: deckBoxItem.previewCards.length > modelData.slot ? deckBoxItem.previewCards[modelData.slot] : null
                  deckIndex: modelData.slot
                  deckCount: Math.max(1, deckBoxItem.cardCount)
                  isCentered: modelData.centered
                  isActiveTheme: false
                  isFavourite: !!(themeData && overlay.favourites.indexOf(themeData.slug) !== -1)
                  animateBob: false
                  showShadow: true
                  Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
                  Behavior on rotation { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
                }
              }
            }

            // ---- SCULPTED NOTCHED FRONT DECK BOX SLEEVE (Covering lower ~42% of cards!) ----
            Item {
              id: frontSleeve
              anchors.horizontalCenter: parent.horizontalCenter
              y: 138
              width: parent.width - 28
              height: 108
              z: 20

              // Grounded soft shadow beneath the deck box (deepens when elevated)
              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, deckBoxItem.isSelected ? 22 : 10)
                radius: 8
                blur: deckBoxItem.isSelected ? 36 : 20
                spread: deckBoxItem.isSelected ? 2 : 0
                color: Qt.rgba(0, 0, 0, deckBoxItem.isSelected ? 0.80 : 0.62)
                Behavior on blur { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
              }

              readonly property bool useGpuSleeve: frontSleeve.GraphicsInfo.api !== GraphicsInfo.Software
              readonly property string sleeveArtUrl: DeckModel.fileUrl(deckBoxItem.heroArtPath)

              function traceSleevePath(ctx, w, h, r, i) {
                var sr = Math.max(1, r - i)
                var notchDepth = 28
                ctx.beginPath()
                ctx.arc(r, r, sr, Math.PI, 1.5 * Math.PI, false)
                ctx.lineTo(w * 0.22, i)
                ctx.quadraticCurveTo(w * 0.50, notchDepth + i, w * 0.78, i)
                ctx.lineTo(w - r, i)
                ctx.arc(w - r, r, sr, 1.5 * Math.PI, 2.0 * Math.PI, false)
                ctx.lineTo(w - i, h - r)
                ctx.arc(w - r, h - r, sr, 0, 0.5 * Math.PI, false)
                ctx.lineTo(r, h - i)
                ctx.arc(r, h - r, sr, 0.5 * Math.PI, Math.PI, false)
                ctx.closePath()
              }

              // GPU path: bounded 360x180 Image + synchronous SVG U-notch mask (ready on frame 0, zero flash)
              Loader {
                id: gpuSleeveLoader
                anchors.fill: parent
                active: frontSleeve.useGpuSleeve
                sourceComponent: Item {
                  id: gpuSleeveRoot
                  anchors.fill: parent

                  Item {
                    id: gpuSleeveFill
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    visible: false

                    Rectangle {
                      anchors.fill: parent
                      gradient: Gradient {
                        GradientStop { position: 0.00; color: "#232533" }
                        GradientStop { position: 0.55; color: "#171924" }
                        GradientStop { position: 1.00; color: "#0c0d14" }
                      }
                    }

                    Image {
                      id: sleeveImg
                      anchors.fill: parent
                      source: frontSleeve.sleeveArtUrl
                      fillMode: Image.PreserveAspectCrop
                      clip: true
                      asynchronous: true
                      cache: true
                      smooth: true
                      opacity: status === Image.Ready ? 0.46 : 0.0
                      sourceSize.width: 360
                      sourceSize.height: 180
                      Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                      anchors.fill: parent
                      gradient: Gradient {
                        GradientStop { position: 0.00; color: Qt.rgba(0.055, 0.063, 0.094, 0.22) }
                        GradientStop { position: 0.55; color: Qt.rgba(deckBoxItem.boxAccent.r, deckBoxItem.boxAccent.g, deckBoxItem.boxAccent.b, sleeveImg.status === Image.Ready ? 0.22 : 0.06) }
                        GradientStop { position: 1.00; color: Qt.rgba(0.031, 0.035, 0.055, 0.88) }
                      }
                    }

                    Rectangle {
                      anchors.top: parent.top
                      anchors.left: parent.left
                      anchors.right: parent.right
                      height: 26
                      gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.14) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                      }
                    }
                  }

                  Image {
                    id: gpuSleeveMask
                    anchors.fill: parent
                    source: Qt.resolvedUrl("sleeve-mask.svg")
                    fillMode: Image.Stretch
                    sourceSize.width: Math.max(20, Math.round(width))
                    sourceSize.height: Math.max(20, Math.round(height))
                    asynchronous: false
                    cache: true
                    smooth: true
                    layer.enabled: true
                    layer.smooth: true
                    visible: false
                  }

                  MultiEffect {
                    anchors.fill: parent
                    source: gpuSleeveFill
                    maskEnabled: true
                    maskSource: gpuSleeveMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                  }
                }
              }

              // Software-backend fill fallback (never instantiated on GPU)
              Loader {
                anchors.fill: parent
                active: !frontSleeve.useGpuSleeve
                sourceComponent: Item {
                  anchors.fill: parent

                  Image {
                    id: heroArtProbe
                    visible: false
                    asynchronous: true
                    cache: false
                    source: frontSleeve.sleeveArtUrl
                    onStatusChanged: if (status === Image.Ready) sleeveFillSoft.requestPaint()
                  }

                  Canvas {
                    id: sleeveFillSoft
                    anchors.fill: parent
                    antialiasing: true
                    renderStrategy: Canvas.Cooperative
                    property color accentCol: deckBoxItem.boxAccent
                    property string artUrl: frontSleeve.sleeveArtUrl
                    onArtUrlChanged: { if (artUrl) loadImage(artUrl); requestPaint() }
                    Component.onCompleted: if (artUrl) loadImage(artUrl)
                    onImageLoaded: requestPaint()
                    onAccentColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                      var ctx = getContext("2d")
                      ctx.reset()
                      ctx.clearRect(0, 0, width, height)
                      var w = width, h = height
                      ctx.save()
                      frontSleeve.traceSleevePath(ctx, w, h, 8, 0)
                      ctx.clip()

                      var bgGrad = ctx.createLinearGradient(0, 0, 0, h)
                      bgGrad.addColorStop(0.0, "#232533")
                      bgGrad.addColorStop(0.55, "#171924")
                      bgGrad.addColorStop(1.0, "#0c0d14")
                      ctx.fillStyle = bgGrad
                      ctx.fillRect(0, 0, w, h)

                      if (artUrl && isImageLoaded(artUrl)) {
                        ctx.save()
                        ctx.globalAlpha = 0.46
                        var iw = heroArtProbe.implicitWidth
                        var ih = heroArtProbe.implicitHeight
                        if (iw > 0 && ih > 0) {
                          var boxRatio = w / h
                          var imgRatio = iw / ih
                          var sx = 0, sy = 0, sw = iw, sh = ih
                          if (imgRatio > boxRatio) {
                            sw = ih * boxRatio
                            sx = (iw - sw) * 0.5
                          } else {
                            sh = iw / boxRatio
                            sy = (ih - sh) * 0.42
                          }
                          ctx.drawImage(artUrl, sx, sy, sw, sh, 0, 0, w, h)
                        } else {
                          ctx.drawImage(artUrl, 0, 0, w, h)
                        }
                        ctx.restore()
                      }

                      var tintGrad = ctx.createLinearGradient(0, 0, 0, h)
                      tintGrad.addColorStop(0.0, "rgba(14,16,24,0.22)")
                      tintGrad.addColorStop(0.55, Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.26))
                      tintGrad.addColorStop(1.0, "rgba(8,9,14,0.88)")
                      ctx.fillStyle = tintGrad
                      ctx.fillRect(0, 0, w, h)

                      var lipGrad = ctx.createLinearGradient(0, 0, 0, 26)
                      lipGrad.addColorStop(0.0, "rgba(255,255,255,0.14)")
                      lipGrad.addColorStop(1.0, "rgba(255,255,255,0.0)")
                      ctx.fillStyle = lipGrad
                      ctx.fillRect(0, 0, w, 26)
                      ctx.restore()
                    }
                  }
                }
              }

              // Centered circular box emblem medallion at the bottom notch
              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -14
                width: 36
                height: 36
                radius: 18
                antialiasing: true
                color: "#11131b"
                border.width: 2
                border.color: deckBoxItem.boxAccent
                z: 25

                ManaGlyph {
                  visible: deckBoxItem.modelData.id === "favourites"
                  anchors.centerIn: parent
                  width: 18
                  height: 18
                  symbol: "M"
                  color: deckBoxItem.boxAccent
                }

                Canvas {
                  id: medallionIcon
                  visible: deckBoxItem.modelData.id !== "favourites"
                  anchors.centerIn: parent
                  width: 24
                  height: 24
                  antialiasing: true
                  renderStrategy: Canvas.Cooperative
                  property string iconType: deckBoxItem.modelData.id
                  property color accentCol: deckBoxItem.boxAccent
                  onIconTypeChanged: requestPaint()
                  onAccentColChanged: requestPaint()
                  onWidthChanged: requestPaint()
                  onHeightChanged: requestPaint()

                  function roundedRectPath(ctx, x, y, w, h, r) {
                    ctx.beginPath()
                    ctx.moveTo(x + r, y)
                    ctx.lineTo(x + w - r, y)
                    ctx.quadraticCurveTo(x + w, y, x + w, y + r)
                    ctx.lineTo(x + w, y + h - r)
                    ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
                    ctx.lineTo(x + r, y + h)
                    ctx.quadraticCurveTo(x, y + h, x, y + h - r)
                    ctx.lineTo(x, y + r)
                    ctx.quadraticCurveTo(x, y, x + r, y)
                    ctx.closePath()
                  }

                  onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    var cx = width / 2
                    var cy = height / 2

                    if (iconType === "all") {
                      // Symmetrical 3-card fanned deck mathematically centered at (cx, cy)
                      var sw = 6.6
                      var sh = 10.2
                      var sr = 1.3
                      var ang = 20 * Math.PI / 180
                      var sideDx = 4.1
                      var sideDy = 0.35

                      // Back-left and back-right tilted cards (exact horizontal mirror)
                      for (var side = -1; side <= 1; side += 2) {
                        ctx.save()
                        ctx.translate(cx + side * sideDx, cy + sideDy)
                        ctx.rotate(side * ang)
                        ctx.globalAlpha = 0.72
                        ctx.fillStyle = accentCol
                        roundedRectPath(ctx, -sw / 2, -sh / 2, sw, sh, sr)
                        ctx.fill()
                        ctx.restore()
                      }

                      // Front-center upright card aligned to exact integer pixel edges
                      var cw = 8.0
                      var ch = 12.0
                      var cr = 1.5
                      ctx.save()
                      roundedRectPath(ctx, cx - cw / 2, cy - ch / 2, cw, ch, cr)
                      ctx.strokeStyle = "#11131b"
                      ctx.lineWidth = 2.0
                      ctx.lineJoin = "round"
                      ctx.stroke()
                      ctx.fillStyle = accentCol
                      ctx.fill()
                      ctx.restore()
                    } else if (iconType === "user") {
                      // Crisp symmetrical rounded "+" centered on exact pixel grid
                      var len = 12.0
                      var thick = 2.0
                      var pr = 1.0
                      ctx.fillStyle = accentCol
                      roundedRectPath(ctx, cx - len / 2, cy - thick / 2, len, thick, pr)
                      ctx.fill()
                      roundedRectPath(ctx, cx - thick / 2, cy - len / 2, thick, len, pr)
                      ctx.fill()
                    }
                  }
                }
              }
            }
          }

          // ---- BOX TITLE, COUNT & DESCRIPTION BELOW ----
          Column {
            anchors.top: boxVisual.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 5

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 8

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: deckBoxItem.modelData.title
                color: deckBoxItem.isSelected ? "#ffffff" : "#cfc7b8"
                font.family: "Noto Serif"
                font.pixelSize: 17
                font.bold: true
              }

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: Math.round(cntPillTxt.implicitWidth) + 12
                radius: 10
                color: Qt.rgba(deckBoxItem.boxAccent.r, deckBoxItem.boxAccent.g, deckBoxItem.boxAccent.b, 0.24)
                border.width: 1
                border.color: deckBoxItem.boxAccent

                PlainText {
                  id: cntPillTxt
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: 0.5
                  text: String(deckBoxItem.cardCount)
                  color: "#f7f4ec"
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                  font.bold: true
                }
              }
            }

            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
              maximumLineCount: 2
              text: deckBoxItem.isEmpty
                ? overlay.t("boxes.emptyMatch", "No themes match the current filter.")
                : deckBoxItem.modelData.subtitle
              color: overlay.barMuted
              opacity: deckBoxItem.isEmpty ? 0.72 : 1.0
              font.family: "Noto Serif"
              font.pixelSize: 12
            }
          }

          MouseArea {
            id: boxMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !deckBoxItem.isEmpty
            cursorShape: deckBoxItem.isEmpty ? Qt.ArrowCursor : Qt.PointingHandCursor
            onPositionChanged: if (!deckBoxItem.isEmpty && overlay.selectedBoxIndex !== deckBoxItem.index) overlay.selectedBoxIndex = deckBoxItem.index
            onClicked: {
              overlay.selectedBoxIndex = deckBoxItem.index
              overlay.confirmSelectedBox()
            }
          }
        }
      }
    }
  }
}
