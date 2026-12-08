import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: arena

  property var strings: null
  property var selectedTheme: null
  property var filteredThemes: []
  property int selectedIndex: 0
  property string currentThemeSlug: ""
  property bool isFavourite: false
  property int wallpaperIndex: 0
  property bool animateCard: true
  property bool loading: false
  property bool isPeek: false
  property string previewFit: "cover"

  // Bound filter/control state (inlaid into the top horizon of the playing table)
  property string searchText: ""
  property string colorFilterHex: ""
  property string sourceTab: "all"
  property string modeFilter: "all"
  property string sortMode: "name_asc"
  property string activeModal: "none"

  // Theme-synced animated colors from DeckView (100% GPU SceneGraph)
  property color focusedBg: "#161822"
  property color focusedSurface: "#222638"
  property color focusedFg: "#d4d8ec"
  property color focusedAccent: "#7aa2f7"
  property color focusedRed: "#f7768e"
  property color focusedYellow: "#e0af68"
  property color focusedGreen: "#9ece6a"
  property bool focusedIsLight: false
  property color chromeBg: Qt.rgba(0.08, 0.09, 0.12, 0.90)
  property color chromeSurface: Qt.rgba(0.14, 0.16, 0.22, 0.84)
  property color chromeOutline: Qt.rgba(0.48, 0.64, 0.97, 0.55)
  property color chromeSubtleBorder: Qt.rgba(1, 1, 1, 0.18)
  property color chromeFg: "#f2f5fc"
  property color chromeMuted: "#b4bdd2"
  property color chromePlaceholder: "#737d94"
  property color chromeAccentFill: Qt.rgba(0.48, 0.64, 0.97, 0.26)
  property color chromeAccentInk: "#12141a"

  // Cast animation state (driven when user applies a theme)
  property bool casting: false
  property real altarPresence: 1.0
  property real castWaveScale: 0.45
  property real castWaveOpacity: 0.0
  property real castFlashOpacity: 0.0
  property real castCardLiftY: 0
  property real castCardScale: 1.0
  property real castTiltExtra: 0

  // Signals to DeckView
  signal searchEdited(string text)
  signal searchCleared()
  signal searchSubmitted()
  signal colorSearchToggled()
  signal sourceTabSelected(string tab)
  signal modeFilterSelected(string mode)
  signal sortCycled()
  signal randomRequested()
  signal forgeRequested()
  signal dismissRequested()
  signal spectrumJumpRequested(real pos)
  signal favouriteToggled()
  signal applyRequested()
  signal wallpaperSelected(int wpIndex)
  signal peekRequested()
  signal deleteRequested()
  signal focusDeckRequested()
  signal castAnimationFinished()

  readonly property bool searchHasFocus: searchInput.activeFocus
  function focusSearch() {
    searchInput.forceActiveFocus()
    searchInput.selectAll()
  }
  function blurSearch() {
    searchInput.focus = false
  }

  function t(key, fallback) {
    if (!strings) return fallback
    var val = strings.t(key)
    return val === key && fallback ? fallback : val
  }

  function playCastAnimation() {
    if (Commons.Style.duration(100) === 0) {
      castAnimationFinished()
      return
    }
    casting = true
    castAnim.restart()
  }

  function resetCastState() {
    castAnim.stop()
    casting = false
    castWaveScale = 0.45
    castWaveOpacity = 0.0
    castFlashOpacity = 0.0
    castCardLiftY = 0
    castCardScale = 1.0
    castTiltExtra = 0
  }

  // Smaller played card seated low on the playing table (overlapping ~1/4 of adjacent hand cards)
  readonly property int playedCardHeight: Math.round(Math.max(246, Math.min(300, height * 0.44)))
  readonly property int playedCardWidth: Math.round(playedCardHeight / 1.397)

  // Screen-space Y of the lowered Summoning Altar inside `arena` (accounts for 22 deg X-tilt around 0.62*height)
  readonly property real altarLocalCenterY: playedCardSlot.y + playedCardSlot.height / 2 + 4
  readonly property real altarCenterY: Math.round(height * 0.62 + (altarLocalCenterY - height * 0.62) * 0.927)

  readonly property var themeWallpapers: (selectedTheme && Array.isArray(selectedTheme.wallpapers))
    ? selectedTheme.wallpapers.slice(0, 9) : []
  readonly property var manaPoolColors: (selectedTheme && selectedTheme.colors)
    ? [
        selectedTheme.colors.accent,
        selectedTheme.colors.red,
        selectedTheme.colors.yellow,
        selectedTheme.colors.green,
        selectedTheme.colors.cyan,
        selectedTheme.colors.magenta
      ] : []

  // Quick GPU-only theme-switch ripple on the Summoning Altar
  property real switchWaveScale: 0.6
  property real switchWaveOpacity: 0.0
  property string _lastPlayedSlug: ""

  onSelectedThemeChanged: {
    var slug = selectedTheme ? selectedTheme.slug : ""
    if (slug && slug !== _lastPlayedSlug) {
      _lastPlayedSlug = slug
      if (!casting && Commons.Style.duration(100) > 0) {
        switchAnim.restart()
      }
    }
  }

  ParallelAnimation {
    id: switchAnim
    NumberAnimation {
      target: arena
      property: "switchWaveScale"
      from: 0.52
      to: 1.85
      duration: Commons.Style.duration(200)
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: arena
      property: "switchWaveOpacity"
      from: 0.50
      to: 0.0
      duration: Commons.Style.duration(200)
      easing.type: Easing.OutCubic
    }
  }

  // Snappy 300ms MTG Arena card-cast slam animation (runs concurrently with omarchy-theme-set)
  SequentialAnimation {
    id: castAnim
    ParallelAnimation {
      NumberAnimation { target: arena; property: "castCardLiftY"; to: -22; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castCardScale"; to: 1.08; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castTiltExtra"; to: -8; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castFlashOpacity"; from: 0.0; to: 0.45; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
    }
    ParallelAnimation {
      NumberAnimation { target: arena; property: "castCardLiftY"; to: 10; duration: Commons.Style.duration(140); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castCardScale"; to: 0.94; duration: Commons.Style.duration(140); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castTiltExtra"; to: 6; duration: Commons.Style.duration(140); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castWaveScale"; from: 0.45; to: 2.35; duration: Commons.Style.duration(220); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castWaveOpacity"; from: 0.85; to: 0.0; duration: Commons.Style.duration(220); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castFlashOpacity"; to: 0.0; duration: Commons.Style.duration(220); easing.type: Easing.OutCubic }
    }
    ScriptAction {
      script: {
        arena.casting = false
        arena.castAnimationFinished()
      }
    }
  }

  // ---- UNIFIED GPU-ACCELERATED ANGLED 3D PLAYING TABLE ----
  Item {
    id: tablePlane
    anchors.centerIn: parent
    width: parent.width
    height: parent.height

    transform: Rotation {
      origin.x: tablePlane.width / 2
      origin.y: tablePlane.height * 0.62
      axis { x: 1; y: 0; z: 0 }
      angle: 22
    }

    MouseArea {
      anchors.fill: parent
      onClicked: arena.focusDeckRequested()
    }

    // Deep cast shadow underneath the angled playing table
    Rectangle {
      anchors.fill: tableSurface
      anchors.topMargin: 16
      anchors.bottomMargin: -16
      anchors.leftMargin: 10
      anchors.rightMargin: 10
      radius: 18
      color: Qt.rgba(0, 0, 0, 0.44)
    }

    // 3D front slab thickness lip along the near edge of the table
    Rectangle {
      anchors.left: tableSurface.left
      anchors.right: tableSurface.right
      anchors.top: tableSurface.bottom
      anchors.topMargin: -6
      anchors.leftMargin: 4
      anchors.rightMargin: 4
      height: 14
      radius: 6
      border.width: 1
      border.color: arena.chromeOutline
      gradient: Gradient {
        GradientStop { position: 0.0; color: arena.focusedSurface }
        GradientStop { position: 0.45; color: arena.focusedBg }
        GradientStop { position: 1.0; color: "#050608" }
      }
    }

    // Main Angled Tabletop Playmat Surface (100% GPU SceneGraph)
    Rectangle {
      id: tableSurface
      anchors.fill: parent
      anchors.margins: 4
      radius: 14
      clip: true
      border.width: 2
      border.color: arena.chromeOutline
      gradient: Gradient {
        GradientStop { position: 0.00; color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.94 : 0.93) }
        GradientStop { position: 0.45; color: Qt.rgba(arena.focusedSurface.r, arena.focusedSurface.g, arena.focusedSurface.b, arena.focusedIsLight ? 0.92 : 0.90) }
        GradientStop { position: 1.00; color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.95 : 0.94) }
      }

      // Inner engraved playmat frame border (starts below inlaid top console & keybar)
      Rectangle {
        anchors.fill: parent
        anchors.topMargin: 98
        anchors.bottomMargin: 16
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        radius: 10
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.34 : 0.30)
      }

      // Battlefield lane lines
      Repeater {
        model: [0.16, 0.33, 0.50, 0.67, 0.84]
        delegate: Rectangle {
          required property real modelData
          x: Math.round(tableSurface.width * modelData)
          y: 98
          width: 1
          height: tableSurface.height - 114
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }
      Repeater {
        model: [0.28, 0.58, 0.84]
        delegate: Rectangle {
          required property real modelData
          x: 18
          y: Math.round(98 + (tableSurface.height - 114) * modelData)
          width: tableSurface.width - 36
          height: modelData === 0.58 ? 2 : 1
          color: modelData === 0.58
            ? Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.26 : 0.24)
            : Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }

      // Left & Right Wing Zone Mats inlaid on the battlefield
      Rectangle {
        x: Math.round(tableSurface.width * 0.032)
        y: Math.round(98 + (tableSurface.height - 114) * 0.10)
        width: Math.round(tableSurface.width * 0.29)
        height: Math.round((tableSurface.height - 114) * 0.80)
        radius: 10
        color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.30 : 0.34)
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.22)
      }
      Rectangle {
        x: Math.round(tableSurface.width * 0.678)
        y: Math.round(98 + (tableSurface.height - 114) * 0.10)
        width: Math.round(tableSurface.width * 0.29)
        height: Math.round((tableSurface.height - 114) * 0.80)
        radius: 10
        color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.30 : 0.34)
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.22)
      }

      // ---- LOWER-CENTER SUMMONING ALTAR (Concentric GPU Mana Rings & Ripples) ----
      Item {
        id: altarCenter
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(playedCardSlot.y + playedCardSlot.height / 2 - height / 2)
        width: Math.min(tableSurface.width * 0.36, 410)
        height: Math.min((tableSurface.height - 114) * 0.68, 296)

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.96
          height: parent.height * 0.96
          radius: width / 2
          color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.15 : 0.19)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.86
          height: parent.height * 0.86
          radius: width / 2
          color: "transparent"
          border.width: 2
          border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.56 : 0.52)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.66
          height: parent.height * 0.66
          radius: width / 2
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.24 : 0.22)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.75
          height: parent.height * 0.75
          radius: width / 2
          scale: arena.switchWaveScale
          opacity: arena.switchWaveOpacity
          visible: opacity > 0.01
          color: "transparent"
          border.width: 3
          border.color: arena.focusedAccent
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.82
          height: parent.height * 0.82
          radius: width / 2
          scale: arena.castWaveScale
          opacity: arena.castWaveOpacity
          visible: opacity > 0.01
          color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.14)
          border.width: 4
          border.color: Qt.lighter(arena.focusedAccent, 1.35)
        }
      }

      // Bright tabletop mana flash during card cast slam
      Rectangle {
        anchors.fill: parent
        color: arena.focusedAccent
        opacity: arena.castFlashOpacity * 0.26
        visible: opacity > 0.005
      }

      // ---- 1. INLAID TOP COMMAND RAIL + SPECTRUM CONDUIT + KEYBOARD HELP LINE ----
      Column {
        id: horizonRail
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 4
        z: 40

        Rectangle {
          id: railBar
          width: parent.width
          height: 38
          radius: 8
          color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.78 : 0.76)
          border.width: 1
          border.color: arena.chromeSubtleBorder

          MouseArea { anchors.fill: parent }

          Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Row {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 6

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0638}"
                color: arena.focusedAccent
                font.family: Commons.Style.font.family
                font.pixelSize: 16
              }

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: arena.t("app.title", "Theme Deck")
                color: arena.chromeFg
                font.family: "Noto Serif"
                font.pixelSize: 13
                font.bold: true
              }

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: deckCountTxt.implicitWidth + 10
                radius: 9
                color: arena.chromeSurface
                border.width: 1
                border.color: arena.chromeSubtleBorder

                PlainText {
                  id: deckCountTxt
                  anchors.centerIn: parent
                  text: String(arena.filteredThemes.length)
                  color: arena.chromeMuted
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                }
              }
            }

            Rectangle {
              width: Math.min(200, Math.max(132, railBar.width * 0.16))
              height: 26
              radius: 6
              anchors.verticalCenter: parent.verticalCenter
              color: arena.chromeSurface
              border.width: 1
              border.color: searchInput.activeFocus ? arena.focusedAccent : arena.chromeSubtleBorder

              PlainText {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0349}"
                color: arena.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 11
              }

              PlainText {
                anchors.left: searchIcon.right
                anchors.leftMargin: 5
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                visible: !searchInput.text
                text: arena.t("search.placeholder", "Search themes, mana, hex…")
                color: arena.chromePlaceholder
                font.family: Commons.Style.font.family
                font.pixelSize: 10
                elide: Text.ElideRight
              }

              TextInput {
                id: searchInput
                anchors.left: searchIcon.right
                anchors.leftMargin: 5
                anchors.right: clearSearchBtn.visible ? clearSearchBtn.left : parent.right
                anchors.rightMargin: 5
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                verticalAlignment: TextInput.AlignVCenter
                text: arena.searchText
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 11
                maximumLength: 64
                selectByMouse: true
                onTextEdited: arena.searchEdited(text)
                Keys.onEscapePressed: {
                  if (arena.searchText) arena.searchCleared()
                  else arena.focusDeckRequested()
                }
                Keys.onReturnPressed: arena.searchSubmitted()
                Keys.onDownPressed: arena.searchSubmitted()
              }

              PlainText {
                id: clearSearchBtn
                visible: arena.searchText.length > 0
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                text: "✕"
                color: arena.chromeMuted
                font.family: Commons.Style.font.family
                font.pixelSize: 10
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -4
                  cursorShape: Qt.PointingHandCursor
                  onClicked: arena.searchCleared()
                }
              }
            }

            Rectangle {
              height: 26
              width: colorBtnRow.implicitWidth + 14
              radius: 6
              anchors.verticalCenter: parent.verticalCenter
              color: (arena.colorFilterHex || arena.activeModal === "colorSearch")
                ? arena.chromeAccentFill : arena.chromeSurface
              border.width: 1
              border.color: (arena.colorFilterHex || arena.activeModal === "colorSearch")
                ? arena.focusedAccent : arena.chromeSubtleBorder

              Row {
                id: colorBtnRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                  visible: arena.colorFilterHex.length > 0
                  width: 10
                  height: 10
                  radius: 5
                  anchors.verticalCenter: parent.verticalCenter
                  color: arena.colorFilterHex || arena.focusedAccent
                  border.width: 1
                  border.color: arena.chromeFg
                }

                PlainText {
                  visible: arena.colorFilterHex.length === 0
                  anchors.verticalCenter: parent.verticalCenter
                  text: "\u{F03D8}"
                  color: arena.focusedAccent
                  font.family: Commons.Style.font.family
                  font.pixelSize: 12
                }

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: arena.colorFilterHex ? arena.colorFilterHex.toUpperCase() : arena.t("action.colorSearch", "Color")
                  color: arena.chromeFg
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.colorSearchToggled()
              }
            }
          }

          Row {
            anchors.centerIn: parent
            spacing: 3
            visible: railBar.width >= 880

            Repeater {
              model: [
                { id: "all",        lbl: arena.t("tab.all", "All") },
                { id: "builtin",    lbl: arena.t("tab.builtin", "Built-In") },
                { id: "user",       lbl: arena.t("tab.user", "User") },
                { id: "favourites", lbl: "★ " + arena.t("tab.favourites", "Favourites") }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool sel: arena.sourceTab === modelData.id
                height: 26
                width: tabTxt.implicitWidth + 14
                radius: 6
                color: sel ? arena.chromeAccentFill : "transparent"
                border.width: sel ? 1 : 0
                border.color: arena.focusedAccent

                PlainText {
                  id: tabTxt
                  anchors.centerIn: parent
                  text: modelData.lbl
                  color: sel ? arena.chromeFg : arena.chromeMuted
                  font.family: Commons.Style.font.family
                  font.pixelSize: 11
                  font.bold: sel
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: arena.sourceTabSelected(modelData.id)
                }
              }
            }
          }

          Row {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            Rectangle {
              height: 26
              width: modeRow.implicitWidth + 6
              radius: 6
              color: arena.chromeSurface
              border.width: 1
              border.color: arena.chromeSubtleBorder

              Row {
                id: modeRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                  model: [
                    { id: "all",   lbl: arena.t("mode.all", "All") },
                    { id: "dark",  lbl: "\u{F0594}" },
                    { id: "light", lbl: "\u{F0599}" }
                  ]
                  delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: arena.modeFilter === modelData.id
                    height: 20
                    width: Math.max(24, modeLbl.implicitWidth + 10)
                    radius: 5
                    color: sel ? arena.chromeAccentFill : "transparent"
                    border.width: sel ? 1 : 0
                    border.color: arena.focusedAccent

                    PlainText {
                      id: modeLbl
                      anchors.centerIn: parent
                      text: modelData.lbl
                      color: sel ? arena.chromeFg : arena.chromeMuted
                      font.family: Commons.Style.font.family
                      font.pixelSize: 10
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: arena.modeFilterSelected(modelData.id)
                    }
                  }
                }
              }
            }

            Rectangle {
              height: 26
              width: sortRow.implicitWidth + 12
              radius: 6
              color: arena.chromeSurface
              border.width: 1
              border.color: arena.chromeSubtleBorder

              Row {
                id: sortRow
                anchors.centerIn: parent
                spacing: 4

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "\u{F04BA}"
                  color: arena.chromeMuted
                  font.family: Commons.Style.font.family
                  font.pixelSize: 11
                }

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: arena.t("sort." + arena.sortMode, arena.sortMode)
                  color: arena.chromeFg
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.sortCycled()
              }
            }

            Rectangle {
              width: 26
              height: 26
              radius: 6
              color: arena.chromeSurface
              border.width: 1
              border.color: arena.chromeSubtleBorder

              PlainText {
                anchors.centerIn: parent
                text: "\u{F049F}"
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 12
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.randomRequested()
              }
            }

            Rectangle {
              height: 26
              width: forgeRow.implicitWidth + 12
              radius: 6
              color: arena.chromeAccentFill
              border.width: 1
              border.color: arena.focusedAccent

              Row {
                id: forgeRow
                anchors.centerIn: parent
                spacing: 3

                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "\u{F0415}"
                  color: arena.chromeFg
                  font.family: Commons.Style.font.family
                  font.pixelSize: 11
                }
                PlainText {
                  anchors.verticalCenter: parent.verticalCenter
                  text: arena.t("action.newTheme", "Forge")
                  color: arena.chromeFg
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                  font.bold: true
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.forgeRequested()
              }
            }

            Rectangle {
              width: 26
              height: 26
              radius: 6
              color: arena.chromeSurface
              border.width: 1
              border.color: arena.chromeSubtleBorder

              PlainText {
                anchors.centerIn: parent
                text: "✕"
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 10
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.dismissRequested()
              }
            }
          }
        }

        // Inlaid Spectrum Mana Conduit
        SpectrumRibbon {
          width: parent.width
          deck: arena.filteredThemes
          selectedIndex: arena.selectedIndex
          borderColor: arena.chromeOutline
          needleFill: arena.chromeFg
          needleBorder: arena.focusedBg
          onJumpRequested: function(pos) { arena.spectrumJumpRequested(pos) }
        }

        // Inlaid Keyboard Help Line (moved to the top of the playing table!)
        Rectangle {
          id: inlaidKeyBar
          width: parent.width
          height: 20
          radius: 5
          color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.64 : 0.64)
          border.width: 1
          border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, 0.12)

          PlainText {
            anchors.centerIn: parent
            width: parent.width - 16
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: arena.t("deck.hints", "←/→ Browse · ↑/↓ Jump 5 · Enter Cast · Space Peek · W Wallpaper · F Fav · S Sort · R Random · C Color · N Forge · / Search · Esc Close")
            color: arena.chromeMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 10
          }
        }
      }

      // ---- 2. MIDDLE-TOP CAST BUTTON (Centered above the Battlefield, no "Theme" word!) ----
      Rectangle {
        id: castButton
        visible: arena.selectedTheme !== null
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(horizonRail.y + horizonRail.height + 16)
        width: 196
        height: 46
        radius: 23
        z: 38
        readonly property bool isCurrent: !!(arena.selectedTheme && arena.selectedTheme.slug === arena.currentThemeSlug)
        color: isCurrent
          ? Qt.rgba(arena.focusedGreen.r, arena.focusedGreen.g, arena.focusedGreen.b, 0.28)
          : arena.focusedAccent
        border.width: 2
        border.color: isCurrent ? arena.focusedGreen : Qt.lighter(arena.focusedAccent, 1.28)

        // Subtle elevation shadow beneath Cast button
        Rectangle {
          anchors.fill: parent
          anchors.topMargin: 5
          anchors.bottomMargin: -5
          radius: parent.radius
          color: Qt.rgba(0, 0, 0, 0.34)
          z: -1
        }

        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.topMargin: 2
          anchors.leftMargin: 18
          anchors.rightMargin: 18
          height: 2
          radius: 1
          color: Qt.rgba(1, 1, 1, 0.35)
        }

        Column {
          anchors.centerIn: parent
          spacing: 1

          PlainText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: arena.casting
              ? ("\u{F0068}  Casting…")
              : (castButton.isCurrent
                  ? ("✓  " + arena.t("action.applied", "Active"))
                  : ("\u{F0068}  " + arena.t("action.apply", "Cast")))
            color: castButton.isCurrent ? arena.chromeFg : arena.chromeAccentInk
            font.family: "Noto Serif"
            font.pixelSize: 15
            font.bold: true
          }

          PlainText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: arena.casting ? "APPLYING" : (castButton.isCurrent ? "ENTER TO RE-CAST" : "PRESS ENTER")
            color: castButton.isCurrent
              ? arena.chromeMuted
              : Qt.rgba(arena.chromeAccentInk.r, arena.chromeAccentInk.g, arena.chromeAccentInk.b, 0.72)
            font.family: Commons.Style.font.family
            font.pixelSize: 9
            font.letterSpacing: 1.0
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: arena.applyRequested()
        }
      }

      // ---- 3. LEFT SIDE OF TABLE: FLOATING ANGLED CIRCULAR MANA POOL + THEME CREST ----
      Column {
        id: leftWing
        visible: arena.selectedTheme !== null
        x: Math.round(tableSurface.width * 0.032 + (tableSurface.width * 0.29 - width) / 2)
        y: Math.round(98 + (tableSurface.height - 114 - height) * 0.44)
        width: Math.min(276, Math.round(tableSurface.width * 0.27))
        spacing: 14
        z: 25

        // Floating Circular Ring of Mana Orbs laid at an angle over the left battlefield mat
        Item {
          id: manaRingContainer
          anchors.horizontalCenter: parent.horizontalCenter
          width: 176
          height: 176

          // Soft ambient float bob
          property real floatY: 0
          SequentialAnimation on floatY {
            running: arena.animateCard && arena.visible && Commons.Style.duration(100) > 0
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: -5; duration: 2200; easing.type: Easing.InOutSine }
            NumberAnimation { from: -5; to: 0; duration: 2200; easing.type: Easing.InOutSine }
          }

          // Soft layered elliptical float shadow on the playmat below the levitating ring
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -10
            width: 154
            height: 30
            radius: 15
            color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.06 : 0.16)
          }
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -7
            width: 118
            height: 20
            radius: 10
            color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.08 : 0.20)
          }

          // Angled Floating Mana Ring Plane
          Item {
            id: manaRingDisk
            anchors.horizontalCenter: parent.horizontalCenter
            y: manaRingContainer.floatY
            width: 168
            height: 168

            transform: [
              Rotation {
                origin.x: manaRingDisk.width / 2
                origin.y: manaRingDisk.height / 2
                axis { x: 1; y: 0; z: 0 }
                angle: 28
              },
              Rotation {
                origin.x: manaRingDisk.width / 2
                origin.y: manaRingDisk.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: 14
              },
              Rotation {
                origin.x: manaRingDisk.width / 2
                origin.y: manaRingDisk.height / 2
                axis { x: 0; y: 0; z: 1 }
                angle: -8
              }
            ]

            // Subtle radial mana aura behind the orb circle
            Rectangle {
              anchors.centerIn: parent
              width: 158
              height: 158
              radius: 79
              color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.14 : 0.18)
              border.width: 1
              border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.45)
            }

            // Inner connecting arcane ring passing right through the 6 orb centers
            Rectangle {
              anchors.centerIn: parent
              width: 118
              height: 118
              radius: 59
              color: "transparent"
              border.width: 2
              border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, 0.24)
            }

            // Central Mana Identity Medallion inside the circle of orbs
            Rectangle {
              anchors.centerIn: parent
              width: 52
              height: 52
              radius: 26
              color: arena.chromeBg
              border.width: 2
              border.color: arena.focusedAccent

              PlainText {
                anchors.centerIn: parent
                text: arena.selectedTheme && arena.selectedTheme.mana ? arena.selectedTheme.mana.identity : "U"
                color: arena.focusedAccent
                font.family: "Noto Serif"
                font.pixelSize: 20
                font.bold: true
              }
            }

            // The 6 Theme Mana Orbs arranged evenly around the floating circle (60 deg apart)
            Repeater {
              model: arena.manaPoolColors
              delegate: Item {
                required property var modelData
                required property int index
                readonly property real angleRad: (index * 60 - 90) * Math.PI / 180
                readonly property real orbitR: 59
                width: 30
                height: 30
                x: Math.round(manaRingDisk.width / 2 + Math.cos(angleRad) * orbitR - width / 2)
                y: Math.round(manaRingDisk.height / 2 + Math.sin(angleRad) * orbitR - height / 2)

                // Soft orb glow
                Rectangle {
                  anchors.centerIn: parent
                  width: 34
                  height: 34
                  radius: 17
                  color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, 0.30)
                }

                // Polished spherical mana orb
                Rectangle {
                  anchors.fill: parent
                  radius: 15
                  color: modelData
                  border.width: 2
                  border.color: Qt.darker(modelData, 1.45)

                  // Top glossy specular highlight
                  Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 3
                    width: 14
                    height: 6
                    radius: 3
                    color: Qt.rgba(1, 1, 1, 0.42)
                  }
                }
              }
            }
          }
        }

        // Theme Crest + Compact Utility Relic Pills (Favourite, Peek, Delete)
        Column {
          width: parent.width
          spacing: 8

          PlainText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: arena.selectedTheme ? arena.selectedTheme.name : ""
            color: arena.chromeFg
            font.family: "Noto Serif"
            font.pixelSize: 17
            font.bold: true
            elide: Text.ElideRight
          }

          PlainText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: arena.selectedTheme
              ? ((arena.selectedTheme.mana ? arena.selectedTheme.mana.label : "") + "  ·  "
                 + arena.selectedTheme.mode.toUpperCase() + "  ·  "
                 + String(arena.selectedTheme.colors.accent || "").toUpperCase())
              : ""
            color: arena.chromeMuted
            font.family: Commons.Style.font.family
            font.pixelSize: 10
            elide: Text.ElideRight
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Rectangle {
              height: 32
              width: 38
              radius: 16
              color: arena.isFavourite
                ? Qt.rgba(arena.focusedYellow.r, arena.focusedYellow.g, arena.focusedYellow.b, 0.24)
                : arena.chromeBg
              border.width: 1
              border.color: arena.isFavourite ? arena.focusedYellow : arena.chromeOutline

              PlainText {
                anchors.centerIn: parent
                text: arena.isFavourite ? "★" : "☆"
                color: arena.isFavourite ? arena.focusedYellow : arena.chromeFg
                font.family: "Noto Serif"
                font.pixelSize: 14
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.favouriteToggled()
              }
            }

            Rectangle {
              height: 32
              width: 38
              radius: 16
              color: arena.chromeBg
              border.width: 1
              border.color: arena.chromeOutline

              PlainText {
                anchors.centerIn: parent
                text: "\u{F0208}"
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 13
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.peekRequested()
              }
            }

            Rectangle {
              visible: !!(arena.selectedTheme && arena.selectedTheme.deletable)
              height: 32
              width: 38
              radius: 16
              color: Qt.rgba(arena.focusedRed.r, arena.focusedRed.g, arena.focusedRed.b, 0.22)
              border.width: 1
              border.color: arena.focusedRed

              PlainText {
                anchors.centerIn: parent
                text: "\u{F01B4}"
                color: arena.focusedRed
                font.family: Commons.Style.font.family
                font.pixelSize: 13
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.deleteRequested()
              }
            }
          }
        }
      }

      // ---- 4. LOWER-CENTER ALTAR ANCHOR (Close to Hand, Overlapping ~1/4 of Hand Cards!) ----
      Item {
        id: playedCardSlot
        anchors.horizontalCenter: parent.horizontalCenter
        // Anchored right at the front of the playing table so the played card naturally sits close to the hand
        y: Math.round(tableSurface.height - height + 4)
        width: arena.playedCardWidth
        height: arena.playedCardHeight
        z: 30

        Rectangle {
          visible: arena.selectedTheme === null
          anchors.centerIn: parent
          width: emptyTxt.implicitWidth + 44
          height: 50
          radius: 12
          color: arena.chromeBg
          border.width: 1
          border.color: arena.chromeOutline

          PlainText {
            id: emptyTxt
            anchors.centerIn: parent
            text: arena.loading
              ? arena.t("deck.loading", "Shuffling theme deck…")
              : arena.t("deck.empty", "No theme cards match this filter.")
            color: arena.chromeFg
            font.family: "Noto Serif"
            font.pixelSize: 14
          }
        }
      }

      // ---- 5. RIGHT SIDE OF TABLE: BORDERLESS FLOATING LANDSCAPE WALLPAPER CARDS GRID ----
      Column {
        id: rightWing
        visible: arena.selectedTheme !== null && arena.themeWallpapers.length > 0
        x: Math.round(tableSurface.width * 0.678 + (tableSurface.width * 0.29 - width) / 2)
        y: Math.round(98 + (tableSurface.height - 114 - height) * 0.44)
        width: Math.min(344, Math.round(tableSurface.width * 0.265))
        spacing: 10
        z: 25

        readonly property int wpCount: arena.themeWallpapers.length
        readonly property int gridCols: wpCount <= 1 ? 1 : (wpCount <= 4 ? 2 : 3)
        readonly property int tileGap: 10
        readonly property int tileWidth: Math.floor((width - (gridCols - 1) * tileGap) / gridCols)
        readonly property int tileHeight: Math.round(tileWidth * 0.62)

        Grid {
          id: wpGrid
          anchors.horizontalCenter: parent.horizontalCenter
          columns: rightWing.gridCols
          columnSpacing: rightWing.tileGap
          rowSpacing: rightWing.tileGap

          Repeater {
            model: arena.themeWallpapers
            delegate: Item {
              id: wpCard
              required property var modelData
              required property int index
              readonly property bool isSelectedWp: index === arena.wallpaperIndex

              width: rightWing.tileWidth
              height: rightWing.tileHeight
              scale: isSelectedWp ? 1.06 : (wpArea.containsMouse ? 1.03 : 0.98)
              z: isSelectedWp ? 10 : (wpArea.containsMouse ? 5 : 1)

              Behavior on scale { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

              // Floating shadow beneath each borderless landscape card (luminous accent glow when selected)
              Rectangle {
                x: 2
                y: wpCard.isSelectedWp ? 7 : 5
                width: parent.width
                height: parent.height
                radius: 4
                color: wpCard.isSelectedWp
                  ? Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.55)
                  : Qt.rgba(0, 0, 0, 0.48)
              }

              // Pure borderless floating landscape art card (no borders, no frame!)
              Image {
                anchors.fill: parent
                source: DeckModel.fileUrl(modelData)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                sourceSize.width: 320
                sourceSize.height: 200
                opacity: wpCard.isSelectedWp ? 1.0 : (wpArea.containsMouse ? 0.94 : 0.78)
                Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
              }

              // Subtle bottom-left index pip for multi-wallpaper themes
              Rectangle {
                visible: rightWing.wpCount > 1
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: 4
                height: 15
                width: wpNumTxt.implicitWidth + 8
                radius: 3
                color: wpCard.isSelectedWp
                  ? arena.focusedAccent
                  : Qt.rgba(0.05, 0.06, 0.09, 0.72)

                PlainText {
                  id: wpNumTxt
                  anchors.centerIn: parent
                  text: String(index + 1)
                  color: wpCard.isSelectedWp ? arena.chromeAccentInk : "#eef1f8"
                  font.family: Commons.Style.font.family
                  font.pixelSize: 9
                  font.bold: wpCard.isSelectedWp
                }
              }

              MouseArea {
                id: wpArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: arena.wallpaperSelected(index)
              }
            }
          }
        }
      }
    }
  }
}
