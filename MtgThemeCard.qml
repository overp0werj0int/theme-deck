import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: card

  property var themeData: null
  property int deckIndex: 0
  property int deckCount: 1
  property bool isCentered: false
  property bool isActiveTheme: false
  property bool isFavourite: false
  property int wallpaperIndex: 0
  property bool animateBob: true
  property bool showShadow: true
  property bool showBack: false
  property Item backdropSource: null
  property rect backdropRect: Qt.rect(0, 0, 0, 0)

  signal cardClicked()
  signal favouriteToggled()

  readonly property var colors: (themeData && themeData.colors) ? themeData.colors : ({
    background: "#161822",
    surface: "#222638",
    foreground: "#d4d8ec",
    muted: "#5c6482",
    accent: "#7aa2f7",
    red: "#f7768e",
    yellow: "#e0af68",
    green: "#9ece6a",
    cyan: "#449dab",
    blue: "#7aa2f7",
    magenta: "#ad8ee6"
  })
  readonly property var mana: (themeData && themeData.mana) ? themeData.mana : ({
    identity: "U",
    pips: ["U", "R", "G"],
    pipColors: ["#7aa2f7", "#f7768e", "#9ece6a"],
    label: "Island · Arcane",
    flavor: "Deep tides, luminous indigo, and focused thought."
  })
  readonly property var frame: DeckModel.themeCardFrame(colors, themeData ? themeData.mode : "dark")
  readonly property bool isLegendary: isActiveTheme || isFavourite
  readonly property var wallpapers: (themeData && themeData.wallpapers && themeData.wallpapers.length > 0) ? themeData.wallpapers : []
  readonly property int wpCount: wallpapers.length
  readonly property int safeWpIndex: wpCount > 0 ? ((wallpaperIndex % wpCount) + wpCount) % wpCount : 0
  readonly property string artPath: wpCount > 0 ? wallpapers[safeWpIndex] : ((themeData && themeData.preview) ? themeData.preview : "")
  readonly property string artUrl: DeckModel.fileUrl(artPath)
  readonly property int outerPad: 8
  readonly property int sectionPad: 6
  readonly property int contentPad: 6
  readonly property int bottomStripH: 26

  readonly property string serifFont: "Noto Serif"
  readonly property string monoFont: Commons.Style.font.family

  readonly property color rarityFill: isActiveTheme ? "#e36824"
    : (isFavourite ? "#d6af3c"
      : ((themeData && (themeData.source === "user" || themeData.source === "custom")) ? "#aebed1" : "#4b5260"))
  readonly property color rarityRim: isActiveTheme ? "#ffd88a"
    : (isFavourite ? "#fff1b8"
      : ((themeData && (themeData.source === "user" || themeData.source === "custom")) ? "#eef5fc" : "#9ba3b0"))

  function manaGlyph(sym) {
    if (sym === "W") return "✶"
    if (sym === "U") return "◆"
    if (sym === "B") return "☽"
    if (sym === "R") return "▲"
    if (sym === "G") return "♣"
    if (sym === "M") return "★"
    return "◇"
  }

  function padCollector(n) {
    var s = String(Math.max(1, n))
    while (s.length < 3) s = "0" + s
    return s
  }

  function sourceLabel() {
    var src = themeData ? themeData.source : "builtin"
    if (src === "custom") return "Forged"
    if (src === "user") return "User"
    return "Built-In"
  }

  function modeLabel() {
    return (themeData && themeData.mode === "light") ? "Light" : "Dark"
  }

  function pipInkFor(hexColor) {
    var hsl = DeckModel.hexToHsl(hexColor)
    return hsl.l > 0.56 ? "#15161c" : "#f7f8fc"
  }

  // Subtle ambient levitation on the active center card (smoothly eases back to 0 when leaving center)
  property real bobOffset: 0
  SequentialAnimation {
    id: bobLoop
    running: card.isCentered && card.animateBob && card.visible && Commons.Style.duration(100) > 0
    loops: Animation.Infinite
    NumberAnimation { target: card; property: "bobOffset"; to: -5; duration: 2100; easing.type: Easing.InOutSine }
    NumberAnimation { target: card; property: "bobOffset"; to: 0; duration: 2100; easing.type: Easing.InOutSine }
  }
  NumberAnimation {
    id: bobReset
    target: card
    property: "bobOffset"
    to: 0
    duration: Commons.Style.duration(200)
    easing.type: Easing.OutCubic
  }
  onIsCenteredChanged: {
    if (!isCentered) {
      bobLoop.stop()
      bobReset.restart()
    }
  }
  onAnimateBobChanged: {
    if (!animateBob && bobOffset !== 0) {
      bobLoop.stop()
      bobReset.restart()
    }
  }

  // Soft blurred drop shadow
  SoftShadow {
    visible: card.showShadow
    x: 0
    y: card.bobOffset
    width: card.width
    height: card.height
    radius: 13
    offset: Qt.vector2d(card.isCentered ? 0 : 2, card.isCentered ? (14 - card.bobOffset * 0.6) : 8)
    blur: card.isCentered ? 28 : 16
    spread: card.isCentered ? 2 : 0
    color: Qt.rgba(0, 0, 0, card.isCentered ? 0.58 : 0.40)
  }

  // Face-down card back shown during the first half of the deal flip animation
  DeckCardBack {
    visible: card.showBack
    x: 0
    y: card.bobOffset
    width: card.width
    height: card.height
    accentColor: card.colors.accent
    bgColor: card.colors.background
    surfaceColor: card.colors.surface
  }

  // Main MTG card stock (90% opacity border with live GPU backdrop blur)
  Item {
    id: cardBody
    visible: !card.showBack
    x: 0
    y: card.bobOffset
    width: card.width
    height: card.height

    readonly property bool useGpuBackdrop: cardBody.GraphicsInfo.api !== GraphicsInfo.Software
      && card.backdropSource !== null && card.backdropRect.width > 0 && card.backdropRect.height > 0
    readonly property color outerColor: Qt.color(card.frame.outer)

    Rectangle {
      id: outerBlurMask
      anchors.fill: parent
      radius: 13
      antialiasing: true
      color: "#ffffff"
      layer.enabled: cardBody.useGpuBackdrop
      layer.smooth: true
      visible: false
    }

    ShaderEffectSource {
      id: borderBackdropCapture
      anchors.fill: parent
      visible: false
      live: cardBody.useGpuBackdrop
      hideSource: false
      sourceItem: cardBody.useGpuBackdrop ? card.backdropSource : null
      sourceRect: card.backdropRect
    }

    MultiEffect {
      anchors.fill: parent
      visible: cardBody.useGpuBackdrop
      source: borderBackdropCapture
      autoPaddingEnabled: false
      blurEnabled: true
      blur: 0.85
      blurMax: 28
      maskEnabled: true
      maskSource: outerBlurMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    // Smooth 90% opacity card border tinted with theme outer color
    Rectangle {
      anchors.fill: parent
      radius: 13
      antialiasing: true
      color: Qt.rgba(cardBody.outerColor.r, cardBody.outerColor.g, cardBody.outerColor.b, 0.90)
    }

    // Subtle metallic foil sheen across centered card
    Rectangle {
      anchors.fill: parent
      anchors.margins: 1
      radius: 12
      visible: card.isCentered
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.0) }
        GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.03) }
        GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.07) }
        GradientStop { position: 0.65; color: Qt.rgba(1, 1, 1, 0.02) }
        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
      }
    }

    // Inner MTG Mana Frame (clean theme-colored body, uniform 8px outer margin)
    Rectangle {
      id: innerFrame
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.topMargin: card.outerPad
      anchors.leftMargin: card.outerPad
      anchors.rightMargin: card.outerPad
      anchors.bottomMargin: card.bottomStripH
      radius: 9
      antialiasing: true
      gradient: Gradient {
        GradientStop { position: 0.0; color: card.frame.frameTop }
        GradientStop { position: 0.50; color: card.frame.frameMid }
        GradientStop { position: 1.0; color: card.frame.frameBot }
      }

      // ---- 1. TITLE BAR (Clean colored rounded rectangle, uniform 6px grid) ----
      Rectangle {
        id: titleBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: card.sectionPad
        anchors.leftMargin: card.sectionPad
        anchors.rightMargin: card.sectionPad
        height: 26
        radius: 7
        antialiasing: true
        color: card.frame.plateBg

        Row {
          id: manaCostRow
          anchors.right: parent.right
          anchors.rightMargin: card.contentPad
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3

          // Generic mana numeral pip (number of wallpapers)
          Rectangle {
            width: 16
            height: 16
            radius: 8
            antialiasing: true
            color: "#cbc6bc"
            border.width: 1
            border.color: "#4a4640"

            PlainText {
              anchors.centerIn: parent
              anchors.verticalCenterOffset: 1
              text: String(Math.min(9, Math.max(1, card.wpCount)))
              color: "#181614"
              font.family: card.monoFont
              font.pixelSize: 10
              font.bold: true
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
            }
          }

          // Colored mana pips derived from the theme's signature colors
          Repeater {
            model: card.mana.pipColors ? card.mana.pipColors.slice(0, 3) : []
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: 16
              height: 16
              radius: 8
              antialiasing: true
              color: modelData
              border.width: 1
              border.color: Qt.darker(modelData, 1.65)

              // Tiny top specular sheen
              Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 2
                width: 8
                height: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.35)
              }

              ManaGlyph {
                anchors.centerIn: parent
                width: 10
                height: 10
                symbol: card.mana.pips && card.mana.pips[index] ? card.mana.pips[index] : "U"
                color: card.pipInkFor(modelData)
              }
            }
          }
        }

        PlainText {
          anchors.left: parent.left
          anchors.leftMargin: card.contentPad
          anchors.right: manaCostRow.left
          anchors.rightMargin: card.contentPad
          anchors.verticalCenter: parent.verticalCenter
          text: card.themeData ? card.themeData.name : ""
          color: card.frame.titleInk
          font.family: card.serifFont
          font.pixelSize: 12
          font.bold: true
          elide: Text.ElideRight
        }
      }

      // ---- 2. ART WINDOW (Theme Wallpaper, rounded radius 7 matching all card surfaces) ----
      Item {
        id: artFrame
        anchors.top: titleBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: card.sectionPad
        anchors.leftMargin: card.sectionPad
        anchors.rightMargin: card.sectionPad
        height: Math.round(innerFrame.height * 0.425)

        readonly property bool useGpuMask: artFrame.GraphicsInfo.api !== GraphicsInfo.Software

        // Source layer containing wallpaper + recessed top/bottom gradients
        Rectangle {
          id: artContent
          anchors.fill: parent
          radius: 7
          color: card.colors.background
          clip: true
          layer.enabled: artFrame.useGpuMask
          layer.smooth: true
          visible: !artFrame.useGpuMask

          // Fallback gradient swatch art if theme has no wallpaper image
          Rectangle {
            anchors.fill: parent
            radius: 7
            visible: artImg.status !== Image.Ready
            gradient: Gradient {
              GradientStop { position: 0.0; color: card.colors.background }
              GradientStop { position: 0.55; color: card.colors.surface }
              GradientStop { position: 1.0; color: card.colors.accent }
            }
          }

          Image {
            id: artImg
            anchors.fill: parent
            source: card.artUrl
            fillMode: Image.PreserveAspectCrop
            clip: true
            asynchronous: true
            cache: true
            smooth: true
            // Smaller decode target for unselected hand cards speeds up scrubbing & cuts VRAM
            sourceSize.width: card.isCentered ? 480 : 300
            sourceSize.height: card.isCentered ? 320 : 200
          }
        }

        // Anti-aliased rounded mask (radius 7, identical to Title / Type / Oracle sections)
        Rectangle {
          id: artMask
          anchors.fill: parent
          radius: 7
          antialiasing: true
          color: "#ffffff"
          layer.enabled: artFrame.useGpuMask
          layer.smooth: true
          visible: false
        }

        // Hardware-accelerated GPU rounded-corner mask
        MultiEffect {
          anchors.fill: artContent
          visible: artFrame.useGpuMask
          source: artContent
          maskEnabled: true
          maskSource: artMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1.0
        }

        // Software-backend corner-rounding fallback (unused on GPU)
        Canvas {
          id: artSoftCorners
          anchors.fill: parent
          visible: !artFrame.useGpuMask
          antialiasing: true
          renderStrategy: Canvas.Cooperative
          property color topCol: card.frame.frameTop
          property color midCol: card.frame.frameMid
          property color botCol: card.frame.frameBot
          onTopColChanged: requestPaint()
          onMidColChanged: requestPaint()
          onBotColChanged: requestPaint()
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            var r = 7
            var w = width
            var h = height
            var yOff = artFrame.y
            var fullH = Math.max(1, innerFrame.height)
            var grad = ctx.createLinearGradient(0, -yOff, 0, fullH - yOff)
            grad.addColorStop(0.0, topCol)
            grad.addColorStop(0.5, midCol)
            grad.addColorStop(1.0, botCol)
            ctx.fillStyle = grad
            ctx.beginPath()
            // Outer rectangle (clockwise)
            ctx.moveTo(0, 0)
            ctx.lineTo(w, 0)
            ctx.lineTo(w, h)
            ctx.lineTo(0, h)
            ctx.closePath()
            // Inner rounded rectangle (counter-clockwise cutout for nonzero winding)
            ctx.moveTo(0, r)
            ctx.lineTo(0, h - r)
            ctx.arcTo(0, h, r, h, r)
            ctx.lineTo(w - r, h)
            ctx.arcTo(w, h, w, h - r, r)
            ctx.lineTo(w, r)
            ctx.arcTo(w, 0, w - r, 0, r)
            ctx.lineTo(r, 0)
            ctx.arcTo(0, 0, 0, r, r)
            ctx.closePath()
            ctx.fill()
          }
        }

        // Active theme mythic badge (top-right inside art)
        Rectangle {
          visible: card.isActiveTheme
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.margins: 6
          height: 18
          width: Math.round(activeLbl.implicitWidth - 0.6) + 12
          radius: 4
          color: Qt.rgba(0.11, 0.09, 0.05, 0.88)
          border.width: 1
          border.color: "#f2c96b"

          PlainText {
            id: activeLbl
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 0.3
            anchors.verticalCenterOffset: 1
            text: "ACTIVE"
            color: "#ffe394"
            font.family: card.monoFont
            font.pixelSize: 8
            font.bold: true
            font.letterSpacing: 0.6
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }
        }

        // Favourite star emblem (top-left inside art)
        Rectangle {
          visible: card.isFavourite
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.margins: 6
          width: 18
          height: 18
          radius: 9
          antialiasing: true
          color: Qt.rgba(0.10, 0.09, 0.06, 0.84)
          border.width: 1
          border.color: "#f0c954"

          ManaGlyph {
            anchors.centerIn: parent
            width: 12
            height: 12
            symbol: "M"
            color: "#ffd966"
          }
        }

        // Multi-wallpaper index badge (bottom-right inside art)
        Rectangle {
          visible: card.wpCount > 1
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          anchors.margins: 6
          height: 16
          width: Math.round(wpBadgeText.implicitWidth) + 10
          radius: 4
          color: Qt.rgba(0.06, 0.07, 0.09, 0.78)
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.20)

          PlainText {
            id: wpBadgeText
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 1
            text: (card.safeWpIndex + 1) + "/" + card.wpCount
            color: "#eef1f7"
            font.family: card.monoFont
            font.pixelSize: 8
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }
        }
      }

      // ---- 3. TYPE LINE BAR (Clean colored rounded rectangle, uniform 6px grid) ----
      Rectangle {
        id: typeBar
        anchors.top: artFrame.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: card.sectionPad
        anchors.leftMargin: card.sectionPad
        anchors.rightMargin: card.sectionPad
        height: 22
        radius: 7
        antialiasing: true
        color: card.frame.plateBg

        // MTG Rarity Set Symbol (geometric rotated diamond shield)
        Item {
          id: setSymbol
          anchors.right: parent.right
          anchors.rightMargin: card.contentPad
          anchors.verticalCenter: parent.verticalCenter
          width: 14
          height: 14

          Rectangle {
            anchors.centerIn: parent
            width: 10
            height: 10
            rotation: 45
            radius: 1.5
            color: card.rarityFill
            border.width: 1
            border.color: card.rarityRim
          }

          Rectangle {
            anchors.centerIn: parent
            width: 4
            height: 4
            rotation: 45
            color: card.rarityRim
          }
        }

        PlainText {
          anchors.left: parent.left
          anchors.leftMargin: card.contentPad
          anchors.right: setSymbol.left
          anchors.rightMargin: card.contentPad
          anchors.verticalCenter: parent.verticalCenter
          text: (card.isLegendary ? "Legendary Theme — " : "Theme — ") + card.modeLabel() + " · " + card.sourceLabel()
          color: card.frame.titleInk
          font.family: card.serifFont
          font.pixelSize: card.height <= 305 ? 8 : (card.height < 320 ? 9 : 10)
          font.bold: true
          elide: Text.ElideRight
        }
      }

      // ---- 4. ORACLE / PALETTE TEXT BOX (Clean colored rounded rectangle, uniform 6px grid) ----
      Rectangle {
        id: oracleBox
        anchors.top: typeBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: card.sectionPad
        anchors.leftMargin: card.sectionPad
        anchors.rightMargin: card.sectionPad
        anchors.bottomMargin: card.sectionPad
        radius: 7
        antialiasing: true
        color: card.frame.oracleBg
        clip: true

        Column {
          anchors.fill: parent
          anchors.margins: card.contentPad
          spacing: card.height < 320 ? 3 : 5

          // Base UI roles bar (BG / SRF / FG / ACC) — pixel-flush RowLayout
          RowLayout {
            width: parent.width
            spacing: 4

            Repeater {
              model: [
                { lbl: "BG",  hex: card.colors.background },
                { lbl: "SRF", hex: card.colors.surface },
                { lbl: "FG",  hex: card.colors.foreground },
                { lbl: "ACC", hex: card.colors.accent }
              ]
              delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: card.height < 320 ? 16 : (card.height < 360 ? 18 : 20)
                radius: 4
                color: modelData.hex
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.24)

                PlainText {
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: 1
                  text: modelData.lbl
                  color: card.pipInkFor(modelData.hex)
                  font.family: card.monoFont
                  font.pixelSize: 8
                  font.bold: true
                  horizontalAlignment: Text.AlignHCenter
                  verticalAlignment: Text.AlignVCenter
                }
              }
            }
          }

          // Six ANSI chromatic palette gems — pixel-flush RowLayout matching role bar width
          RowLayout {
            width: parent.width
            spacing: 4

            Repeater {
              model: [
                card.colors.red,
                card.colors.yellow,
                card.colors.green,
                card.colors.cyan,
                card.colors.blue,
                card.colors.magenta
              ]
              delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: card.height < 320 ? 10 : 12
                radius: 3
                color: modelData
                border.width: 1
                border.color: Qt.darker(modelData, 1.35)

                Rectangle {
                  anchors.top: parent.top
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.margins: 1
                  height: 2
                  radius: 1
                  color: Qt.rgba(1, 1, 1, 0.25)
                }
              }
            }
          }

          // Classic MTG flavor divider line
          Rectangle {
            width: parent.width
            height: 1
            color: card.frame.plateBorder
            opacity: 0.4
          }

          // Mana identity + accent hex stat line
          Row {
            width: parent.width
            spacing: 4

            PlainText {
              text: card.mana.label || ""
              color: card.frame.bodyInk
              font.family: card.serifFont
              font.pixelSize: 9
              font.bold: true
            }
            PlainText {
              text: "· " + String(card.colors.accent || "").toUpperCase()
              color: card.frame.mutedInk
              font.family: card.monoFont
              font.pixelSize: 9
            }
          }

          // Italic serif flavor text aligned full-width to the card grid
          PlainText {
            visible: card.height >= 285
            width: parent.width
            text: "“" + (card.mana.flavor || "") + "”"
            color: card.frame.mutedInk
            font.family: card.serifFont
            font.pixelSize: card.height < 320 ? 8 : 9
            font.italic: true
            wrapMode: Text.WordWrap
            maximumLineCount: card.height < 320 ? 1 : 2
            elide: Text.ElideRight
          }
        }
      }
    }

    // ---- 5–7. UNIFIED BOTTOM STRIP (Collector · Holofoil · P/T on one centerline) ----
    Item {
      id: bottomStrip
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.leftMargin: card.outerPad + card.sectionPad
      anchors.rightMargin: card.outerPad + card.sectionPad
      height: card.bottomStripH

      // Collector info (left-aligned with card sections)
      PlainText {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 0.5
        text: card.width < 235
          ? (card.padCollector(card.deckIndex + 1) + "/" + card.padCollector(card.deckCount) + " · " + card.mana.identity)
          : (card.padCollector(card.deckIndex + 1) + "/" + card.padCollector(card.deckCount) + " · OMR · " + card.mana.identity)
        color: card.frame.collectorInk
        font.family: card.monoFont
        font.pixelSize: 8
        font.letterSpacing: 0.2
      }

      // Holofoil oval stamp (centered horizontally & vertically in bottom strip)
      Rectangle {
        visible: card.isLegendary
        anchors.centerIn: parent
        width: 20
        height: 9
        radius: 4.5
        border.width: 1
        border.color: card.isActiveTheme ? "#ffe296" : "#d9c27a"
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: "#8c6d2c" }
          GradientStop { position: 0.35; color: "#f7df94" }
          GradientStop { position: 0.65; color: "#c2e6f5" }
          GradientStop { position: 1.0; color: "#8a6b2b" }
        }
      }

      // Power / Toughness pill (right-aligned with card sections)
      Rectangle {
        id: ptBox
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        width: Math.max(42, Math.round(ptText.implicitWidth) + 14)
        radius: 6
        antialiasing: true
        color: card.isActiveTheme ? "#e6be5a" : card.frame.plateBg

        PlainText {
          id: ptText
          anchors.centerIn: parent
          anchors.verticalCenterOffset: 0.5
          text: Math.round((card.themeData && card.themeData.contrast) ? card.themeData.contrast : 7) + "/" + Math.max(1, card.wpCount)
          color: card.isActiveTheme ? "#161410" : card.frame.titleInk
          font.family: card.serifFont
          font.pixelSize: 10
          font.bold: true
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) card.favouriteToggled()
        else card.cardClicked()
      }
    }
  }
}
