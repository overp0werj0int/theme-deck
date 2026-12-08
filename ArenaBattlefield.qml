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

  // Bound filter/control state (integrated into Arena back rim)
  property string searchText: ""
  property string colorFilterHex: ""
  property string sourceTab: "all"
  property string modeFilter: "all"
  property string sortMode: "name_asc"
  property string activeModal: "none"

  // Theme-synced animated chrome colors from DeckView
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

  // Expose searchInput focus helpers for `/` shortcut in DeckView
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

  // Perspective geometry parameters (angled PC tabletop looking slightly down across the board)
  readonly property real topInsetFrac: 0.095
  readonly property real topEdgeWidth: Math.round(width * (1.0 - topInsetFrac * 2))
  readonly property int playedCardHeight: Math.round(Math.max(300, Math.min(392, height * 0.69)))
  readonly property int playedCardWidth: Math.round(playedCardHeight / 1.397)

  // Mana wave pulse + subtle card-play landing motion whenever a new theme card is played onto the arena
  property real waveProgress: 1.0
  property real playDropY: 0
  property real playScale: 1.0
  property string _lastPlayedSlug: ""

  onSelectedThemeChanged: {
    var slug = selectedTheme ? selectedTheme.slug : ""
    if (slug && slug !== _lastPlayedSlug) {
      _lastPlayedSlug = slug
      if (Commons.Style.duration(100) > 0) {
        playAnim.restart()
      }
    }
    boardCanvas.requestPaint()
  }

  onFocusedBgChanged: boardCanvas.requestPaint()
  onFocusedSurfaceChanged: boardCanvas.requestPaint()
  onFocusedAccentChanged: boardCanvas.requestPaint()
  onFocusedFgChanged: boardCanvas.requestPaint()
  onWidthChanged: boardCanvas.requestPaint()
  onHeightChanged: boardCanvas.requestPaint()

  ParallelAnimation {
    id: playAnim
    NumberAnimation {
      target: arena
      property: "waveProgress"
      from: 0.0
      to: 1.0
      duration: Commons.Style.duration(280)
      easing.type: Easing.OutCubic
    }
    SequentialAnimation {
      NumberAnimation {
        target: arena
        property: "playDropY"
        from: 24
        to: 0
        duration: Commons.Style.duration(210)
        easing.type: Easing.Bezier
        easing.bezierCurve: Commons.Style.easeOut
      }
    }
    NumberAnimation {
      target: arena
      property: "playScale"
      from: 0.94
      to: 1.0
      duration: Commons.Style.duration(210)
      easing.type: Easing.OutCubic
    }
  }
  onWaveProgressChanged: boardCanvas.requestPaint()

  // Absorb clicks on the tabletop surface so they don't dismiss the overlay
  MouseArea {
    anchors.fill: parent
    onClicked: arena.focusDeckRequested()
  }

  // ---- 1. ANGLED 3D MTG ARENA TABLETOP PLAYMAT (Perspective Canvas) ----
  Canvas {
    id: boardCanvas
    anchors.fill: parent
    antialiasing: true

    function rgbaStr(c, a) {
      return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a.toFixed(3) + ")"
    }

    onPaint: {
      var ctx = getContext("2d")
      var w = width
      var h = height
      ctx.clearRect(0, 0, w, h)
      if (w <= 10 || h <= 10) return

      var bg = arena.focusedBg
      var srf = arena.focusedSurface
      var acc = arena.focusedAccent
      var fg = arena.focusedFg
      var isLight = arena.focusedIsLight

      // Perspective trapezoid vertices: top edge starts right below integrated horizon rail
      var topY = 54
      var botY = h - 18
      var topInset = w * arena.topInsetFrac
      var botInset = w * 0.018
      var tlX = topInset
      var trX = w - topInset
      var blX = botInset
      var brX = w - botInset
      var slabDepth = 12

      // Helper to project normalized tabletop (u in [0,1], v in [0,1]) onto angled trapezoid
      function proj(u, v) {
        var leftX = tlX + (blX - tlX) * v
        var rightX = trX + (brX - trX) * v
        var y = topY + (botY - topY) * v
        return { x: leftX + (rightX - leftX) * u, y: y }
      }

      // Drop shadow under the 3D tabletop slab
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(blX + 8, botY + slabDepth + 2)
      ctx.lineTo(brX - 8, botY + slabDepth + 2)
      ctx.lineTo(brX + 6, botY + slabDepth + 16)
      ctx.lineTo(blX - 6, botY + slabDepth + 16)
      ctx.closePath()
      ctx.fillStyle = "rgba(0,0,0,0.42)"
      ctx.fill()
      ctx.restore()

      // 3D front thickness lip of the tabletop slab
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(blX, botY)
      ctx.lineTo(brX, botY)
      ctx.lineTo(brX - 5, botY + slabDepth)
      ctx.lineTo(blX + 5, botY + slabDepth)
      ctx.closePath()
      var lipGrad = ctx.createLinearGradient(0, botY, 0, botY + slabDepth)
      lipGrad.addColorStop(0, rgbaStr(acc, isLight ? 0.55 : 0.45))
      lipGrad.addColorStop(0.28, rgbaStr(bg, 0.96))
      lipGrad.addColorStop(1, "rgba(0,0,0,0.92)")
      ctx.fillStyle = lipGrad
      ctx.fill()
      ctx.strokeStyle = rgbaStr(acc, 0.50)
      ctx.lineWidth = 1
      ctx.stroke()
      ctx.restore()

      // Main angled battlefield surface path
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(tlX, topY)
      ctx.lineTo(trX, topY)
      ctx.lineTo(brX, botY)
      ctx.lineTo(blX, botY)
      ctx.closePath()

      // Rich radial battlefield gradient lit from the central casting altar
      var cx = w * 0.5
      var cy = topY + (botY - topY) * 0.52
      var matGrad = ctx.createRadialGradient(cx, cy, 24, cx, cy, w * 0.58)
      matGrad.addColorStop(0.00, rgbaStr(acc, isLight ? 0.24 : 0.28))
      matGrad.addColorStop(0.28, rgbaStr(srf, isLight ? 0.90 : 0.88))
      matGrad.addColorStop(0.75, rgbaStr(bg, isLight ? 0.92 : 0.90))
      matGrad.addColorStop(1.00, rgbaStr(bg, 0.95))
      ctx.fillStyle = matGrad
      ctx.fill()
      ctx.clip()

      // Perspective battlefield lanes (converging toward horizon like MTG Arena playmat seams)
      ctx.strokeStyle = rgbaStr(fg, isLight ? 0.11 : 0.09)
      ctx.lineWidth = 1
      var cols = [0.16, 0.32, 0.50, 0.68, 0.84]
      for (var c = 0; c < cols.length; c++) {
        var p0 = proj(cols[c], 0.0)
        var p1 = proj(cols[c], 1.0)
        ctx.beginPath()
        ctx.moveTo(p0.x, p0.y)
        ctx.lineTo(p1.x, p1.y)
        ctx.stroke()
      }
      var rows = [0.22, 0.50, 0.78]
      for (var r = 0; r < rows.length; r++) {
        var q0 = proj(0.0, rows[r])
        var q1 = proj(1.0, rows[r])
        ctx.beginPath()
        ctx.moveTo(q0.x, q0.y)
        ctx.lineTo(q1.x, q1.y)
        ctx.stroke()
      }

      // Inner framed playmat border (inset perspective trapezoid)
      var iTL = proj(0.025, 0.04)
      var iTR = proj(0.975, 0.04)
      var iBR = proj(0.975, 0.95)
      var iBL = proj(0.025, 0.95)
      ctx.beginPath()
      ctx.moveTo(iTL.x, iTL.y)
      ctx.lineTo(iTR.x, iTR.y)
      ctx.lineTo(iBR.x, iBR.y)
      ctx.lineTo(iBL.x, iBL.y)
      ctx.closePath()
      ctx.strokeStyle = rgbaStr(acc, isLight ? 0.36 : 0.32)
      ctx.lineWidth = 1.5
      ctx.stroke()

      // Central battlefield horizontal meridian (dividing upper & lower arena halves)
      var mL = proj(0.025, 0.52)
      var mR = proj(0.975, 0.52)
      ctx.beginPath()
      ctx.moveTo(mL.x, mL.y)
      ctx.lineTo(mR.x, mR.y)
      ctx.strokeStyle = rgbaStr(acc, isLight ? 0.32 : 0.28)
      ctx.lineWidth = 1.5
      ctx.stroke()

      // Glowing Elliptical Summoning Altar (foreshortened circle in tabletop perspective)
      var altarC = proj(0.5, 0.54)
      var altarRx = Math.min(w * 0.24, 300)
      var altarRy = Math.min((botY - topY) * 0.34, 155)

      ctx.save()
      ctx.translate(altarC.x, altarC.y)
      ctx.scale(1.0, altarRy / altarRx)

      // Soft altar radial glow
      var glowGrad = ctx.createRadialGradient(0, 0, altarRx * 0.15, 0, 0, altarRx * 1.15)
      glowGrad.addColorStop(0.0, rgbaStr(acc, isLight ? 0.34 : 0.40))
      glowGrad.addColorStop(0.55, rgbaStr(acc, isLight ? 0.12 : 0.16))
      glowGrad.addColorStop(1.0, rgbaStr(acc, 0.0))
      ctx.beginPath()
      ctx.arc(0, 0, altarRx * 1.15, 0, Math.PI * 2)
      ctx.fillStyle = glowGrad
      ctx.fill()

      // Outer rune ring
      ctx.beginPath()
      ctx.arc(0, 0, altarRx, 0, Math.PI * 2)
      ctx.strokeStyle = rgbaStr(acc, isLight ? 0.62 : 0.58)
      ctx.lineWidth = 2.2
      ctx.stroke()

      // Inner arcane ring
      ctx.beginPath()
      ctx.arc(0, 0, altarRx * 0.78, 0, Math.PI * 2)
      ctx.strokeStyle = rgbaStr(fg, isLight ? 0.28 : 0.24)
      ctx.lineWidth = 1.2
      ctx.stroke()

      // Cardinal diamond ticks around the altar ring
      for (var k = 0; k < 8; k++) {
        var ang = (k * Math.PI) / 4
        var rx0 = Math.cos(ang) * (altarRx * 0.84)
        var ry0 = Math.sin(ang) * (altarRx * 0.84)
        var rx1 = Math.cos(ang) * (altarRx * 0.98)
        var ry1 = Math.sin(ang) * (altarRx * 0.98)
        ctx.beginPath()
        ctx.moveTo(rx0, ry0)
        ctx.lineTo(rx1, ry1)
        ctx.strokeStyle = rgbaStr(acc, 0.65)
        ctx.lineWidth = 2
        ctx.stroke()
      }

      // Expanding Mana Wave Ripple when a new card is played onto the arena
      if (arena.waveProgress < 0.99) {
        var waveR = altarRx * (0.55 + arena.waveProgress * 1.65)
        var waveAlpha = (1.0 - arena.waveProgress) * 0.55
        ctx.beginPath()
        ctx.arc(0, 0, waveR, 0, Math.PI * 2)
        ctx.strokeStyle = rgbaStr(acc, waveAlpha)
        ctx.lineWidth = 4.0 * (1.0 - arena.waveProgress) + 1.0
        ctx.stroke()
      }
      ctx.restore()

      // Left & Right Wing Zone decorative mats (perspective rectangles flanking the altar)
      function drawWingMat(u0, u1) {
        var a = proj(u0, 0.24)
        var b = proj(u1, 0.24)
        var c2 = proj(u1, 0.80)
        var d = proj(u0, 0.80)
        ctx.beginPath()
        ctx.moveTo(a.x, a.y)
        ctx.lineTo(b.x, b.y)
        ctx.lineTo(c2.x, c2.y)
        ctx.lineTo(d.x, d.y)
        ctx.closePath()
        ctx.fillStyle = rgbaStr(bg, isLight ? 0.34 : 0.38)
        ctx.fill()
        ctx.strokeStyle = rgbaStr(acc, isLight ? 0.30 : 0.26)
        ctx.lineWidth = 1
        ctx.stroke()
      }
      drawWingMat(0.055, 0.30)
      drawWingMat(0.70, 0.945)

      ctx.restore()

      // Crisp outer bevel border around the entire angled Arena tabletop
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(tlX, topY)
      ctx.lineTo(trX, topY)
      ctx.lineTo(brX, botY)
      ctx.lineTo(blX, botY)
      ctx.closePath()
      ctx.strokeStyle = rgbaStr(acc, isLight ? 0.72 : 0.66)
      ctx.lineWidth = 2
      ctx.stroke()
      ctx.restore()
    }
  }

  // ---- 2. INTEGRATED ARENA HORIZON COMMAND RAIL + SPECTRUM CONDUIT ----
  Column {
    id: horizonRail
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: arena.topEdgeWidth
    spacing: 4
    z: 40

    Rectangle {
      id: railBar
      width: parent.width
      height: 44
      radius: 10
      color: arena.chromeBg
      border.width: 1
      border.color: arena.chromeOutline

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
          width: Math.min(196, Math.max(128, railBar.width * 0.16))
          height: 28
          radius: 7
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
          height: 28
          width: colorBtnRow.implicitWidth + 14
          radius: 7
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
            height: 28
            width: tabTxt.implicitWidth + 14
            radius: 7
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
          height: 28
          width: modeRow.implicitWidth + 6
          radius: 7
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
                height: 22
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
          height: 28
          width: sortRow.implicitWidth + 12
          radius: 7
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
          width: 28
          height: 28
          radius: 7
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
          height: 28
          width: forgeRow.implicitWidth + 12
          radius: 7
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
          width: 28
          height: 28
          radius: 7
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

    // Inlaid Spectrum Mana Conduit spanning the back rim of the angled battlefield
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

  // ---- 3. LEFT BATTLEFIELD ZONE (Relic Telemetry, Wallpaper & Utility Controls) ----
  Column {
    id: leftWing
    visible: arena.selectedTheme !== null
    anchors.verticalCenter: playedCardSlot.verticalCenter
    anchors.right: playedCardSlot.left
    anchors.rightMargin: Math.max(24, Math.round(arena.width * 0.045))
    width: Math.min(260, Math.max(190, Math.round(arena.width * 0.19)))
    spacing: 12
    z: 25

    transform: Rotation {
      origin.x: leftWing.width / 2
      origin.y: leftWing.height / 2
      axis { x: 1; y: 0; z: 0 }
      angle: -8
    }

    // Theme Mana Crest + Metadata plaque inlaid on the left playmat wing
    Rectangle {
      width: parent.width
      height: wingInfoCol.implicitHeight + 22
      radius: 10
      color: arena.chromeBg
      border.width: 1
      border.color: arena.chromeOutline

      Column {
        id: wingInfoCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 11
        spacing: 6

        Row {
          spacing: 6
          PlainText {
            text: arena.selectedTheme && arena.selectedTheme.mana ? arena.selectedTheme.mana.label : ""
            color: arena.focusedAccent
            font.family: "Noto Serif"
            font.pixelSize: 12
            font.bold: true
          }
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

    // Battlefield Relic Controls (Favourite · Wallpaper Switcher · Peek · Delete)
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 8

      Rectangle {
        height: 34
        width: 38
        radius: 17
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
          font.pixelSize: 15
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: arena.favouriteToggled()
        }
      }

      Rectangle {
        visible: !!(arena.selectedTheme && arena.selectedTheme.wallpapers && arena.selectedTheme.wallpapers.length > 1)
        height: 34
        width: wpRow.implicitWidth + 18
        radius: 17
        color: arena.chromeBg
        border.width: 1
        border.color: arena.chromeOutline

        Row {
          id: wpRow
          anchors.centerIn: parent
          spacing: 8

          PlainText {
            text: "‹"
            color: arena.chromeFg
            font.family: Commons.Style.font.family
            font.pixelSize: 16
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
            font.pixelSize: 16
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
        height: 34
        width: 38
        radius: 17
        color: arena.chromeBg
        border.width: 1
        border.color: arena.chromeOutline

        PlainText {
          anchors.centerIn: parent
          text: "\u{F0208}"
          color: arena.chromeFg
          font.family: Commons.Style.font.family
          font.pixelSize: 14
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: arena.peekRequested()
        }
      }

      Rectangle {
        visible: !!(arena.selectedTheme && arena.selectedTheme.deletable)
        height: 34
        width: 38
        radius: 17
        color: Qt.rgba(arena.focusedRed.r, arena.focusedRed.g, arena.focusedRed.b, 0.22)
        border.width: 1
        border.color: arena.focusedRed

        PlainText {
          anchors.centerIn: parent
          text: "\u{F01B4}"
          color: arena.focusedRed
          font.family: Commons.Style.font.family
          font.pixelSize: 14
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: arena.deleteRequested()
        }
      }
    }
  }

  // ---- 4. CENTRAL PLAYED THEME CARD (Seated on the Angled Summoning Altar) ----
  Item {
    id: playedCardSlot
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round(70 + (arena.height - 88 - height) * 0.48 + arena.playDropY)
    width: arena.playedCardWidth
    height: arena.playedCardHeight
    scale: arena.playScale
    z: 30

    // Empty / Loading State right on the altar
    Rectangle {
      visible: arena.selectedTheme === null
      anchors.centerIn: parent
      width: emptyTxt.implicitWidth + 44
      height: 52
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

    // Elliptical contact shadow cast onto the angled tabletop directly beneath the played card
    Rectangle {
      visible: arena.selectedTheme !== null
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: -14
      width: parent.width * 0.94
      height: 26
      radius: 13
      color: Qt.rgba(0, 0, 0, 0.48)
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
      animateBob: arena.animateCard

      // Subtle backward pitch matching the angled tabletop horizon while keeping card text crisp
      transform: Rotation {
        origin.x: activeCard.width / 2
        origin.y: activeCard.height * 0.55
        axis { x: 1; y: 0; z: 0 }
        angle: -11
      }

      onCardClicked: arena.applyRequested()
      onFavouriteToggled: arena.favouriteToggled()
    }
  }

  // ---- 5. RIGHT BATTLEFIELD ZONE (MTG Arena-Style Cast / Resolve Button + Mana Pool) ----
  Column {
    id: rightWing
    visible: arena.selectedTheme !== null
    anchors.verticalCenter: playedCardSlot.verticalCenter
    anchors.left: playedCardSlot.right
    anchors.leftMargin: Math.max(24, Math.round(arena.width * 0.045))
    width: Math.min(260, Math.max(190, Math.round(arena.width * 0.19)))
    spacing: 14
    z: 25

    transform: Rotation {
      origin.x: rightWing.width / 2
      origin.y: rightWing.height / 2
      axis { x: 1; y: 0; z: 0 }
      angle: -8
    }

    // MTG Arena-style sculpted primary Cast / Active CTA button
    Rectangle {
      id: castButton
      width: parent.width
      height: 52
      radius: 26
      readonly property bool isCurrent: !!(arena.selectedTheme && arena.selectedTheme.slug === arena.currentThemeSlug)
      color: isCurrent
        ? Qt.rgba(arena.focusedGreen.r, arena.focusedGreen.g, arena.focusedGreen.b, 0.28)
        : arena.focusedAccent
      border.width: 2
      border.color: isCurrent ? arena.focusedGreen : Qt.lighter(arena.focusedAccent, 1.28)

      // Top glossy rim bevel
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
          text: castButton.isCurrent
            ? ("✓  " + arena.t("action.applied", "Active"))
            : ("\u{F0068}  " + arena.t("action.apply", "Cast Theme"))
          color: castButton.isCurrent ? arena.chromeFg : arena.chromeAccentInk
          font.family: "Noto Serif"
          font.pixelSize: 15
          font.bold: true
        }

        PlainText {
          anchors.horizontalCenter: parent.horizontalCenter
          text: castButton.isCurrent ? "ENTER TO RE-APPLY" : "PRESS ENTER"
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

    // Live Mana Pool Swatch Orbs (shows the 6 chromatic mana tokens of the played card)
    Rectangle {
      width: parent.width
      height: 56
      radius: 10
      color: arena.chromeBg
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
              width: 20
              height: 20
              radius: 10
              color: modelData
              border.width: 1
              border.color: Qt.darker(modelData, 1.45)

              Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 2
                width: 10
                height: 4
                radius: 2
                color: Qt.rgba(1, 1, 1, 0.35)
              }
            }
          }
        }
      }
    }
  }
}
