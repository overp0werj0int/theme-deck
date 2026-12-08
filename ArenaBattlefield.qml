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

  // Theme-synced animated colors from DeckView (pure GPU scenegraph — zero Canvas repaints!)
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
  signal wallpaperCycled(int delta)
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

  // Trigger quick card-slam casting animation while omarchy-theme-set runs concurrently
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

  // Smaller played card seated closer to the bottom hand and parallel to the angled playing table
  readonly property int playedCardHeight: Math.round(Math.max(246, Math.min(308, height * 0.54)))
  readonly property int playedCardWidth: Math.round(playedCardHeight / 1.397)

  // Quick GPU-only theme-switch ripple + card-play settle
  property real switchWaveScale: 0.6
  property real switchWaveOpacity: 0.0
  property real playDropY: 0
  property real playScale: 1.0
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
      duration: Commons.Style.duration(190)
      easing.type: Easing.OutCubic
    }
    SequentialAnimation {
      NumberAnimation { target: arena; property: "switchWaveOpacity"; from: 0.52; to: 0.0; duration: Commons.Style.duration(190); easing.type: Easing.OutCubic }
    }
    NumberAnimation {
      target: arena
      property: "playDropY"
      from: 18
      to: 0
      duration: Commons.Style.duration(140)
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: arena
      property: "playScale"
      from: 0.94
      to: 1.0
      duration: Commons.Style.duration(140)
      easing.type: Easing.OutCubic
    }
  }

  // Snappy 300ms MTG Arena card-cast slam animation (runs while omarchy-theme-set switches the desktop!)
  SequentialAnimation {
    id: castAnim
    // Phase 1: Quick telegraphed lift & charge (95ms)
    ParallelAnimation {
      NumberAnimation { target: arena; property: "castCardLiftY"; to: -22; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castCardScale"; to: 1.08; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castTiltExtra"; to: -8; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
      NumberAnimation { target: arena; property: "castFlashOpacity"; from: 0.0; to: 0.45; duration: Commons.Style.duration(95); easing.type: Easing.OutCubic }
    }
    // Phase 2: Decisive slam onto the angled battlefield + expanding mana shockwave (215ms)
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
  // Top command rail, spectrum conduit, battlefield lanes, summoning altar,
  // side wing controls, played card, AND bottom keybind bar ALL live on this
  // single 3D-tilted tabletop plane so everything shares one authentic PC perspective.
  Item {
    id: tablePlane
    anchors.centerIn: parent
    width: parent.width
    height: parent.height

    // Positive X-axis rotation in Qt Quick tilts the top away toward the horizon
    // and brings the bottom toward the player — authentic PC tabletop angle!
    transform: Rotation {
      origin.x: tablePlane.width / 2
      origin.y: tablePlane.height * 0.62
      axis { x: 1; y: 0; z: 0 }
      angle: 22
    }

    // Absorb clicks on the playing table so they don't dismiss the overlay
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

      // Inner engraved playmat frame border
      Rectangle {
        anchors.fill: parent
        anchors.topMargin: 76
        anchors.bottomMargin: 36
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        radius: 10
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.34 : 0.30)
      }

      // Battlefield lane lines (pure GPU hairlines — zero software rasterization!)
      Repeater {
        model: [0.16, 0.32, 0.50, 0.68, 0.84]
        delegate: Rectangle {
          required property real modelData
          x: Math.round(tableSurface.width * modelData)
          y: 76
          width: 1
          height: tableSurface.height - 112
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }
      Repeater {
        model: [0.30, 0.56, 0.80]
        delegate: Rectangle {
          required property real modelData
          x: 18
          y: Math.round(76 + (tableSurface.height - 112) * modelData)
          width: tableSurface.width - 36
          height: modelData === 0.56 ? 2 : 1
          color: modelData === 0.56
            ? Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.26 : 0.24)
            : Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }

      // Left & Right Wing Zone Mats inlaid on the battlefield
      Rectangle {
        x: Math.round(tableSurface.width * 0.035)
        y: Math.round(76 + (tableSurface.height - 112) * 0.16)
        width: Math.round(tableSurface.width * 0.27)
        height: Math.round((tableSurface.height - 112) * 0.72)
        radius: 10
        color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.34 : 0.36)
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.25)
      }
      Rectangle {
        x: Math.round(tableSurface.width * 0.695)
        y: Math.round(76 + (tableSurface.height - 112) * 0.16)
        width: Math.round(tableSurface.width * 0.27)
        height: Math.round((tableSurface.height - 112) * 0.72)
        radius: 10
        color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.34 : 0.36)
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.25)
      }

      // ---- CENTRAL SUMMONING ALTAR (Concentric GPU Mana Rings & Ripples) ----
      Item {
        id: altarCenter
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(playedCardSlot.y + playedCardSlot.height / 2 - height / 2)
        width: Math.min(tableSurface.width * 0.42, 460)
        height: Math.min((tableSurface.height - 112) * 0.78, 330)

        // Soft glowing aura under the played card
        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.96
          height: parent.height * 0.96
          radius: width / 2
          color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.16 : 0.20)
        }

        // Outer Arcane Rune Ring
        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.88
          height: parent.height * 0.88
          radius: width / 2
          color: "transparent"
          border.width: 2
          border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.58 : 0.54)
        }

        // Inner Arcane Ring
        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.68
          height: parent.height * 0.68
          radius: width / 2
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.24 : 0.22)
        }

        // Theme-Switch GPU Ripple Ring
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

        // Cast / Play-Card Shockwave Burst Ring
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

      // ---- INLAID TOP COMMAND RAIL + SPECTRUM CONDUIT (Part of the Playing Table!) ----
      Column {
        id: horizonRail
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 5
        z: 40

        Rectangle {
          id: railBar
          width: parent.width
          height: 40
          radius: 8
          color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.78 : 0.76)
          border.width: 1
          border.color: arena.chromeSubtleBorder

          MouseArea { anchors.fill: parent }

          // Left: Brand + Count + Search + Color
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

          // Center: Source Tabs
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

          // Right: Mode + Sort + Shuffle + Forge + Close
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

        // Inlaid Spectrum Mana Conduit right beneath the command rail
        SpectrumRibbon {
          width: parent.width
          deck: arena.filteredThemes
          selectedIndex: arena.selectedIndex
          borderColor: arena.chromeOutline
          needleFill: arena.chromeFg
          needleBorder: arena.focusedBg
          onJumpRequested: function(pos) { arena.spectrumJumpRequested(pos) }
        }
      }

      // ---- LEFT BATTLEFIELD ZONE (Inlaid Telemetry & Relic Controls) ----
      Column {
        id: leftWing
        visible: arena.selectedTheme !== null
        anchors.verticalCenter: playedCardSlot.verticalCenter
        anchors.right: playedCardSlot.left
        anchors.rightMargin: Math.max(28, Math.round(tableSurface.width * 0.055))
        width: Math.min(264, Math.max(194, Math.round(tableSurface.width * 0.20)))
        spacing: 12
        z: 25

        Rectangle {
          width: parent.width
          height: wingInfoCol.implicitHeight + 20
          radius: 10
          color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.80 : 0.78)
          border.width: 1
          border.color: arena.chromeOutline

          Column {
            id: wingInfoCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 5

            PlainText {
              text: arena.selectedTheme && arena.selectedTheme.mana ? arena.selectedTheme.mana.label : ""
              color: arena.focusedAccent
              font.family: "Noto Serif"
              font.pixelSize: 12
              font.bold: true
            }

            PlainText {
              width: parent.width
              text: arena.selectedTheme ? arena.selectedTheme.name : ""
              color: arena.chromeFg
              font.family: "Noto Serif"
              font.pixelSize: 17
              font.bold: true
              elide: Text.ElideRight
            }

            PlainText {
              width: parent.width
              text: arena.selectedTheme
                ? (arena.selectedTheme.mode.toUpperCase() + "  ·  "
                   + arena.t("card.contrast", "Contrast %1:1").arg(arena.selectedTheme.contrast) + "  ·  "
                   + String(arena.selectedTheme.colors.accent || "").toUpperCase())
                : ""
              color: arena.chromeMuted
              font.family: Commons.Style.font.family
              font.pixelSize: 10
              elide: Text.ElideRight
            }
          }
        }

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 8

          Rectangle {
            height: 32
            width: 36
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
            visible: !!(arena.selectedTheme && arena.selectedTheme.wallpapers && arena.selectedTheme.wallpapers.length > 1)
            height: 32
            width: wpRow.implicitWidth + 16
            radius: 16
            color: arena.chromeBg
            border.width: 1
            border.color: arena.chromeOutline

            Row {
              id: wpRow
              anchors.centerIn: parent
              spacing: 7

              PlainText {
                text: "‹"
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 15
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -5
                  cursorShape: Qt.PointingHandCursor
                  onClicked: arena.wallpaperCycled(-1)
                }
              }

              PlainText {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F02E9} " + (arena.wallpaperIndex + 1) + "/" + (arena.selectedTheme && arena.selectedTheme.wallpapers ? arena.selectedTheme.wallpapers.length : 1)
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 11
              }

              PlainText {
                text: "›"
                color: arena.chromeFg
                font.family: Commons.Style.font.family
                font.pixelSize: 15
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -5
                  cursorShape: Qt.PointingHandCursor
                  onClicked: arena.wallpaperCycled(1)
                }
              }
            }
          }

          Rectangle {
            height: 32
            width: 36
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
            width: 36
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

      // ---- CENTRAL PLAYED THEME CARD (Smaller, Closer to Hand, Parallel to Table!) ----
      // Lives directly inside `tableSurface` so it inherits the exact 22-deg tabletop angle!
      Item {
        id: playedCardSlot
        anchors.horizontalCenter: parent.horizontalCenter
        // Seated in the lower-center zone of the battlefield, close to the front keybar & hand
        y: Math.round(tableSurface.height - 42 - height - Math.max(6, (tableSurface.height - 122 - height) * 0.12) + arena.playDropY + arena.castCardLiftY)
        width: arena.playedCardWidth
        height: arena.playedCardHeight
        scale: arena.playScale * arena.castCardScale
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

        // Contact shadow flat on the playmat directly under the parallel played card
        Rectangle {
          visible: arena.selectedTheme !== null
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          anchors.bottomMargin: -8 - (arena.castCardLiftY < 0 ? -arena.castCardLiftY * 0.35 : 0)
          width: parent.width * (arena.casting ? 0.98 : 0.94)
          height: parent.height * 0.96
          radius: 14
          color: Qt.rgba(0, 0, 0, arena.casting ? 0.56 : 0.42)
        }

        MtgThemeCard {
          id: activeCard
          visible: arena.selectedTheme !== null
          anchors.fill: parent
          themeData: arena.selectedTheme
          deckIndex: arena.selectedIndex
          deckCount: Math.max(1, arena.filteredThemes.length)
          isCentered: true
          isActiveTheme: !!(arena.selectedTheme && arena.selectedTheme.slug === arena.currentThemeSlug)
          isFavourite: arena.isFavourite
          wallpaperIndex: arena.wallpaperIndex
          animateBob: arena.animateCard && !arena.casting

          // Slight dynamic cast-slam pitch relative to the parallel tabletop plane
          transform: Rotation {
            origin.x: activeCard.width / 2
            origin.y: activeCard.height / 2
            axis { x: 1; y: 0; z: 0 }
            angle: arena.castTiltExtra
          }

          onCardClicked: arena.applyRequested()
          onFavouriteToggled: arena.favouriteToggled()
        }
      }

      // ---- RIGHT BATTLEFIELD ZONE (MTG Arena Cast Button + Mana Pool) ----
      Column {
        id: rightWing
        visible: arena.selectedTheme !== null
        anchors.verticalCenter: playedCardSlot.verticalCenter
        anchors.left: playedCardSlot.right
        anchors.leftMargin: Math.max(28, Math.round(tableSurface.width * 0.055))
        width: Math.min(264, Math.max(194, Math.round(tableSurface.width * 0.20)))
        spacing: 12
        z: 25

        Rectangle {
          id: castButton
          width: parent.width
          height: 50
          radius: 25
          readonly property bool isCurrent: !!(arena.selectedTheme && arena.selectedTheme.slug === arena.currentThemeSlug)
          color: isCurrent
            ? Qt.rgba(arena.focusedGreen.r, arena.focusedGreen.g, arena.focusedGreen.b, 0.28)
            : arena.focusedAccent
          border.width: 2
          border.color: isCurrent ? arena.focusedGreen : Qt.lighter(arena.focusedAccent, 1.28)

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
                    : ("\u{F0068}  " + arena.t("action.apply", "Cast Theme")))
              color: castButton.isCurrent ? arena.chromeFg : arena.chromeAccentInk
              font.family: "Noto Serif"
              font.pixelSize: 15
              font.bold: true
            }

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: arena.casting ? "APPLYING THEME" : (castButton.isCurrent ? "ENTER TO RE-APPLY" : "PRESS ENTER")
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

        Rectangle {
          width: parent.width
          height: 54
          radius: 10
          color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.80 : 0.78)
          border.width: 1
          border.color: arena.chromeOutline

          Column {
            anchors.centerIn: parent
            spacing: 6

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "ARENA MANA POOL"
              color: arena.chromeMuted
              font.family: Commons.Style.font.family
              font.pixelSize: 9
              font.letterSpacing: 1.1
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 8

              Repeater {
                model: arena.selectedTheme && arena.selectedTheme.colors
                  ? [
                      arena.selectedTheme.colors.accent,
                      arena.selectedTheme.colors.red,
                      arena.selectedTheme.colors.yellow,
                      arena.selectedTheme.colors.green,
                      arena.selectedTheme.colors.cyan,
                      arena.selectedTheme.colors.magenta
                    ]
                  : []
                delegate: Rectangle {
                  required property var modelData
                  width: 19
                  height: 19
                  radius: 10
                  color: modelData
                  border.width: 1
                  border.color: Qt.darker(modelData, 1.45)

                  Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 2
                    width: 9
                    height: 3
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.35)
                  }
                }
              }
            }
          }
        }
      }

      // ---- INLAID BOTTOM KEYBIND BAR (Engraved Directly into the Front Edge of the Playing Table!) ----
      Rectangle {
        id: inlaidKeyBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.bottomMargin: 8
        height: 22
        radius: 6
        color: Qt.rgba(arena.focusedBg.r, arena.focusedBg.g, arena.focusedBg.b, arena.focusedIsLight ? 0.74 : 0.74)
        border.width: 1
        border.color: arena.chromeSubtleBorder
        z: 35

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
  }
}
