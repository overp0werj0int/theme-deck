import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: arena

  property var strings: null
  property var selectedTheme: null
  property var activeTheme: null
  property var filteredThemes: []
  property int selectedIndex: 0
  property string currentThemeSlug: ""
  property bool isFavourite: false
  property bool activeThemeIsFavourite: false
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

  // Cast & deal animation state
  property bool casting: false
  property real altarPresence: 1.0
  property real dealProgress: 1.0
  property real castWaveScale: 0.45
  property real castWaveOpacity: 0.0
  property real castFlashOpacity: 0.0
  property real castCardLiftY: 0
  property real castCardScale: 1.0
  property real castTiltExtra: 0
  property real oppDissolveProgress: 0.0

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
  signal deckStackClicked()

  readonly property bool searchHasFocus: false
  function focusSearch() {}
  function blurSearch() {}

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
    oppDissolveProgress = 0.0
  }

  // Smaller played card seated low on the playing table (overlapping ~1/4 of adjacent hand cards)
  readonly property int playedCardHeight: Math.round(Math.max(246, Math.min(300, height * 0.44)))
  readonly property int playedCardWidth: Math.round(playedCardHeight / 1.397)

  // Screen-space Y of the lowered card slot inside `arena` (accounts for 22 deg X-tilt around 0.62*height)
  readonly property real altarLocalCenterY: playedCardSlot.y + playedCardSlot.height / 2 + 4
  readonly property real altarCenterY: Math.round(height * 0.62 + (altarLocalCenterY - height * 0.62) * 0.927)
  // Exact screen-space cast landing Y inside our half's summoning altar
  readonly property real castPointLocalY: altarCenter.y + altarCenter.height / 2 + 4
  readonly property real castPointScreenY: Math.round(height * 0.62 + (castPointLocalY - height * 0.62) * 0.927)
  readonly property real castTargetLiftY: castPointScreenY - (altarCenterY + 34)

  // Screen-space center of the top card of the bottom-left Library Deck Stack (origin for dealing cards!)
  readonly property real deckStackLocalX: libraryDeckStack.x + libraryDeckStack.width / 2 + 4
  readonly property real deckStackLocalY: libraryDeckStack.y + libraryDeckStack.height / 2 + 4 - libraryDeckStack.stackThicknessPx
  readonly property real deckStackScreenX: deckStackLocalX
  readonly property real deckStackScreenY: Math.round(height * 0.62 + (deckStackLocalY - height * 0.62) * 0.927)

  readonly property var themeWallpapers: (selectedTheme && selectedTheme.wallpapers && selectedTheme.wallpapers.length > 0)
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

  // Opponent's active theme visuals (top half of table, mirrored V/H)
  readonly property var opponentWallpapers: (activeTheme && activeTheme.wallpapers && activeTheme.wallpapers.length > 0)
    ? activeTheme.wallpapers.slice(0, 9) : []
  readonly property var opponentManaColors: (activeTheme && activeTheme.colors)
    ? [
        activeTheme.colors.accent,
        activeTheme.colors.red,
        activeTheme.colors.yellow,
        activeTheme.colors.green,
        activeTheme.colors.cyan,
        activeTheme.colors.magenta
      ] : []
  readonly property color opponentAccent: (activeTheme && activeTheme.colors && activeTheme.colors.accent)
    ? Qt.color(activeTheme.colors.accent) : arena.focusedAccent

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

  // Smooth MTG Arena card-cast arc: lifts, flies to our half's cast point into 22 deg perspective,
  // and dissolves the opponent's active theme card in shimmering starlight
  SequentialAnimation {
    id: castAnim
    ParallelAnimation {
      NumberAnimation {
        target: arena
        property: "castCardLiftY"
        to: arena.castTargetLiftY * 0.68 - 22
        duration: Commons.Style.duration(145)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castCardScale"
        to: 1.04
        duration: Commons.Style.duration(145)
        easing.type: Easing.OutCubic
      }
      NumberAnimation {
        target: arena
        property: "castTiltExtra"
        to: 8
        duration: Commons.Style.duration(145)
        easing.type: Easing.OutCubic
      }
      NumberAnimation {
        target: arena
        property: "castFlashOpacity"
        from: 0.0
        to: 0.38
        duration: Commons.Style.duration(145)
        easing.type: Easing.OutCubic
      }
    }
    ParallelAnimation {
      NumberAnimation {
        target: arena
        property: "castCardLiftY"
        to: arena.castTargetLiftY
        duration: Commons.Style.duration(235)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castCardScale"
        to: 0.74
        duration: Commons.Style.duration(235)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castTiltExtra"
        to: 22
        duration: Commons.Style.duration(235)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castWaveScale"
        from: 0.48
        to: 2.35
        duration: Commons.Style.duration(340)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castWaveOpacity"
        from: 0.85
        to: 0.0
        duration: Commons.Style.duration(340)
        easing.type: Easing.OutCubic
      }
      NumberAnimation {
        target: arena
        property: "castFlashOpacity"
        to: 0.0
        duration: Commons.Style.duration(340)
        easing.type: Easing.OutCubic
      }
      // Opponent active theme card dissolves cleanly into rising starlight on impact
      SequentialAnimation {
        PauseAnimation { duration: Commons.Style.duration(80) }
        NumberAnimation {
          target: arena
          property: "oppDissolveProgress"
          from: 0.0
          to: 1.0
          duration: Commons.Style.duration(440)
          easing.type: Easing.OutCubic
        }
      }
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

    // Soft blurred cast shadow underneath the angled playing table
    SoftShadow {
      anchors.fill: tableSurface
      offset: Qt.vector2d(0, 20)
      radius: 14
      blur: 42
      spread: 4
      color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.36 : 0.62)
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

      readonly property int arenaTop: 18
      readonly property int arenaBottom: tableSurface.height - 16
      readonly property int arenaH: Math.max(200, arenaBottom - arenaTop)
      readonly property int halfH: Math.round(arenaH / 2)
      readonly property int arenaMidY: arenaTop + halfH

      // Inner engraved playmat frame border (starts below inlaid top console)
      Rectangle {
        anchors.fill: parent
        anchors.topMargin: tableSurface.arenaTop
        anchors.bottomMargin: 16
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        radius: 10
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.34 : 0.30)
      }

      // Subtle darker tint on opponent's top half so the two territories read cleanly
      Rectangle {
        x: 19
        y: tableSurface.arenaTop + 1
        width: tableSurface.width - 38
        height: tableSurface.halfH - 1
        radius: 9
        color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.04 : 0.14)
      }

      // Battlefield vertical lane lines
      Repeater {
        model: [0.16, 0.33, 0.50, 0.67, 0.84]
        delegate: Rectangle {
          required property real modelData
          x: Math.round(tableSurface.width * modelData)
          y: tableSurface.arenaTop
          width: 1
          height: tableSurface.arenaH
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }
      // Quarter-field horizontal lane lines inside opponent half and our half
      Repeater {
        model: [0.25, 0.75]
        delegate: Rectangle {
          required property real modelData
          x: 18
          y: Math.round(tableSurface.arenaTop + tableSurface.arenaH * modelData)
          width: tableSurface.width - 36
          height: 1
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }

      // Centerline Battlefield Divider splitting Opponent's Half (top) and Our Half (bottom)
      Rectangle {
        id: centerDivider
        x: 18
        y: tableSurface.arenaMidY - 1
        width: tableSurface.width - 36
        height: 2
        z: 10
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.00; color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.14) }
          GradientStop { position: 0.28; color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.42 : 0.44) }
          GradientStop { position: 0.50; color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.68 : 0.72) }
          GradientStop { position: 0.72; color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.42 : 0.44) }
          GradientStop { position: 1.00; color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.14) }
        }
      }
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: tableSurface.arenaMidY - 5
        width: 10
        height: 10
        rotation: 45
        radius: 2
        z: 11
        color: arena.focusedBg
        border.width: 2
        border.color: arena.focusedAccent
      }

      // ---- OPPONENT'S HALF (TOP HALF): ACTIVE THEME SUMMONING CIRCLE ----
      Item {
        id: opponentAltar
        visible: arena.activeTheme !== null
        readonly property int oppAltarSize: Math.round(Math.min(tableSurface.width * 0.22, tableSurface.halfH * 0.84, 224))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(tableSurface.arenaTop + tableSurface.halfH * 0.50 - oppAltarSize / 2)
        width: oppAltarSize
        height: oppAltarSize
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: 12

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.96
          height: parent.height * 0.96
          radius: width / 2
          color: Qt.rgba(arena.opponentAccent.r, arena.opponentAccent.g, arena.opponentAccent.b, arena.focusedIsLight ? 0.12 : 0.16)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.84
          height: parent.height * 0.84
          radius: width / 2
          color: "transparent"
          border.width: 2
          border.color: Qt.rgba(arena.opponentAccent.r, arena.opponentAccent.g, arena.opponentAccent.b, arena.focusedIsLight ? 0.46 : 0.44)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.62
          height: parent.height * 0.62
          radius: width / 2
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, 0.18)
        }
      }

      // ---- OUR HALF (BOTTOM HALF): PLAYER SUMMONING ALTAR / CAST LANDING POINT ----
      Item {
        id: altarCenter
        readonly property int altarSize: Math.round(Math.min(tableSurface.width * 0.24, tableSurface.halfH * 0.86, 246))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(tableSurface.arenaMidY + tableSurface.halfH * 0.44 - altarSize / 2)
        width: altarSize
        height: altarSize
        z: 12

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

      // ---- 2A. OPPONENT'S HALF (TOP-CENTER): ACTIVE THEME CARD FLOATING IN REVERSE DIRECTION ----
      Item {
        id: opponentCardHolder
        visible: arena.activeTheme !== null
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(tableSurface.arenaTop + tableSurface.halfH * 0.50 - height / 2 - arena.oppDissolveProgress * 18)
        width: arena.playedCardWidth
        height: arena.playedCardHeight
        scale: Math.min(0.74, (tableSurface.halfH - 22) / Math.max(1, arena.playedCardHeight)) * (1.0 + arena.oppDissolveProgress * 0.06)
        z: 24

        property real oppFloatY: 0
        SequentialAnimation on oppFloatY {
          running: arena.animateCard && arena.visible && arena.activeTheme !== null && !arena.casting && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: 0; to: -4; duration: 2400; easing.type: Easing.InOutSine }
          NumberAnimation { from: -4; to: 0; duration: 2400; easing.type: Easing.InOutSine }
        }

        // Consistent downward-cast blurred shadow (fades out as card dissolves into starlight)
        SoftShadow {
          anchors.fill: parent
          opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.45)
          offset: Qt.vector2d(0, 14 - opponentCardHolder.oppFloatY * 0.5)
          radius: 13
          blur: 28
          spread: 1
          color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.34 : 0.60)
        }

        // Luminous outer starlight aura radiating behind the card (never washes out the card face)
        SoftShadow {
          anchors.fill: parent
          visible: arena.oppDissolveProgress > 0.005
          opacity: Math.sin(Math.min(1.0, arena.oppDissolveProgress * 1.15) * Math.PI) * 0.85
          offset: Qt.vector2d(0, opponentCardHolder.oppFloatY)
          radius: 14
          blur: 38
          spread: 6
          color: Qt.rgba(1.0, 0.94, 0.72, 0.75)
        }

        MtgThemeCard {
          x: 0
          y: opponentCardHolder.oppFloatY
          width: parent.width
          height: parent.height
          rotation: 180
          // Single composited fade layer on GPU avoids muddy inner-rectangle bleed-through
          layer.enabled: arena.oppDissolveProgress > 0.001 && opponentCardHolder.GraphicsInfo.api !== GraphicsInfo.Software
          layer.smooth: true
          opacity: Math.max(0, 1.0 - Math.pow(arena.oppDissolveProgress, 0.85) * 1.32)
          themeData: arena.activeTheme
          deckIndex: 0
          deckCount: Math.max(1, arena.filteredThemes.length + 1)
          isCentered: true
          isActiveTheme: true
          isFavourite: arena.activeThemeIsFavourite
          wallpaperIndex: 0
          animateBob: false
          showShadow: false
        }

        // 48 GPU Starlight Motes drifting upward & sparkling cleanly as the opponent card dissolves
        Item {
          anchors.fill: parent
          visible: arena.oppDissolveProgress > 0.005
          z: 8

          Repeater {
            model: 48
            delegate: Item {
              required property int index
              // Deterministic golden-ratio scatter across the card face
              readonly property real fx: ((index * 0.61803398875) % 1.0)
              readonly property real fy: ((index * 0.38196601125 + 0.11) % 1.0)
              readonly property real delay: (index % 10) * 0.032
              readonly property real localT: Math.max(0, Math.min(1, (arena.oppDissolveProgress - delay) / Math.max(0.15, 0.74 - delay * 0.4)))
              readonly property real sparkleAlpha: localT <= 0 || localT >= 1 ? 0 : Math.sin(localT * Math.PI)
              readonly property real driftX: (fx - 0.5) * 92
              readonly property real driftY: -(40 + (index % 7) * 15)
              readonly property real baseSize: 4 + (index % 4) * 3
              readonly property color moteColor: (index % 3 === 0) ? "#ffffff" : ((index % 3 === 1) ? "#fff0b3" : Qt.lighter(arena.opponentAccent, 1.55))

              x: fx * opponentCardHolder.width + driftX * localT - width / 2
              y: fy * opponentCardHolder.height + driftY * localT - height / 2
              width: baseSize * 2
              height: baseSize * 2
              opacity: sparkleAlpha
              scale: 0.30 + sparkleAlpha * 0.90
              rotation: (index * 23) + localT * 65

              // Soft starlight halo
              Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                radius: width / 2
                color: Qt.rgba(moteColor.r, moteColor.g, moteColor.b, 0.34)
              }
              // Crisp 4-point starlight cross glint
              Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.94
                height: Math.max(1.5, parent.height * 0.15)
                radius: height / 2
                color: moteColor
              }
              Rectangle {
                anchors.centerIn: parent
                width: Math.max(1.5, parent.width * 0.15)
                height: parent.height * 0.94
                radius: width / 2
                color: moteColor
              }
              // Bright star core
              Rectangle {
                anchors.centerIn: parent
                width: Math.max(2, parent.width * 0.24)
                height: width
                radius: width / 2
                color: "#ffffff"
              }
            }
          }
        }
      }

      // ---- 2B. OPPONENT'S HALF (TOP-LEFT): SMALLER MIRRORED BORDERLESS WALLPAPERS GRID ----
      Column {
        id: opponentWallpapersWing
        visible: arena.activeTheme !== null && arena.opponentWallpapers.length > 0
        anchors.left: parent.left
        anchors.leftMargin: 38
        y: tableSurface.arenaTop + 20
        width: Math.min(256, Math.round(tableSurface.width * 0.20))
        spacing: 8
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: 22

        property real floatY: 0
        SequentialAnimation on floatY {
          running: arena.animateCard && arena.visible && arena.activeTheme !== null && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: -3; to: 0; duration: 2500; easing.type: Easing.InOutSine }
          NumberAnimation { from: 0; to: -3; duration: 2500; easing.type: Easing.InOutSine }
        }

        readonly property int wpCount: arena.opponentWallpapers.length
        readonly property int gridCols: wpCount <= 1 ? 1 : (wpCount <= 4 ? 2 : 3)
        readonly property int tileGap: 9
        readonly property int tileWidth: Math.floor((width - (gridCols - 1) * tileGap) / gridCols)
        readonly property int tileHeight: Math.round(tileWidth * 0.62)

        Grid {
          anchors.left: parent.left
          columns: opponentWallpapersWing.gridCols
          columnSpacing: opponentWallpapersWing.tileGap
          rowSpacing: opponentWallpapersWing.tileGap

          Repeater {
            model: arena.opponentWallpapers
            delegate: Item {
              id: oppWpCard
              required property var modelData
              required property int index
              readonly property bool isElevated: index === 0

              width: opponentWallpapersWing.tileWidth
              height: opponentWallpapersWing.tileHeight
              z: isElevated ? 10 : 1

              SoftShadow {
                anchors.centerIn: parent
                width: parent.width * (oppWpCard.isElevated ? 0.96 : 0.90)
                height: parent.height * (oppWpCard.isElevated ? 0.90 : 0.86)
                offset: Qt.vector2d(0, oppWpCard.isElevated ? (8 - opponentWallpapersWing.floatY * 0.4) : 3)
                radius: 3
                blur: oppWpCard.isElevated ? 22 : 10
                spread: -1
                color: Qt.rgba(0, 0, 0, oppWpCard.isElevated
                  ? (arena.focusedIsLight ? 0.28 : 0.64)
                  : (arena.focusedIsLight ? 0.14 : 0.36))
              }

              Item {
                x: 0
                y: oppWpCard.isElevated ? (-7 + opponentWallpapersWing.floatY) : (opponentWallpapersWing.floatY * 0.25)
                width: parent.width
                height: parent.height
                scale: oppWpCard.isElevated ? 1.07 : 0.96

                Image {
                  anchors.fill: parent
                  source: DeckModel.fileUrl(modelData)
                  fillMode: Image.PreserveAspectCrop
                  clip: true
                  asynchronous: true
                  cache: true
                  smooth: true
                  sourceSize.width: 240
                  sourceSize.height: 150
                  opacity: oppWpCard.isElevated ? 1.0 : 0.78
                }
              }
            }
          }
        }
      }

      // ---- 2C. OPPONENT'S HALF (TOP-RIGHT): SMALLER MIRRORED FLOATING MANA ORBS ----
      Item {
        id: opponentOrbsWing
        visible: arena.activeTheme !== null && arena.opponentManaColors.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 44
        y: tableSurface.arenaTop + 16
        width: 138
        height: 138
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: 22

        property real floatY: 0
        SequentialAnimation on floatY {
          running: arena.animateCard && arena.visible && arena.activeTheme !== null && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: -4; to: 0; duration: 2300; easing.type: Easing.InOutSine }
          NumberAnimation { from: 0; to: -4; duration: 2300; easing.type: Easing.InOutSine }
        }

        Item {
          id: oppManaRingDisk
          anchors.horizontalCenter: parent.horizontalCenter
          y: opponentOrbsWing.floatY
          width: 138
          height: 138

          transform: [
            Rotation {
              origin.x: oppManaRingDisk.width / 2
              origin.y: oppManaRingDisk.height / 2
              axis { x: 1; y: 0; z: 0 }
              angle: 30
            },
            Rotation {
              origin.x: oppManaRingDisk.width / 2
              origin.y: oppManaRingDisk.height / 2
              axis { x: 0; y: 1; z: 0 }
              angle: -14
            },
            Rotation {
              origin.x: oppManaRingDisk.width / 2
              origin.y: oppManaRingDisk.height / 2
              axis { x: 0; y: 0; z: 1 }
              angle: 8
            }
          ]

          Repeater {
            model: arena.opponentManaColors
            delegate: Item {
              required property var modelData
              required property int index
              // Mirrored V/H around the circle (+90 deg instead of -90 deg)
              readonly property real angleRad: (index * 60 + 90) * Math.PI / 180
              readonly property real orbitR: 48
              width: 26
              height: 26
              x: Math.round(oppManaRingDisk.width / 2 + Math.cos(angleRad) * orbitR - width / 2)
              y: Math.round(oppManaRingDisk.height / 2 + Math.sin(angleRad) * orbitR - height / 2)

              SoftShadow {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 6 - opponentOrbsWing.floatY * 0.65
                width: 20
                height: 12
                offset: Qt.vector2d(0, 3)
                radius: 6
                blur: 11
                spread: 1
                color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.24 : 0.52)
              }

              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 0)
                radius: 13
                blur: 12
                spread: 1
                color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, arena.focusedIsLight ? 0.30 : 0.44)
              }

              Rectangle {
                anchors.fill: parent
                radius: 13
                color: modelData
                border.width: 2
                border.color: Qt.darker(modelData, 1.45)

                Rectangle {
                  anchors.top: parent.top
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.topMargin: 3
                  width: 12
                  height: 5
                  radius: 2.5
                  color: Qt.rgba(1, 1, 1, 0.44)
                }
              }
            }
          }
        }
      }

      // ---- 3A. BOTTOM-LEFT CORNER: FAT FACE-DOWN LIBRARY DECK STACK (Clickable -> Deck Box Overlay) ----
      Item {
        id: libraryDeckStack
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 36
        anchors.bottomMargin: 32
        width: 124
        height: 174
        z: 28

        // Fat deck thins smoothly as cards deal into hand, never reaching zero (18 -> 10 cards thick)
        readonly property int maxLayers: 18
        readonly property int minLayers: Math.max(8, Math.min(11, Math.max(8, Math.round(arena.filteredThemes.length / 8))))
        readonly property real visibleLayers: maxLayers - (maxLayers - minLayers) * Math.max(0, Math.min(1, arena.dealProgress))
        readonly property real layerStep: 1.6
        readonly property real stackThicknessPx: visibleLayers * layerStep
        property real hoverLift: deckArea.containsMouse ? -6 : 0

        Behavior on hoverLift { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }

        // Deep grounded blurred shadow under the fat deck stack
        SoftShadow {
          anchors.fill: parent
          offset: Qt.vector2d(4, 14)
          radius: 9
          blur: 28
          spread: 2
          color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.36 : 0.68)
        }

        // Physical stacked card-stock slices giving authentic fat deck thickness
        Repeater {
          model: 18
          delegate: Rectangle {
            required property int index
            visible: index < Math.ceil(libraryDeckStack.visibleLayers)
            x: Math.round(-index * 0.25)
            y: Math.round(-index * libraryDeckStack.layerStep + libraryDeckStack.hoverLift * (index / 18.0) * 0.45)
            width: libraryDeckStack.width
            height: libraryDeckStack.height
            radius: 8
            antialiasing: true
            color: (index % 2 === 0) ? "#1b1822" : "#2b2530"
            border.width: 1
            border.color: (index % 3 === 0)
              ? Qt.rgba(0.86, 0.78, 0.62, 0.34)
              : Qt.rgba(0.55, 0.50, 0.44, 0.22)
          }
        }

        // Subtle golden hover aura behind the top card
        SoftShadow {
          visible: deckArea.containsMouse
          x: Math.round(-libraryDeckStack.visibleLayers * 0.25)
          y: Math.round(-libraryDeckStack.stackThicknessPx + libraryDeckStack.hoverLift)
          width: parent.width
          height: parent.height
          offset: Qt.vector2d(0, 2)
          radius: 9
          blur: 22
          spread: 2
          color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, 0.55)
        }

        // Top face-down card with ornate Omarchy Themes card back
        DeckCardBack {
          id: topDeckCard
          x: Math.round(-libraryDeckStack.visibleLayers * 0.25)
          y: Math.round(-libraryDeckStack.stackThicknessPx + libraryDeckStack.hoverLift)
          width: parent.width
          height: parent.height
          accentColor: arena.focusedAccent
          bgColor: arena.focusedBg
          surfaceColor: arena.focusedSurface
        }

        // Compact deck count pill nestled at bottom-right of the deck stack
        Rectangle {
          anchors.right: topDeckCard.right
          anchors.bottom: topDeckCard.bottom
          anchors.margins: 7
          height: 18
          width: Math.round(stackCntTxt.implicitWidth) + 12
          radius: 9
          color: Qt.rgba(0.06, 0.05, 0.09, 0.88)
          border.width: 1
          border.color: deckArea.containsMouse ? arena.focusedAccent : "#caa255"

          PlainText {
            id: stackCntTxt
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 0.5
            text: String(arena.filteredThemes.length)
            color: "#fae4ab"
            font.family: Commons.Style.font.family
            font.pixelSize: 9
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }
        }

        MouseArea {
          id: deckArea
          anchors.fill: parent
          anchors.topMargin: -34
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: arena.deckStackClicked()
        }
      }

      // ---- 3B. BOTTOM-LEFT INBOARD: FREE-FLOATING ANGLED CIRCLE OF MANA ORBS ----
      Item {
        id: leftWing
        visible: arena.selectedTheme !== null
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 196
        anchors.bottomMargin: 34
        width: 184
        height: 184
        z: 25

        // Soft ambient float bob
        property real floatY: 0
        SequentialAnimation on floatY {
          running: arena.animateCard && arena.visible && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: 0; to: -5; duration: 2200; easing.type: Easing.InOutSine }
          NumberAnimation { from: -5; to: 0; duration: 2200; easing.type: Easing.InOutSine }
        }

        // Angled Floating Ring of Orbs (no underlying disk, no letter, just the orbs floating by themselves)
        Item {
          id: manaRingDisk
          anchors.horizontalCenter: parent.horizontalCenter
          y: leftWing.floatY
          width: 184
          height: 184

          transform: [
            Rotation {
              origin.x: manaRingDisk.width / 2
              origin.y: manaRingDisk.height / 2
              axis { x: 1; y: 0; z: 0 }
              angle: 30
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

          // The 6 Theme Mana Orbs floating freely in a circle (60 deg apart)
          Repeater {
            model: arena.manaPoolColors
            delegate: Item {
              required property var modelData
              required property int index
              readonly property real angleRad: (index * 60 - 90) * Math.PI / 180
              readonly property real orbitR: 64
              width: 34
              height: 34
              x: Math.round(manaRingDisk.width / 2 + Math.cos(angleRad) * orbitR - width / 2)
              y: Math.round(manaRingDisk.height / 2 + Math.sin(angleRad) * orbitR - height / 2)

              // Soft blurred cast shadow on the playmat beneath each floating orb
              SoftShadow {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 8 - leftWing.floatY * 0.65
                width: 26
                height: 16
                offset: Qt.vector2d(0, 4)
                radius: 8
                blur: 14
                spread: 1
                color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.28 : 0.56)
              }

              // Soft Gaussian orb aura
              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 0)
                radius: 17
                blur: 16
                spread: 1
                color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, arena.focusedIsLight ? 0.34 : 0.48)
              }

              // Polished spherical mana orb
              Rectangle {
                anchors.fill: parent
                radius: 17
                color: modelData
                border.width: 2
                border.color: Qt.darker(modelData, 1.45)

                // Top glossy specular highlight
                Rectangle {
                  anchors.top: parent.top
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.topMargin: 4
                  width: 16
                  height: 7
                  radius: 3.5
                  color: Qt.rgba(1, 1, 1, 0.44)
                }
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

      // ---- 5. BOTTOM-RIGHT CORNER: BORDERLESS FLOATING LANDSCAPE WALLPAPER CARDS GRID ----
      Column {
        id: rightWing
        visible: arena.selectedTheme !== null && arena.themeWallpapers.length > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 38
        anchors.bottomMargin: 42
        width: Math.min(348, Math.round(tableSurface.width * 0.268))
        spacing: 10
        z: 25

        // Soft ambient float bob matching the levitating orbs on the left
        property real floatY: 0
        SequentialAnimation on floatY {
          running: arena.animateCard && arena.visible && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: 0; to: -4; duration: 2400; easing.type: Easing.InOutSine }
          NumberAnimation { from: -4; to: 0; duration: 2400; easing.type: Easing.InOutSine }
        }

        readonly property int wpCount: arena.themeWallpapers.length
        readonly property int gridCols: wpCount <= 1 ? 1 : (wpCount <= 4 ? 2 : 3)
        readonly property int tileGap: 12
        readonly property int tileWidth: Math.floor((width - (gridCols - 1) * tileGap) / gridCols)
        readonly property int tileHeight: Math.round(tileWidth * 0.62)

        Grid {
          id: wpGrid
          anchors.right: parent.right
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
              z: isSelectedWp ? 12 : (wpArea.containsMouse ? 6 : 1)

              readonly property real targetLift: isSelectedWp ? -10 : (wpArea.containsMouse ? -4 : 0)
              property real liftOffset: targetLift
              Behavior on liftOffset { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }

              readonly property real bobContribution: isSelectedWp
                ? rightWing.floatY
                : (wpArea.containsMouse ? rightWing.floatY * 0.45 : rightWing.floatY * 0.25)

              // Grounded blurred shadow on the playmat (deepens & softens as the selected card elevates)
              SoftShadow {
                anchors.centerIn: parent
                width: parent.width * (wpCard.isSelectedWp ? 0.98 : 0.92)
                height: parent.height * (wpCard.isSelectedWp ? 0.92 : 0.88)
                offset: Qt.vector2d(0, wpCard.isSelectedWp ? (10 - rightWing.floatY * 0.45) : (wpArea.containsMouse ? 6 : 3))
                radius: 4
                blur: wpCard.isSelectedWp ? 30 : (wpArea.containsMouse ? 18 : 12)
                spread: wpCard.isSelectedWp ? -1 : -2
                color: Qt.rgba(0, 0, 0, wpCard.isSelectedWp
                  ? (arena.focusedIsLight ? 0.30 : 0.68)
                  : (wpArea.containsMouse
                      ? (arena.focusedIsLight ? 0.22 : 0.50)
                      : (arena.focusedIsLight ? 0.16 : 0.38)))
                Behavior on blur { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
              }

              // Floating borderless landscape image card (selection shown purely via physical elevation)
              Item {
                id: wpLift
                x: 0
                y: wpCard.liftOffset + wpCard.bobContribution
                width: parent.width
                height: parent.height
                scale: wpCard.isSelectedWp ? 1.08 : (wpArea.containsMouse ? 1.03 : 0.96)

                Behavior on scale { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }

                Image {
                  anchors.fill: parent
                  source: DeckModel.fileUrl(modelData)
                  fillMode: Image.PreserveAspectCrop
                  clip: true
                  asynchronous: true
                  cache: true
                  smooth: true
                  sourceSize.width: 320
                  sourceSize.height: 200
                  opacity: wpCard.isSelectedWp ? 1.0 : (wpArea.containsMouse ? 0.95 : 0.78)
                  Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }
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
