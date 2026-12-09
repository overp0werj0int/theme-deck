import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: arena

  property var strings: null
  property bool active: true
  property var selectedTheme: null
  property var activeTheme: null
  property var filteredThemes: []
  property bool activeThemeIsFavourite: false
  property int wallpaperIndex: 0
  property bool animateCard: true
  property bool loading: false

  property color focusedBg: "#161822"
  property color focusedSurface: "#222638"
  property color focusedFg: "#d4d8ec"
  property color focusedAccent: "#7aa2f7"
  property bool focusedIsLight: false
  property color chromeBg: Qt.rgba(0.08, 0.09, 0.12, 0.90)
  property color chromeOutline: Qt.rgba(0.48, 0.64, 0.97, 0.55)
  property color chromeFg: "#f2f5fc"

  // Cast & deal animation state
  property bool casting: false
  property real dealProgress: 1.0
  property real castWaveScale: 0.45
  property real castWaveOpacity: 0.0
  property real castFlashOpacity: 0.0
  property real castCardLiftY: 0
  property real castCardScale: 1.0
  property real castTiltExtra: 0
  property real oppDissolveProgress: 0.0

  signal wallpaperSelected(int wpIndex)
  signal focusDeckRequested()
  signal castAnimationFinished()
  signal deckStackClicked()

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
  // uses this exact real-world size; tablePlane's single Matrix4x4 applies telephoto perspective
  // (10° X-tilt, camera distance d = 3200px around geometric board center) with minimal foreshortening.
  readonly property real tableTiltDeg: 10
  readonly property real tablePerspectiveD: 3200.0
  readonly property real tableTiltSin: Math.sin(tableTiltDeg * Math.PI / 180)
  readonly property real tableTiltCos: Math.cos(tableTiltDeg * Math.PI / 180)
  readonly property real tableOriginY: height * 0.50
  readonly property real tableCardScale: Math.min(0.74, (tableSurface.halfH - 22) / Math.max(1, arena.playedCardHeight))
  readonly property int tableCardWidth: Math.round(playedCardWidth * tableCardScale)
  readonly property int tableCardHeight: Math.round(playedCardHeight * tableCardScale)

  function projectTableScale(localY) {
    var dy = localY - arena.tableOriginY
    return arena.tablePerspectiveD / Math.max(256.0, arena.tablePerspectiveD - dy * arena.tableTiltSin)
  }
  function projectTableX(localX, localY) {
    var ox = arena.width / 2
    return Math.round(ox + (localX - ox) * projectTableScale(localY))
  }
  function projectTableY(localY) {
    var dy = localY - arena.tableOriginY
    return Math.round(arena.tableOriginY + dy * arena.tableTiltCos * projectTableScale(localY))
  }

  // Screen-space Y of the lowered card slot inside `arena` (exact table perspective projection)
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

  function manaColorsFor(theme) {
    if (!theme || !theme.colors) return []
    var c = theme.colors
    return [c.accent, c.red, c.yellow, c.green, c.cyan, c.magenta]
  }

  readonly property var themeWallpapers: (selectedTheme && selectedTheme.wallpapers && selectedTheme.wallpapers.length > 0)
    ? selectedTheme.wallpapers.slice(0, 9) : []
  readonly property var manaPoolColors: manaColorsFor(selectedTheme)
  readonly property var opponentWallpapers: (activeTheme && activeTheme.wallpapers && activeTheme.wallpapers.length > 0)
    ? activeTheme.wallpapers.slice(0, 9) : []
  readonly property var opponentManaColors: manaColorsFor(activeTheme)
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

  // Smooth MTG Arena card-cast arc: lifts, flies to our half's cast point into table perspective,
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

    transform: Matrix4x4 {
      readonly property real ox: tablePlane.width * 0.50
      readonly property real oy: arena.tableOriginY
      readonly property real s: arena.tableTiltSin
      readonly property real c: arena.tableTiltCos
      readonly property real d: arena.tablePerspectiveD
      readonly property real k: s / d
      // Planar 2D perspective homography matching QQuickRotation's projected X-tilt
      // at camera distance d, keeping z' = z = 0 so QSG never near/far-clips the plane
      // while remaining invertible (det = cos(theta)) for exact pointer hit-testing.
      matrix: Qt.matrix4x4(
        1,  -ox * k,     0,  ox * oy * k,
        0,   c - oy * k, 0,  oy * (1 - c + oy * k),
        0,   0,          1,  0,
        0,  -k,          0,  1 + oy * k
      )
    }

    MouseArea {
      anchors.fill: parent
      onClicked: arena.focusDeckRequested()
    }

    // Soft blurred cast shadow underneath the angled playing table
    SoftShadow {
      anchors.fill: tableSurface
      cached: true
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

      readonly property int frameInset: 18
      readonly property int cornerPadX: 20
      readonly property int cornerPadY: 22
      readonly property int arenaLeft: frameInset
      readonly property int arenaRight: tableSurface.width - frameInset
      readonly property int arenaTop: frameInset
      readonly property int arenaBottom: tableSurface.height - frameInset
      readonly property int arenaW: Math.max(200, arenaRight - arenaLeft)
      readonly property int arenaH: Math.max(200, arenaBottom - arenaTop)
      readonly property int halfH: Math.round(arenaH / 2)
      readonly property int arenaMidY: arenaTop + halfH
      readonly property int altarSize: Math.round(Math.min(arenaW * 0.22, halfH * 0.82, 232))
      readonly property int wingQuarterW: Math.min(arena.tableCardHeight * 2 + 28, Math.round(arenaW * 0.365))
      readonly property int wingQuarterH: Math.max(arena.tableCardWidth, halfH - cornerPadY - 14)

      // Inner engraved playmat frame border (exact symmetric frameInset on all 4 sides)
      Rectangle {
        x: tableSurface.arenaLeft
        y: tableSurface.arenaTop
        width: tableSurface.arenaW
        height: tableSurface.arenaH
        radius: 10
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.34 : 0.30)
      }

      // Subtle darker tint on opponent's top half so the two territories read cleanly
      Rectangle {
        x: tableSurface.arenaLeft + 1
        y: tableSurface.arenaTop + 1
        width: tableSurface.arenaW - 2
        height: tableSurface.halfH - 1
        radius: 9
        color: Qt.rgba(0, 0, 0, arena.focusedIsLight ? 0.04 : 0.14)
      }

      // Battlefield vertical lane lines (exact equal sixths inside the inner playmat frame)
      Repeater {
        model: [1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6]
        delegate: Rectangle {
          required property real modelData
          x: Math.round(tableSurface.arenaLeft + tableSurface.arenaW * modelData)
          y: tableSurface.arenaTop
          width: 1
          height: tableSurface.arenaH
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }
      // Quarter-field horizontal lane lines at exact midpoints of opponent half and player half
      Repeater {
        model: [0.25, 0.75]
        delegate: Rectangle {
          required property real modelData
          x: tableSurface.arenaLeft
          y: Math.round(tableSurface.arenaTop + tableSurface.arenaH * modelData)
          width: tableSurface.arenaW
          height: 1
          color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.09 : 0.08)
        }
      }

      // Centerline Battlefield Divider splitting Opponent's Half (top) and Our Half (bottom)
      Rectangle {
        id: centerDivider
        x: tableSurface.arenaLeft
        y: tableSurface.arenaMidY - 1
        width: tableSurface.arenaW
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
      // Crisp vector diamond emblem at the exact geometric center of the battlefield
      Canvas {
        anchors.horizontalCenter: parent.horizontalCenter
        y: tableSurface.arenaMidY - 7
        width: 14
        height: 14
        z: 11
        antialiasing: true
        renderStrategy: Canvas.Cooperative
        property color fillCol: arena.focusedBg
        property color strokeCol: arena.focusedAccent
        onFillColChanged: requestPaint()
        onStrokeColChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          ctx.clearRect(0, 0, width, height)
          var cx = width * 0.5, cy = height * 0.5, r = 5.2
          ctx.beginPath()
          ctx.moveTo(cx, cy - r)
          ctx.lineTo(cx + r, cy)
          ctx.lineTo(cx, cy + r)
          ctx.lineTo(cx - r, cy)
          ctx.closePath()
          ctx.fillStyle = fillCol
          ctx.fill()
          ctx.lineWidth = 1.8
          ctx.lineJoin = "miter"
          ctx.strokeStyle = strokeCol
          ctx.stroke()
        }
      }

      // ---- OPPONENT'S HALF (TOP HALF): ACTIVE THEME SUMMONING CIRCLE ----
      Item {
        id: opponentAltar
        visible: arena.activeTheme !== null
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(tableSurface.arenaTop + tableSurface.halfH * 0.50 - height / 2)
        width: tableSurface.altarSize
        height: tableSurface.altarSize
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
          width: parent.width * 0.64
          height: parent.height * 0.64
          radius: width / 2
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, 0.18)
        }
      }

      // ---- OUR HALF (BOTTOM HALF): PLAYER SUMMONING ALTAR (EXACT MIRROR OF OPPONENT ALTAR) ----
      Item {
        id: altarCenter
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(tableSurface.arenaMidY + tableSurface.halfH * 0.50 - height / 2)
        width: tableSurface.altarSize
        height: tableSurface.altarSize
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
          width: parent.width * 0.84
          height: parent.height * 0.84
          radius: width / 2
          color: "transparent"
          border.width: 2
          border.color: Qt.rgba(arena.focusedAccent.r, arena.focusedAccent.g, arena.focusedAccent.b, arena.focusedIsLight ? 0.56 : 0.52)
        }

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.64
          height: parent.height * 0.64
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
          running: arena.active && arena.animateCard && arena.visible && arena.activeTheme !== null && !arena.casting && Commons.Style.duration(100) > 0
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

        // 48 GPU Starlight Motes instantiated only during the 440ms cast dissolve
        Item {
          anchors.fill: parent
          visible: arena.oppDissolveProgress > 0.005
          z: 8

          Repeater {
            model: arena.oppDissolveProgress > 0.005 ? 48 : 0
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

      // ---- 2B. OPPONENT'S HALF (TOP-LEFT): EXACT CORNER-MIRRORED LANDSCAPE WALLPAPER CARDS ----
      WallpaperDeckWing {
        id: opponentWallpapersWing
        visible: arena.activeTheme !== null && arena.opponentWallpapers.length > 0
        x: tableSurface.arenaLeft + tableSurface.cornerPadX
        y: tableSurface.arenaTop + tableSurface.cornerPadY
        opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
        z: isUnstackedNow ? 58 : 22

        themeData: arena.activeTheme
        wallpapers: arena.opponentWallpapers
        selectedIndex: 0
        interactive: false
        animateFloat: arena.active && arena.animateCard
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

        quarterWidth: tableSurface.wingQuarterW
        quarterHeight: tableSurface.wingQuarterH
        maxExpandWidth: Math.max(quarterWidth, Math.round(tableSurface.arenaW * 0.5 - arena.playedCardWidth * 0.5 - tableSurface.cornerPadX - 18))
        maxExpandHeight: Math.max(quarterHeight, tableSurface.arenaH - 2 * tableSurface.cornerPadY)
        anchorBottom: false
      }

      // ---- 2C. OPPONENT'S HALF (TOP-RIGHT CORNER): EXACT CORNER-MIRRORED LIBRARY DECK ----
      LibraryDeckStack {
        id: opponentDeckStack
        visible: arena.activeTheme !== null
        x: tableSurface.arenaRight - tableSurface.cornerPadX - width
        y: tableSurface.arenaTop + tableSurface.cornerPadY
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

      // ---- 2D. ETCHED PLAYMAT KEYBOARD LEGEND (Top half, between cast column & opponent deck) ----
      // Lives inside tableSurface so it inherits tablePlane's unified Matrix4x4 perspective cleanly.
      Column {
        id: tabletopKeyHelp
        readonly property real laneLeft: opponentAltar.x + opponentAltar.width + 16
        readonly property real laneRight: opponentDeckStack.x - 16
        readonly property real laneCenterX: (laneLeft + laneRight) * 0.5
        readonly property color keyInk: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.68 : 0.60)
        readonly property color descInk: Qt.rgba(arena.focusedFg.r, arena.focusedFg.g, arena.focusedFg.b, arena.focusedIsLight ? 0.52 : 0.42)
        visible: (laneRight - laneLeft) >= 140
        x: Math.round(laneCenterX - width * 0.5)
        y: tableSurface.arenaTop + tableSurface.cornerPadY
        spacing: Math.max(2, Math.min(4, Math.round((tableSurface.halfH - 220) / 36)))
        z: 14

        Repeater {
          model: [
            { k: "← / →",   v: "Browse" },
            { k: "↑ / ↓",   v: "Jump 5" },
            { k: "Enter",   v: "Cast" },
            { k: "W / [ ]", v: "Wallpaper" },
            { k: "F",       v: "Favourite" },
            { k: "Space",   v: "Peek" },
            { k: "V",       v: "Fit" },
            { k: "Tab",     v: "Decks" },
            { k: "/",       v: "Search" },
            { k: "C",       v: "Color" },
            { k: "S",       v: "Sort" },
            { k: "R",       v: "Random" },
            { k: "Esc",     v: "Close" }
          ]
          delegate: Row {
            required property var modelData
            spacing: 12

            PlainText {
              width: 58
              horizontalAlignment: Text.AlignRight
              text: modelData.k
              color: tabletopKeyHelp.keyInk
              font.family: "Noto Serif"
              font.pixelSize: 12
            }

            PlainText {
              width: 78
              text: modelData.v
              color: tabletopKeyHelp.descInk
              font.family: "Noto Serif"
              font.pixelSize: 12
            }
          }
        }
      }

      // ---- 3A. BOTTOM-LEFT CORNER: FAT FACE-DOWN LIBRARY DECK STACK (EXACT MIRROR OF OPPONENT DECK) ----
      LibraryDeckStack {
        id: libraryDeckStack
        x: tableSurface.arenaLeft + tableSurface.cornerPadX
        y: tableSurface.arenaBottom - tableSurface.cornerPadY - height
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

      // ---- 5. BOTTOM-RIGHT CORNER: EXACT CORNER-MIRRORED LANDSCAPE WALLPAPER CARDS ----
      WallpaperDeckWing {
        id: rightWing
        visible: arena.selectedTheme !== null && arena.themeWallpapers.length > 0
        x: tableSurface.arenaRight - tableSurface.cornerPadX - width
        y: tableSurface.arenaBottom - tableSurface.cornerPadY - height
        z: isUnstackedNow ? 60 : 25

        themeData: arena.selectedTheme
        wallpapers: arena.themeWallpapers
        selectedIndex: arena.wallpaperIndex
        interactive: true
        animateFloat: arena.active && arena.animateCard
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

        quarterWidth: tableSurface.wingQuarterW
        quarterHeight: tableSurface.wingQuarterH
        maxExpandWidth: Math.max(quarterWidth, Math.round(tableSurface.arenaW * 0.5 - arena.playedCardWidth * 0.5 - tableSurface.cornerPadX - 18))
        maxExpandHeight: Math.max(quarterHeight, tableSurface.arenaH - 2 * tableSurface.cornerPadY)
        anchorBottom: true

        onWallpaperSelected: function(idx) { arena.wallpaperSelected(idx) }
      }
    }

    // ---- 6. GENTLY ROTATING MANA ORB RINGS AT MIDLINE × INNER BORDER INTERSECTIONS ----
    // Placed on tablePlane (outside tableSurface's clip) so orbs orbit cleanly without edge clipping.
    // Left inner-border intersection = Player's theme mana pool; Right = Opponent's active theme.
    ManaOrbRing {
      id: leftWing
      visible: arena.selectedTheme !== null && arena.manaPoolColors.length > 0
      x: Math.round(tableSurface.x + tableSurface.arenaLeft - width / 2)
      y: Math.round(tableSurface.y + tableSurface.arenaMidY - height / 2)
      z: 10
      manaColors: arena.manaPoolColors
      animateFloat: arena.active && arena.animateCard
      isLightTheme: arena.focusedIsLight
      mirrored: false
    }

    ManaOrbRing {
      id: opponentOrbsWing
      visible: arena.activeTheme !== null && arena.opponentManaColors.length > 0
      x: Math.round(tableSurface.x + tableSurface.arenaRight - width / 2)
      y: Math.round(tableSurface.y + tableSurface.arenaMidY - height / 2)
      opacity: Math.max(0, 1.0 - arena.oppDissolveProgress * 1.15)
      z: 10
      manaColors: arena.opponentManaColors
      animateFloat: arena.active && arena.animateCard
      isLightTheme: arena.focusedIsLight
      mirrored: true
    }
  }
}
