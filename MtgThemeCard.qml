import QtQuick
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
  readonly property var wallpapers: (themeData && Array.isArray(themeData.wallpapers)) ? themeData.wallpapers : []
  readonly property int wpCount: wallpapers.length
  readonly property int safeWpIndex: wpCount > 0 ? ((wallpaperIndex % wpCount) + wpCount) % wpCount : 0
  readonly property string artPath: wpCount > 0 ? wallpapers[safeWpIndex] : ((themeData && themeData.preview) ? themeData.preview : "")
  readonly property string artUrl: DeckModel.fileUrl(artPath)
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

  // Subtle ambient levitation on the active center card
  property real bobOffset: 0
  SequentialAnimation on bobOffset {
    running: card.isCentered && card.animateBob && card.visible && Commons.Style.duration(100) > 0
    loops: Animation.Infinite
    NumberAnimation { from: 0; to: -6; duration: 1900; easing.type: Easing.InOutSine }
    NumberAnimation { from: -6; to: 0; duration: 1900; easing.type: Easing.InOutSine }
  }
  onIsCenteredChanged: if (!isCentered) bobOffset = 0

  // Soft outer aura glow behind centered or active theme card
  Rectangle {
    anchors.fill: cardBody
    anchors.margins: card.isCentered ? -5 : -2
    radius: 17
    color: "transparent"
    border.width: card.isCentered ? 2 : (card.isActiveTheme ? 1 : 0)
    border.color: card.isActiveTheme
      ? Qt.rgba(0.95, 0.76, 0.30, card.isCentered ? 0.92 : 0.55)
      : Qt.rgba(Qt.color(card.colors.accent).r, Qt.color(card.colors.accent).g, Qt.color(card.colors.accent).b, card.isCentered ? 0.80 : 0.0)
    opacity: card.isCentered || card.isActiveTheme ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
  }

  // Soft drop shadow
  Rectangle {
    x: 4
    y: 10 + card.bobOffset
    width: card.width
    height: card.height
    radius: 14
    color: Qt.rgba(0, 0, 0, card.isCentered ? 0.52 : 0.34)
  }

  // Main black MTG card stock
  Rectangle {
    id: cardBody
    x: 0
    y: card.bobOffset
    width: card.width
    height: card.height
    radius: 13
    color: card.frame.outer
    border.width: 2
    border.color: card.isCentered
      ? Qt.lighter(card.frame.plateBorder, 1.25)
      : Qt.rgba(1, 1, 1, 0.14)

    // Subtle metallic foil sheen across centered card
    Rectangle {
      anchors.fill: parent
      anchors.margins: 1
      radius: 12
      visible: card.isCentered
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.0) }
        GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.04) }
        GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.09) }
        GradientStop { position: 0.65; color: Qt.rgba(1, 1, 1, 0.03) }
        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
      }
    }

    // Inner MTG Mana Frame (textured 3-stop gradient inset inside the black border)
    Rectangle {
      id: innerFrame
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.topMargin: 8
      anchors.leftMargin: 8
      anchors.rightMargin: 8
      anchors.bottomMargin: 24
      radius: 7
      gradient: Gradient {
        GradientStop { position: 0.0; color: card.frame.frameTop }
        GradientStop { position: 0.48; color: card.frame.frameMid }
        GradientStop { position: 1.0; color: card.frame.frameBot }
      }
      border.width: 1
      border.color: Qt.rgba(1, 1, 1, 0.16)

      // Accent pinline framing the card interior (classic M15 pinline)
      Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: 5
        color: "transparent"
        border.width: 2
        border.color: card.isActiveTheme ? "#e6be5a" : card.colors.accent
        opacity: 0.88
      }

      // ---- 1. TITLE BAR (Name + Mana Cost Pips) ----
      Rectangle {
        id: titleBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 6
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        height: 26
        radius: 6
        color: card.frame.plateBg
        border.width: 1
        border.color: card.frame.plateBorder

        // Inner top highlight bevel
        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.margins: 1
          height: 1
          color: Qt.rgba(1, 1, 1, 0.25)
        }

        Row {
          id: manaCostRow
          anchors.right: parent.right
          anchors.rightMargin: 5
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2.5

          // Generic mana numeral pip (number of wallpapers)
          Rectangle {
            width: 15
            height: 15
            radius: 7.5
            color: "#cbc6bc"
            border.width: 1
            border.color: "#4a4640"

            PlainText {
              anchors.centerIn: parent
              text: String(Math.min(9, Math.max(1, card.wpCount)))
              color: "#181614"
              font.family: card.serifFont
              font.pixelSize: 10
              font.bold: true
            }
          }

          // Colored mana pips derived from the theme's signature colors
          Repeater {
            model: card.mana.pipColors ? card.mana.pipColors.slice(0, 3) : []
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: 15
              height: 15
              radius: 7.5
              color: modelData
              border.width: 1
              border.color: Qt.darker(modelData, 1.65)

              // Tiny top specular sheen
              Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 1.5
                width: 8
                height: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.35)
              }

              PlainText {
                anchors.centerIn: parent
                text: card.manaGlyph(card.mana.pips && card.mana.pips[index] ? card.mana.pips[index] : "U")
                color: card.pipInkFor(modelData)
                font.family: card.serifFont
                font.pixelSize: 8
                font.bold: true
              }
            }
          }
        }

        PlainText {
          anchors.left: parent.left
          anchors.leftMargin: 7
          anchors.right: manaCostRow.left
          anchors.rightMargin: 5
          anchors.verticalCenter: parent.verticalCenter
          text: card.themeData ? card.themeData.name : ""
          color: card.frame.titleInk
          font.family: card.serifFont
          font.pixelSize: 12
          font.bold: true
          elide: Text.ElideRight
        }
      }

      // ---- 2. ART WINDOW (Theme Wallpaper) ----
      Rectangle {
        id: artFrame
        anchors.top: titleBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 4
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        height: Math.round(innerFrame.height * 0.455)
        color: card.colors.background
        border.width: 2
        border.color: Qt.darker(card.frame.plateBorder, 1.25)
        clip: true

        // Fallback gradient swatch art if theme has no wallpaper image
        Rectangle {
          anchors.fill: parent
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
          anchors.margins: 1
          source: card.artUrl
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          cache: true
          smooth: true
          // Smaller decode target for unselected hand cards speeds up scrubbing & cuts VRAM
          sourceSize.width: card.isCentered ? 480 : 300
          sourceSize.height: card.isCentered ? 320 : 200
        }

        // Subtle recessed inner shadow at top & bottom of art window
        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: 14
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.36) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.0) }
          }
        }
        Rectangle {
          anchors.bottom: parent.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          height: 18
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.42) }
          }
        }

        // Active theme mythic badge (top-right inside art)
        Rectangle {
          visible: card.isActiveTheme
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.margins: 5
          height: 16
          width: activeLbl.implicitWidth + 10
          radius: 3
          color: Qt.rgba(0.11, 0.09, 0.05, 0.88)
          border.width: 1
          border.color: "#f2c96b"

          PlainText {
            id: activeLbl
            anchors.centerIn: parent
            text: "ACTIVE"
            color: "#ffe394"
            font.family: card.monoFont
            font.pixelSize: 8
            font.bold: true
            font.letterSpacing: 0.8
          }
        }

        // Favourite star emblem (top-left inside art)
        Rectangle {
          visible: card.isFavourite
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.margins: 5
          width: 18
          height: 18
          radius: 9
          color: Qt.rgba(0.10, 0.09, 0.06, 0.84)
          border.width: 1
          border.color: "#f0c954"

          PlainText {
            anchors.centerIn: parent
            text: "★"
            color: "#ffd966"
            font.family: card.serifFont
            font.pixelSize: 10
          }
        }

        // Multi-wallpaper index badge (bottom-right inside art)
        Rectangle {
          visible: card.wpCount > 1
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          anchors.margins: 5
          height: 15
          width: wpBadgeText.implicitWidth + 8
          radius: 3
          color: Qt.rgba(0.06, 0.07, 0.09, 0.78)
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.20)

          PlainText {
            id: wpBadgeText
            anchors.centerIn: parent
            text: (card.safeWpIndex + 1) + "/" + card.wpCount
            color: "#eef1f7"
            font.family: card.monoFont
            font.pixelSize: 8
          }
        }
      }

      // ---- 3. TYPE LINE BAR (Card Type + Set Rarity Emblem) ----
      Rectangle {
        id: typeBar
        anchors.top: artFrame.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 4
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        height: 22
        radius: 5
        color: card.frame.plateBg
        border.width: 1
        border.color: card.frame.plateBorder

        // MTG Rarity Set Symbol (geometric rotated diamond shield)
        Item {
          id: setSymbol
          anchors.right: parent.right
          anchors.rightMargin: 6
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
          anchors.leftMargin: 7
          anchors.right: setSymbol.left
          anchors.rightMargin: 5
          anchors.verticalCenter: parent.verticalCenter
          text: (card.isLegendary ? "Legendary Theme — " : "Theme — ") + card.modeLabel() + " · " + card.sourceLabel()
          color: card.frame.titleInk
          font.family: card.serifFont
          font.pixelSize: card.height < 320 ? 9 : 10
          font.bold: true
          elide: Text.ElideRight
        }
      }

      // ---- 4. ORACLE / PALETTE TEXT BOX ----
      Rectangle {
        id: oracleBox
        anchors.top: typeBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 4
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.bottomMargin: 7
        radius: 3
        color: card.frame.oracleBg
        border.width: 1
        border.color: card.frame.plateBorder
        clip: true

        Column {
          anchors.fill: parent
          anchors.margins: card.height < 320 ? 4 : (card.height < 360 ? 5 : 7)
          spacing: card.height < 320 ? 3 : (card.height < 360 ? 4 : 5)

          // Base UI roles bar (BG / SRF / FG / ACC)
          Row {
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
                width: (parent.width - 12) / 4
                height: card.height < 320 ? 15 : (card.height < 360 ? 17 : 20)
                radius: 3
                color: modelData.hex
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.24)

                PlainText {
                  anchors.centerIn: parent
                  text: modelData.lbl
                  color: card.pipInkFor(modelData.hex)
                  font.family: card.monoFont
                  font.pixelSize: 8
                  font.bold: true
                }
              }
            }
          }

          // Six ANSI chromatic palette gems
          Row {
            width: parent.width
            spacing: 3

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
                width: (parent.width - 15) / 6
                height: 11
                radius: 2.5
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

          // Italic serif flavor text
          PlainText {
            visible: card.height >= 285
            width: parent.width - 42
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

    // ---- 5. HOLOFOIL OVAL STAMP (Legendary / Active / Favourite cards) ----
    Rectangle {
      visible: card.isLegendary
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 17
      width: 24
      height: 11
      radius: 5.5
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

    // ---- 6. BOTTOM COLLECTOR STRIP (in black border) ----
    PlainText {
      anchors.left: parent.left
      anchors.leftMargin: 12
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 6
      text: card.padCollector(card.deckIndex + 1) + "/" + card.padCollector(card.deckCount) + " · OMR · " + card.mana.identity
      color: card.frame.collectorInk
      font.family: card.monoFont
      font.pixelSize: 8
      font.letterSpacing: 0.4
    }

    // ---- 7. BEVELED POWER / TOUGHNESS BOX (Contrast / Wallpapers) ----
    Rectangle {
      id: ptBox
      anchors.right: parent.right
      anchors.rightMargin: 11
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 12
      height: 21
      width: Math.max(46, ptText.implicitWidth + 14)
      radius: 5
      color: card.frame.plateBg
      border.width: 1
      border.color: card.isActiveTheme ? "#f2c96b" : card.frame.plateBorder

      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 1
        color: Qt.rgba(1, 1, 1, 0.28)
      }

      PlainText {
        id: ptText
        anchors.centerIn: parent
        text: Math.round((card.themeData && card.themeData.contrast) ? card.themeData.contrast : 7) + "/" + Math.max(1, card.wpCount)
        color: card.frame.titleInk
        font.family: card.serifFont
        font.pixelSize: 11
        font.bold: true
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
