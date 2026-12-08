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
  signal dismissRequested()
  signal spectrumJumpRequested(real pos)
  signal favouriteToggled()
  signal applyRequested()
  signal wallpaperSelected(int wpIndex)
  signal peekRequested()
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

  // Standard physical card size on the tilted table plane (anchored to Opponent's card on the table).
  // Every card lying on the table (opponent card, both decks, both landscape wallpaper wings, cast landing)
  // uses this exact real-world size; Qt Quick's 22° X-tilt Rotation provides uniform 3D perspective.
  readonly property real tableTiltDeg: 22
  readonly property real tableTiltSin: 0.3746066
  readonly property real tableTiltCos: 0.9271839
  readonly property real tableOriginY: height * 0.62
  readonly property real tableCardScale: Math.min(0.74, (tableSurface.halfH - 22) / Math.max(1, arena.playedCardHeight))
  readonly property int tableCardWidth: Math.round(playedCardWidth * tableCardScale)
  readonly property int tableCardHeight: Math.round(playedCardHeight * tableCardScale)

  function projectTableScale(localY) {
    var dy = localY - arena.tableOriginY
    return 1024.0 / Math.max(256.0, 1024.0 - dy * arena.tableTiltSin)
  }
  function projectTableX(localX, localY) {
    var ox = arena.width / 2
    return Math.round(ox + (localX - ox) * projectTableScale(localY))
  }
  function projectTableY(localY) {
    var dy = localY - arena.tableOriginY
    return Math.round(arena.tableOriginY + dy * arena.tableTiltCos * projectTableScale(localY))
  }

  // Screen-space Y of the lowered card slot inside `arena` (exact 22° perspective projection)
  readonly property real altarLocalCenterY: playedCardSlot.y + playedCardSlot.height / 2 + 4
  readonly property real altarCenterY: projectTableY(altarLocalCenterY)
  // Exact screen-space cast landing Y & perspective-matched scale inside our half's summoning altar
  readonly property real castPointLocalY: altarCenter.y + altarCenter.height / 2 + 4
  readonly property real castPointScreenY: projectTableY(castPointLocalY)
  readonly property real castLandingScale: tableCardScale * projectTableScale(castPointLocalY)
  readonly property real castTargetLiftY: castPointScreenY - (altarCenterY + 34)

  // Screen-space center & scale of the top card of the bottom-left Library Deck Stack (deal origin!)
  readonly property real deckStackLocalX: libraryDeckStack.x + libraryDeckStack.width / 2 + 4
  readonly property real deckStackLocalY: libraryDeckStack.y + libraryDeckStack.height / 2 + 4 - libraryDeckStack.stackThicknessPx
  readonly property real deckStackScreenX: projectTableX(deckStackLocalX, deckStackLocalY)
  readonly property real deckStackScreenY: projectTableY(deckStackLocalY)
  readonly property real deckStackScreenScale: tableCardScale * projectTableScale(deckStackLocalY)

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
        to: arena.castLandingScale
        duration: Commons.Style.duration(235)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.30, 1.0, 1.0, 1.0]
      }
      NumberAnimation {
        target: arena
        property: "castTiltExtra"
        to: arena.tableTiltDeg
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
        scale: arena.tableCardScale * (1.0 + arena.oppDissolveProgress * 0.06)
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

      // ---- 2B. OPPONENT'S HALF (TOP-LEFT): REAL-SIZE LANDSCAPE WALLPAPER CARDS (STACKS WHEN > QUARTER) ----
      WallpaperDeckWing {
        id: opponentWallpapersWing
        visible: arena.activeTheme !== null && arena.opponentWallpapers.length > 0
        anchors.left: parent.left
        anchors.leftMargin: 34
        y: tableSurface.arenaTop + 20
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: isUnstackedNow ? 58 : 22

        themeData: arena.activeTheme
        wallpapers: arena.opponentWallpapers
        selectedIndex: 0
        interactive: false
        animateFloat: arena.animateCard
        isLightTheme: arena.focusedIsLight

        cardWidth: arena.tableCardHeight
        cardHeight: arena.tableCardWidth
        cardGap: 12
        outerPad: Math.max(4, Math.round(8 * arena.tableCardScale))
        sectionPad: Math.max(4, Math.round(6 * arena.tableCardScale))
        outerRadius: Math.round(13 * arena.tableCardScale)
        innerRadius: Math.round(9 * arena.tableCardScale)
        artRadius: Math.round(7 * arena.tableCardScale)
        decodeWidth: 440
        decodeHeight: 320

        quarterWidth: Math.min(arena.tableCardHeight * 2 + 28, Math.round(tableSurface.width * 0.355))
        quarterHeight: Math.max(arena.tableCardWidth, tableSurface.halfH - 42)
        maxExpandWidth: Math.max(quarterWidth, Math.round(tableSurface.width * 0.5 - arena.playedCardWidth * 0.5 - 48))
        maxExpandHeight: Math.max(quarterHeight, tableSurface.arenaH - 42)
        anchorBottom: false
      }

      // ---- 2C. OPPONENT'S HALF (TOP-RIGHT CORNER): FACE-DOWN OPPONENT LIBRARY DECK (SAME REAL CARD SIZE) ----
      LibraryDeckStack {
        id: opponentDeckStack
        visible: arena.activeTheme !== null
        anchors.right: parent.right
        anchors.rightMargin: 34
        y: Math.round(tableSurface.arenaTop + Math.max(24, (tableSurface.halfH - height) * 0.52))
        width: arena.tableCardWidth
        height: arena.tableCardHeight
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: 26

        cardCount: Math.max(12, arena.filteredThemes.length)
        dealProgress: 1.0
        interactive: false
        upsideDown: true
        xStackSign: 1
        showCountBadge: false
        accentColor: arena.opponentAccent
        bgColor: (arena.activeTheme && arena.activeTheme.colors) ? arena.activeTheme.colors.background : arena.focusedBg
        surfaceColor: (arena.activeTheme && arena.activeTheme.colors) ? arena.activeTheme.colors.surface : arena.focusedSurface
        isLightTheme: arena.focusedIsLight
      }

      // ---- 2D. OPPONENT'S HALF (TOP-RIGHT INBOARD): COMPACT FLOATING MANA ORBS ----
      Item {
        id: opponentOrbsWing
        visible: arena.activeTheme !== null && arena.opponentManaColors.length > 0
        anchors.right: opponentDeckStack.left
        anchors.rightMargin: 24
        y: Math.round(opponentDeckStack.y + (opponentDeckStack.height - height) * 0.5)
        width: 112
        height: 112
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
          width: parent.width
          height: parent.height

          transform: [
            Rotation {
              origin.x: oppManaRingDisk.width / 2
              origin.y: oppManaRingDisk.height / 2
              axis { x: 1; y: 0; z: 0 }
              angle: 28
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
              readonly property real orbitR: 38
              width: 22
              height: 22
              x: Math.round(oppManaRingDisk.width / 2 + Math.cos(angleRad) * orbitR - width / 2)
              y: Math.round(oppManaRingDisk.height / 2 + Math.sin(angleRad) * orbitR - height / 2)

              SoftShadow {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 5 - opponentOrbsWing.floatY * 0.65
                width: 18
                height: 10
                offset: Qt.vector2d(0, 3)
                radius: 5
                blur: 10
                spread: 1
                color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.24 : 0.52)
              }

              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 0)
                radius: 11
                blur: 11
                spread: 1
                color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, arena.focusedIsLight ? 0.30 : 0.44)
              }

              Rectangle {
                anchors.fill: parent
                radius: 11
                color: modelData
                border.width: 1.5
                border.color: Qt.darker(modelData, 1.45)

                Rectangle {
                  anchors.top: parent.top
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.topMargin: 2.5
                  width: 10
                  height: 4
                  radius: 2
                  color: Qt.rgba(1, 1, 1, 0.44)
                }
              }
            }
          }
        }
      }

      // ---- 3A. BOTTOM-LEFT CORNER: FAT FACE-DOWN LIBRARY DECK STACK (SAME REAL CARD SIZE, CLICKABLE) ----
      LibraryDeckStack {
        id: libraryDeckStack
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 34
        anchors.bottomMargin: 28
        width: arena.tableCardWidth
        height: arena.tableCardHeight
        z: 28

        cardCount: arena.filteredThemes.length
        dealProgress: arena.dealProgress
        interactive: true
        upsideDown: false
        xStackSign: -1
        showCountBadge: true
        accentColor: arena.focusedAccent
        bgColor: arena.focusedBg
        surfaceColor: arena.focusedSurface
        isLightTheme: arena.focusedIsLight

        onClicked: arena.deckStackClicked()
      }

      // ---- 3B. BOTTOM-LEFT INBOARD: COMPACT FREE-FLOATING CIRCLE OF MANA ORBS ----
      Item {
        id: leftWing
        visible: arena.selectedTheme !== null
        anchors.left: libraryDeckStack.right
        anchors.leftMargin: 24
        y: Math.round(libraryDeckStack.y + (libraryDeckStack.height - height) * 0.5)
        width: 112
        height: 112
        z: 25

        // Soft ambient float bob
        property real floatY: 0
        SequentialAnimation on floatY {
          running: arena.animateCard && arena.visible && Commons.Style.duration(100) > 0
          loops: Animation.Infinite
          NumberAnimation { from: 0; to: -4; duration: 2200; easing.type: Easing.InOutSine }
          NumberAnimation { from: -4; to: 0; duration: 2200; easing.type: Easing.InOutSine }
        }

        // Angled Floating Ring of Orbs (same local size as opponent orbs; 22° table tilt handles perspective)
        Item {
          id: manaRingDisk
          anchors.horizontalCenter: parent.horizontalCenter
          y: leftWing.floatY
          width: parent.width
          height: parent.height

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

          // The 6 Theme Mana Orbs floating freely in a circle (60 deg apart)
          Repeater {
            model: arena.manaPoolColors
            delegate: Item {
              required property var modelData
              required property int index
              readonly property real angleRad: (index * 60 - 90) * Math.PI / 180
              readonly property real orbitR: 38
              width: 22
              height: 22
              x: Math.round(manaRingDisk.width / 2 + Math.cos(angleRad) * orbitR - width / 2)
              y: Math.round(manaRingDisk.height / 2 + Math.sin(angleRad) * orbitR - height / 2)

              // Soft blurred cast shadow on the playmat beneath each floating orb
              SoftShadow {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 5 - leftWing.floatY * 0.65
                width: 18
                height: 10
                offset: Qt.vector2d(0, 3)
                radius: 5
                blur: 10
                spread: 1
                color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.28 : 0.56)
              }

              // Soft Gaussian orb aura
              SoftShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 0)
                radius: 11
                blur: 11
                spread: 1
                color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, arena.focusedIsLight ? 0.34 : 0.48)
              }

              // Polished spherical mana orb
              Rectangle {
                anchors.fill: parent
                radius: 11
                color: modelData
                border.width: 1.5
                border.color: Qt.darker(modelData, 1.45)

                // Top glossy specular highlight
                Rectangle {
                  anchors.top: parent.top
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.topMargin: 2.5
                  width: 10
                  height: 4
                  radius: 2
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

      // ---- 5. BOTTOM-RIGHT CORNER: REAL-SIZE LANDSCAPE WALLPAPER CARDS (STACKS WHEN > QUARTER, UNSTACKS ON HOVER) ----
      WallpaperDeckWing {
        id: rightWing
        visible: arena.selectedTheme !== null && arena.themeWallpapers.length > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 34
        anchors.bottomMargin: 28
        z: isUnstackedNow ? 60 : 25

        themeData: arena.selectedTheme
        wallpapers: arena.themeWallpapers
        selectedIndex: arena.wallpaperIndex
        interactive: true
        animateFloat: arena.animateCard
        isLightTheme: arena.focusedIsLight

        cardWidth: arena.tableCardHeight
        cardHeight: arena.tableCardWidth
        cardGap: 12
        outerPad: Math.max(4, Math.round(8 * arena.tableCardScale))
        sectionPad: Math.max(4, Math.round(6 * arena.tableCardScale))
        outerRadius: Math.round(13 * arena.tableCardScale)
        innerRadius: Math.round(9 * arena.tableCardScale)
        artRadius: Math.round(7 * arena.tableCardScale)
        decodeWidth: 440
        decodeHeight: 320

        quarterWidth: Math.min(arena.tableCardHeight * 2 + 28, Math.round(tableSurface.width * 0.355))
        quarterHeight: Math.max(arena.tableCardWidth, tableSurface.halfH - 42)
        maxExpandWidth: Math.max(quarterWidth, Math.round(tableSurface.width * 0.5 - arena.playedCardWidth * 0.5 - 48))
        maxExpandHeight: Math.max(quarterHeight, tableSurface.arenaH - 42)
        anchorBottom: true

        onWallpaperSelected: function(idx) { arena.wallpaperSelected(idx) }
      }
    }
  }
}
