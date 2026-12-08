import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: overlay

  property var strings: null
  property var allThemes: []
  property var favourites: []
  property string currentThemeSlug: ""
  property string activeSourceTab: "all"

  // Draft filter state (editing updates the boxes live without changing the current hand!)
  property string draftSearchText: ""
  property string draftColorHex: ""
  property int draftColorTolerance: 32
  property string draftModeFilter: "all"
  property string draftSortMode: "name_asc"
  property bool colorPopoverOpen: false

  // Live theme-synced chrome colors
  property color focusedBg: "#161822"
  property color focusedSurface: "#222638"
  property color focusedAccent: "#7aa2f7"
  property color focusedRed: "#f7768e"
  property color focusedYellow: "#e0af68"
  property color chromeBg: Qt.rgba(0.08, 0.09, 0.12, 0.94)
  property color chromeSurface: Qt.rgba(0.14, 0.16, 0.22, 0.88)
  property color chromeOutline: Qt.rgba(0.48, 0.64, 0.97, 0.55)
  property color chromeSubtleBorder: Qt.rgba(1, 1, 1, 0.18)
  property color chromeFg: "#f2f5fc"
  property color chromeMuted: "#b4bdd2"
  property color chromePlaceholder: "#737d94"
  property color chromeAccentFill: Qt.rgba(0.48, 0.64, 0.97, 0.26)

  signal boxSelected(string tabId, string search, string colorHex, int colorTol, string mode, string sort)
  signal dismissed()
  signal randomRequested()
  signal forgeRequested()

  readonly property bool searchHasFocus: overlaySearchInput.activeFocus

  function t(key, fallback) {
    if (!strings) return fallback
    var val = strings.t(key)
    return val === key && fallback ? fallback : val
  }

  function openWithState(tab, search, colorHex, colorTol, mode, sort) {
    activeSourceTab = tab || "all"
    draftSearchText = search || ""
    draftColorHex = colorHex || ""
    draftColorTolerance = colorTol > 0 ? colorTol : 32
    draftModeFilter = mode || "all"
    draftSortMode = sort || "name_asc"
    colorPopoverOpen = false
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
      favourites: favourites,
      excludeSlug: currentThemeSlug
    })
  }

  readonly property var allBoxThemes: themesForBox("all")
  readonly property var userBoxThemes: themesForBox("user")
  readonly property var favBoxThemes: themesForBox("favourites")

  readonly property var boxSpecs: [
    {
      id: "all",
      title: overlay.t("box.allTitle", "All Themes"),
      subtitle: overlay.t("box.allDesc", "Every installed built-in and custom theme ready to cast."),
      accent: String(overlay.focusedAccent),
      glyph: "\u{F0638}",
      isStar: false,
      themes: overlay.allBoxThemes
    },
    {
      id: "user",
      title: overlay.t("box.userTitle", "User Themes"),
      subtitle: overlay.t("box.userDesc", "Personal, community, and forged themes in your collection."),
      accent: "#e58a54",
      glyph: "\u{F0415}",
      isStar: false,
      themes: overlay.userBoxThemes
    },
    {
      id: "favourites",
      title: overlay.t("box.favTitle", "Favourites"),
      subtitle: overlay.t("box.favDesc", "Your starred mythic themes kept close at hand."),
      accent: "#e8c15a",
      glyph: "★",
      isStar: true,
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

  // ---- 1. FLAT TOP FILTER BAR (Moved from main screen to top of this overlay) ----
  Rectangle {
    id: topBar
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.topMargin: 20
    anchors.leftMargin: 32
    anchors.rightMargin: 32
    height: 46
    radius: 10
    color: overlay.chromeBg
    border.width: 1
    border.color: overlay.chromeOutline
    z: 40

    SoftShadow {
      anchors.fill: parent
      offset: Qt.vector2d(0, 10)
      radius: parent.radius
      blur: 28
      spread: 1
      color: Qt.rgba(0, 0, 0, 0.52)
      z: -1
    }

    MouseArea { anchors.fill: parent }

    Row {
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
          color: overlay.focusedAccent
          font.family: Commons.Style.font.family
          font.pixelSize: 17
        }

        PlainText {
          anchors.verticalCenter: parent.verticalCenter
          text: overlay.t("app.title", "Theme Deck")
          color: overlay.chromeFg
          font.family: "Noto Serif"
          font.pixelSize: 14
          font.bold: true
        }

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          height: 20
          width: Math.round(totalCountTxt.implicitWidth) + 12
          radius: 10
          color: overlay.chromeSurface
          border.width: 1
          border.color: overlay.chromeSubtleBorder

          PlainText {
            id: totalCountTxt
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 0.5
            text: String(overlay.allBoxThemes.length)
            color: overlay.chromeMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 10
          }
        }
      }

      // Search box (live filters the 3 boxes below)
      Rectangle {
        width: Math.min(260, Math.max(160, topBar.width * 0.20))
        height: 30
        radius: 7
        anchors.verticalCenter: parent.verticalCenter
        color: overlay.chromeSurface
        border.width: 1
        border.color: overlaySearchInput.activeFocus ? overlay.focusedAccent : overlay.chromeSubtleBorder

        PlainText {
          id: searchIcon
          anchors.left: parent.left
          anchors.leftMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          text: "\u{F0349}"
          color: overlay.chromeMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 12
        }

        PlainText {
          anchors.left: searchIcon.right
          anchors.leftMargin: 6
          anchors.right: parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          visible: !overlaySearchInput.text
          text: overlay.t("search.placeholder", "Search themes, mana, hex…")
          color: overlay.chromePlaceholder
          font.family: Commons.Style.font.family
          font.pixelSize: 11
          elide: Text.ElideRight
        }

        TextInput {
          id: overlaySearchInput
          anchors.left: searchIcon.right
          anchors.leftMargin: 6
          anchors.right: clearOverlaySearch.visible ? clearOverlaySearch.left : parent.right
          anchors.rightMargin: 6
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          verticalAlignment: TextInput.AlignVCenter
          text: overlay.draftSearchText
          color: overlay.chromeFg
          font.family: Commons.Style.font.family
          font.pixelSize: 11
          maximumLength: 64
          selectByMouse: true
          onTextEdited: overlay.draftSearchText = text
          Keys.onEscapePressed: {
            if (overlay.draftSearchText) overlay.draftSearchText = ""
            else overlay.dismissed()
          }
          Keys.onReturnPressed: overlaySearchInput.focus = false
        }

        PlainText {
          id: clearOverlaySearch
          visible: overlay.draftSearchText.length > 0
          anchors.right: parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          text: "✕"
          color: overlay.chromeMuted
          font.family: Commons.Style.font.family
          font.pixelSize: 10
          MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: overlay.draftSearchText = ""
          }
        }
      }

      // Color filter toggle
      Rectangle {
        id: colorFilterBtn
        height: 30
        width: Math.round(colorBtnRow.implicitWidth) + 16
        radius: 7
        anchors.verticalCenter: parent.verticalCenter
        color: (overlay.draftColorHex || overlay.colorPopoverOpen)
          ? overlay.chromeAccentFill : overlay.chromeSurface
        border.width: 1
        border.color: (overlay.draftColorHex || overlay.colorPopoverOpen)
          ? overlay.focusedAccent : overlay.chromeSubtleBorder

        Row {
          id: colorBtnRow
          anchors.centerIn: parent
          spacing: 5

          Rectangle {
            visible: overlay.draftColorHex.length > 0
            width: 10
            height: 10
            radius: 5
            anchors.verticalCenter: parent.verticalCenter
            color: overlay.draftColorHex || overlay.focusedAccent
            border.width: 1
            border.color: overlay.chromeFg
          }

          PlainText {
            visible: overlay.draftColorHex.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F03D8}"
            color: overlay.focusedAccent
            font.family: Commons.Style.font.family
            font.pixelSize: 13
          }

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: overlay.draftColorHex ? overlay.draftColorHex.toUpperCase() : overlay.t("action.colorSearch", "Color")
            color: overlay.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.colorPopoverOpen = !overlay.colorPopoverOpen
        }
      }
    }

    // Right controls: Mode filter (All / Dark / Light), Sort, Random, Forge, Close
    Row {
      anchors.right: parent.right
      anchors.rightMargin: 12
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6

      Rectangle {
        height: 30
        width: modeRow.implicitWidth + 8
        radius: 7
        color: overlay.chromeSurface
        border.width: 1
        border.color: overlay.chromeSubtleBorder

        Row {
          id: modeRow
          anchors.centerIn: parent
          spacing: 3

          Repeater {
            model: [
              { id: "all",   lbl: overlay.t("mode.all", "All") },
              { id: "dark",  lbl: "\u{F0594}" },
              { id: "light", lbl: "\u{F0599}" }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool sel: overlay.draftModeFilter === modelData.id
              height: 22
              width: Math.max(26, Math.round(modeLbl.implicitWidth) + 12)
              radius: 5
              color: sel ? overlay.chromeAccentFill : "transparent"
              border.width: sel ? 1 : 0
              border.color: overlay.focusedAccent

              PlainText {
                id: modeLbl
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 0.5
                text: modelData.lbl
                color: sel ? overlay.chromeFg : overlay.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 11
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: overlay.draftModeFilter = modelData.id
              }
            }
          }
        }
      }

      Rectangle {
        height: 30
        width: Math.round(sortRow.implicitWidth) + 16
        radius: 7
        color: overlay.chromeSurface
        border.width: 1
        border.color: overlay.chromeSubtleBorder

        Row {
          id: sortRow
          anchors.centerIn: parent
          spacing: 5

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F04BA}"
            color: overlay.chromeMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: overlay.t("sort." + overlay.draftSortMode, overlay.draftSortMode)
            color: overlay.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.draftSortMode = DeckModel.cycleInList(DeckModel.SORT_MODES, overlay.draftSortMode)
        }
      }

      Rectangle {
        width: 30
        height: 30
        radius: 7
        color: overlay.chromeSurface
        border.width: 1
        border.color: overlay.chromeSubtleBorder

        PlainText {
          anchors.centerIn: parent
          text: "\u{F049F}"
          color: overlay.chromeFg
          font.family: Commons.Style.font.family
          font.pixelSize: 13
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.randomRequested()
        }
      }

      Rectangle {
        height: 30
        width: Math.round(forgeRow.implicitWidth) + 16
        radius: 7
        color: overlay.chromeAccentFill
        border.width: 1
        border.color: overlay.focusedAccent

        Row {
          id: forgeRow
          anchors.centerIn: parent
          spacing: 4

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{F0415}"
            color: overlay.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }
          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            text: overlay.t("action.newTheme", "Forge")
            color: overlay.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 11
            font.bold: true
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.forgeRequested()
        }
      }

      Rectangle {
        width: 30
        height: 30
        radius: 7
        color: overlay.chromeSurface
        border.width: 1
        border.color: overlay.chromeSubtleBorder

        PlainText {
          anchors.centerIn: parent
          text: "✕"
          color: overlay.chromeFg
          font.family: Commons.Style.font.family
          font.pixelSize: 11
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.dismissed()
        }
      }
    }
  }

  // Color Search Popover anchored directly below the overlay top bar
  ColorSearchPopover {
    visible: overlay.colorPopoverOpen
    anchors.top: topBar.bottom
    anchors.left: topBar.left
    anchors.topMargin: 10
    anchors.leftMargin: 160
    z: 90
    strings: overlay.strings
    activeHex: overlay.draftColorHex
    tolerance: overlay.draftColorTolerance
    bgColor: overlay.chromeBg
    surfaceColor: overlay.chromeSurface
    outlineColor: overlay.chromeOutline
    subtleBorderColor: overlay.chromeSubtleBorder
    fgColor: overlay.chromeFg
    mutedColor: overlay.chromeMuted
    accentColor: overlay.focusedAccent
    accentFillColor: overlay.chromeAccentFill
    urgentColor: overlay.focusedRed
    onColorSelected: function(hex) { overlay.draftColorHex = hex }
    onToleranceSelected: function(deg) { overlay.draftColorTolerance = deg }
    onCleared: overlay.draftColorHex = ""
    onCloseRequested: overlay.colorPopoverOpen = false
  }

  // ---- 2. CENTERED FLAT MTG DECK BOXES GALLERY (All · User · Favourites) ----
  Column {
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
        text: overlay.t("boxes.subheading", "Click any deck box to redeal into your hand · Esc to keep current hand")
        color: overlay.chromeMuted
        font.family: Commons.Style.font.family
        font.pixelSize: 12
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
            if (!heroTheme) return ""
            var wps = heroTheme.wallpapers || []
            return wps.length > 0 ? wps[0] : (heroTheme.preview || "")
          }
          readonly property bool hovered: boxMouse.containsMouse && !isEmpty

          width: Math.min(286, Math.max(230, Math.round((overlay.width - 180) / 3.4)))
          height: 364
          opacity: isEmpty ? 0.44 : 1.0

          // Warm luminous glow behind the deck box (like MTG Arena New Decks Unlocked!)
          SoftShadow {
            x: 16
            y: 66
            width: parent.width - 32
            height: 176
            offset: Qt.vector2d(0, 8)
            radius: 26
            blur: deckBoxItem.hovered ? 48 : (deckBoxItem.isCurrentBox ? 34 : 24)
            spread: deckBoxItem.hovered ? 8 : 2
            color: Qt.rgba(deckBoxItem.boxAccent.r, deckBoxItem.boxAccent.g, deckBoxItem.boxAccent.b,
              deckBoxItem.hovered ? 0.56 : (deckBoxItem.isCurrentBox ? 0.34 : 0.20))
            Behavior on blur { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
          }

          // ---- BOX & CARDS STAGE ----
          Item {
            id: boxVisual
            width: parent.width
            height: 256
            y: deckBoxItem.hovered ? -8 : 0
            scale: deckBoxItem.hovered ? 1.03 : 1.0
            Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }

            // Dark interior back wall of the open 3D deck box
            Rectangle {
              x: 24
              y: 118
              width: parent.width - 56
              height: 126
              radius: 6
              color: "#0c0d14"
              border.width: 1
              border.color: Qt.rgba(1, 1, 1, 0.14)
              z: 1
            }

            // 3D Open right side wall (gives authentic angled 3D deck box depth!)
            Canvas {
              id: sideWall
              x: parent.width - 34
              y: 112
              width: 26
              height: 134
              z: 18
              antialiasing: true
              renderStrategy: Canvas.Cooperative
              property color accentCol: deckBoxItem.boxAccent
              onAccentColChanged: requestPaint()
              onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.clearRect(0, 0, width, height)
                ctx.beginPath()
                ctx.moveTo(0, 12)
                ctx.lineTo(width - 2, 0)
                ctx.lineTo(width - 2, height - 12)
                ctx.lineTo(0, height)
                ctx.closePath()
                var g = ctx.createLinearGradient(0, 0, width, height)
                g.addColorStop(0.0, "#242530")
                g.addColorStop(1.0, "#101118")
                ctx.fillStyle = g
                ctx.fill()
                ctx.strokeStyle = "rgba(255,255,255,0.16)"
                ctx.lineWidth = 1
                ctx.stroke()
              }
            }

            // ---- FANNED REAL THEME CARDS STICKING OUT OF THE BOX ----
            Item {
              id: fannedCards
              anchors.fill: parent
              z: 10
              clip: false

              // Empty box fallback: single face-down card back
              DeckCardBack {
                visible: deckBoxItem.isEmpty
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: -4
                y: 26
                width: 140
                height: 196
                opacity: 0.72
              }

              // Right-most fanned card (3rd preview theme, full 214x299 layout scaled cleanly!)
              MtgThemeCard {
                visible: deckBoxItem.previewCards.length >= 3
                width: 214
                height: 299
                scale: 0.68
                transformOrigin: Item.Top
                x: Math.round(parent.width * 0.50 - width / 2 + 44 + (deckBoxItem.hovered ? 8 : 0))
                y: deckBoxItem.hovered ? 12 : 22
                rotation: deckBoxItem.hovered ? 9 : 6
                z: 2
                themeData: deckBoxItem.previewCards.length >= 3 ? deckBoxItem.previewCards[2] : null
                deckIndex: 2
                deckCount: Math.max(1, deckBoxItem.cardCount)
                isCentered: false
                isActiveTheme: false
                isFavourite: !!(themeData && overlay.favourites.indexOf(themeData.slug) !== -1)
                animateBob: false
                showShadow: true
                Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
                Behavior on rotation { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
              }

              // Left-most fanned card (2nd preview theme, full 214x299 layout scaled cleanly!)
              MtgThemeCard {
                visible: deckBoxItem.previewCards.length >= 2
                width: 214
                height: 299
                scale: 0.68
                transformOrigin: Item.Top
                x: Math.round(parent.width * 0.50 - width / 2 - 48 - (deckBoxItem.hovered ? 8 : 0))
                y: deckBoxItem.hovered ? 10 : 20
                rotation: deckBoxItem.hovered ? -9 : -6
                z: 3
                themeData: deckBoxItem.previewCards.length >= 2 ? deckBoxItem.previewCards[1] : null
                deckIndex: 1
                deckCount: Math.max(1, deckBoxItem.cardCount)
                isCentered: false
                isActiveTheme: false
                isFavourite: !!(themeData && overlay.favourites.indexOf(themeData.slug) !== -1)
                animateBob: false
                showShadow: true
                Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
                Behavior on rotation { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
              }

              // Front-and-center hero card sticking proudly out of the box (full 214x299 layout scaled cleanly!)
              MtgThemeCard {
                visible: deckBoxItem.previewCards.length >= 1
                width: 214
                height: 299
                scale: 0.74
                transformOrigin: Item.Top
                x: Math.round(parent.width * 0.50 - width / 2 - 4)
                y: deckBoxItem.hovered ? 0 : 12
                rotation: deckBoxItem.hovered ? -2 : -1
                z: 5
                themeData: deckBoxItem.previewCards.length >= 1 ? deckBoxItem.previewCards[0] : null
                deckIndex: 0
                deckCount: Math.max(1, deckBoxItem.cardCount)
                isCentered: true
                isActiveTheme: false
                isFavourite: !!(themeData && overlay.favourites.indexOf(themeData.slug) !== -1)
                animateBob: false
                showShadow: true
                Behavior on y { NumberAnimation { duration: Commons.Style.duration(200); easing.type: Easing.OutCubic } }
              }
            }

            // ---- SCULPTED NOTCHED FRONT DECK BOX SLEEVE (Covering lower ~42% of cards!) ----
            Item {
              id: frontSleeve
              x: 16
              y: 138
              width: parent.width - 48
              height: 108
              z: 20

              // Grounded soft shadow beneath the deck box
              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 12)
                radius: 8
                blur: 24
                spread: 1
                color: Qt.rgba(0, 0, 0, 0.72)
              }

              // Sculpted curved MTG deck-box front sleeve with clipped U-notch + hero theme art
              Canvas {
                id: sleeveRim
                anchors.fill: parent
                antialiasing: true
                renderStrategy: Canvas.Cooperative
                property color accentCol: deckBoxItem.boxAccent
                property bool lit: deckBoxItem.hovered || deckBoxItem.isCurrentBox
                property string artUrl: DeckModel.fileUrl(deckBoxItem.heroArtPath)
                onArtUrlChanged: {
                  if (artUrl) loadImage(artUrl)
                  requestPaint()
                }
                Component.onCompleted: {
                  if (artUrl) loadImage(artUrl)
                }
                onImageLoaded: requestPaint()
                onAccentColChanged: requestPaint()
                onLitChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                  var ctx = getContext("2d")
                  ctx.reset()
                  ctx.clearRect(0, 0, width, height)
                  var w = width
                  var h = height
                  var r = 6

                  ctx.save()
                  // Authentic MTG deck-box silhouette with sculpted U-notch along the top lip
                  ctx.beginPath()
                  ctx.moveTo(0, r)
                  ctx.arcTo(0, 0, r, 0, r)
                  ctx.lineTo(w * 0.22, 0)
                  ctx.quadraticCurveTo(w * 0.50, 28, w * 0.78, 0)
                  ctx.lineTo(w - r, 0)
                  ctx.arcTo(w, 0, w, r, r)
                  ctx.lineTo(w, h - r)
                  ctx.arcTo(w, h, w - r, h, r)
                  ctx.lineTo(r, h)
                  ctx.arcTo(0, h, 0, h - r, r)
                  ctx.closePath()
                  ctx.clip()

                  // Dark sculpted deck-box base
                  var bgGrad = ctx.createLinearGradient(0, 0, 0, h)
                  bgGrad.addColorStop(0.0, "#232533")
                  bgGrad.addColorStop(0.55, "#171924")
                  bgGrad.addColorStop(1.0, "#0c0d14")
                  ctx.fillStyle = bgGrad
                  ctx.fillRect(0, 0, w, h)

                  // Hero theme art wrapped cleanly inside the curved notched front face
                  if (artUrl && isImageLoaded(artUrl)) {
                    ctx.save()
                    ctx.globalAlpha = 0.42
                    ctx.drawImage(artUrl, 0, 0, w, h)
                    ctx.restore()
                  }

                  // Box-accent tinted atmosphere & bottom vignette
                  var tintGrad = ctx.createLinearGradient(0, 0, 0, h)
                  tintGrad.addColorStop(0.0, "rgba(14,16,24,0.22)")
                  tintGrad.addColorStop(0.55, Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.26))
                  tintGrad.addColorStop(1.0, "rgba(8,9,14,0.88)")
                  ctx.fillStyle = tintGrad
                  ctx.fillRect(0, 0, w, h)

                  // Subtle specular lip sheen along top shoulders
                  var lipGrad = ctx.createLinearGradient(0, 0, 0, 26)
                  lipGrad.addColorStop(0.0, "rgba(255,255,255,0.14)")
                  lipGrad.addColorStop(1.0, "rgba(255,255,255,0.0)")
                  ctx.fillStyle = lipGrad
                  ctx.fillRect(0, 0, w, 26)
                  ctx.restore()

                  // Crisp outer rim stroke following the exact curved notch
                  ctx.beginPath()
                  ctx.moveTo(0.5, r)
                  ctx.arcTo(0.5, 0.5, r, 0.5, r)
                  ctx.lineTo(w * 0.22, 0.5)
                  ctx.quadraticCurveTo(w * 0.50, 28, w * 0.78, 0.5)
                  ctx.lineTo(w - r, 0.5)
                  ctx.arcTo(w - 0.5, 0.5, w - 0.5, r, r)
                  ctx.lineTo(w - 0.5, h - r)
                  ctx.arcTo(w - 0.5, h - 0.5, w - r, h - 0.5, r)
                  ctx.lineTo(r, h - 0.5)
                  ctx.arcTo(0.5, h - 0.5, 0.5, h - r, r)
                  ctx.closePath()
                  ctx.strokeStyle = lit ? accentCol : "rgba(255,255,255,0.22)"
                  ctx.lineWidth = lit ? 2 : 1
                  ctx.stroke()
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
                  visible: deckBoxItem.modelData.isStar
                  anchors.centerIn: parent
                  width: 18
                  height: 18
                  symbol: "M"
                  color: deckBoxItem.boxAccent
                }

                PlainText {
                  visible: !deckBoxItem.modelData.isStar
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: 0.5
                  text: deckBoxItem.modelData.glyph
                  color: deckBoxItem.boxAccent
                  font.family: Commons.Style.font.family
                  font.pixelSize: 16
                  horizontalAlignment: Text.AlignHCenter
                  verticalAlignment: Text.AlignVCenter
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
            anchors.leftMargin: 10
            anchors.rightMargin: 18
            spacing: 5

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 8

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: deckBoxItem.modelData.title
                color: deckBoxItem.hovered ? "#ffffff" : "#f0e7d4"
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
              color: overlay.chromeMuted
              font.family: Commons.Style.font.family
              font.pixelSize: 11
            }
          }

          MouseArea {
            id: boxMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !deckBoxItem.isEmpty
            cursorShape: deckBoxItem.isEmpty ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: {
              overlay.boxSelected(
                deckBoxItem.modelData.id,
                overlay.draftSearchText,
                overlay.draftColorHex,
                overlay.draftColorTolerance,
                overlay.draftModeFilter,
                overlay.draftSortMode
              )
            }
          }
        }
      }
    }
  }
}
