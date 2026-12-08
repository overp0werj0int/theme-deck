import QtQuick

Item {
  id: back

  property color accentColor: "#d9b468"
  property color bgColor: "#141219"
  property color surfaceColor: "#241d26"
  property var orbColors: ["#efe7d4", "#5aa8f0", "#7c679c", "#e46350", "#5bbf7c"]

  // Outer matte obsidian card stock
  Rectangle {
    anchors.fill: parent
    radius: Math.max(8, Math.round(width * 0.062))
    antialiasing: true
    color: "#0e0c12"
    border.width: 1
    border.color: Qt.rgba(0.95, 0.84, 0.56, 0.28)

    // Aged ornate inner frame
    Rectangle {
      id: innerMat
      anchors.fill: parent
      anchors.margins: Math.max(5, Math.round(width * 0.048))
      radius: Math.max(5, Math.round(width * 0.042))
      antialiasing: true
      gradient: Gradient {
        GradientStop { position: 0.00; color: "#2d211b" }
        GradientStop { position: 0.35; color: "#1d1822" }
        GradientStop { position: 0.70; color: "#17141f" }
        GradientStop { position: 1.00; color: "#2a1e18" }
      }
      border.width: 1
      border.color: "#c89f52"

      // Filigree inner gold trim border
      Rectangle {
        anchors.fill: parent
        anchors.margins: Math.max(3, Math.round(parent.width * 0.032))
        radius: Math.max(4, Math.round(parent.width * 0.03))
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0.88, 0.72, 0.38, 0.42)
      }

      // Corner arcane ornaments
      Repeater {
        model: [
          { rx: 0.09, ry: 0.065 },
          { rx: 0.91, ry: 0.065 },
          { rx: 0.09, ry: 0.935 },
          { rx: 0.91, ry: 0.935 }
        ]
        delegate: Rectangle {
          required property var modelData
          width: Math.max(4, Math.round(innerMat.width * 0.045))
          height: width
          rotation: 45
          x: Math.round(innerMat.width * modelData.rx - width / 2)
          y: Math.round(innerMat.height * modelData.ry - height / 2)
          color: "#d9b468"
          opacity: 0.72
        }
      }

      // Central classic MTG oval medallion
      Rectangle {
        id: medallion
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.80)
        height: Math.round(parent.height * 0.76)
        radius: Math.round(width / 2)
        antialiasing: true
        gradient: Gradient {
          GradientStop { position: 0.00; color: "#2e2438" }
          GradientStop { position: 0.48; color: "#1a1726" }
          GradientStop { position: 1.00; color: "#2a1f28" }
        }
        border.width: 2
        border.color: "#caa255"

        // Subtle inner oval hairline
        Rectangle {
          anchors.fill: parent
          anchors.margins: Math.max(3, Math.round(parent.width * 0.04))
          radius: Math.round(width / 2)
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(0.95, 0.82, 0.50, 0.32)
        }

        // Fancy gilded top banner: OMARCHY
        PlainText {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Math.round(parent.height * 0.10)
          text: "OMARCHY"
          color: "#f3d893"
          font.family: "Noto Serif"
          font.pixelSize: Math.max(8, Math.round(back.width * 0.088))
          font.bold: true
          font.letterSpacing: Math.max(1.0, back.width * 0.014)
        }

        // Crisp vector Omarchy labyrinth mark in burnished gold
        Canvas {
          id: omarchyLogo
          anchors.centerIn: parent
          anchors.verticalCenterOffset: -Math.round(parent.height * 0.06)
          width: Math.max(24, Math.round(back.width * 0.28))
          height: width
          antialiasing: true
          renderStrategy: Canvas.Cooperative
          onWidthChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            var u = width / 15.0
            var grad = ctx.createLinearGradient(0, 0, width, height)
            grad.addColorStop(0.0, "#fff0bd")
            grad.addColorStop(0.5, "#dfb55b")
            grad.addColorStop(1.0, "#a87e30")
            ctx.fillStyle = grad

            // Authentic Omarchy labyrinth icon geometry (15x15 grid)
            // Outer top bar (split at x=7)
            ctx.fillRect(0, 0, 15 * u, u)
            // Outer left bar (gap at y=7)
            ctx.fillRect(0, 0, u, 15 * u)
            // Outer right bar
            ctx.fillRect(14 * u, 0, u, 15 * u)
            // Outer bottom bar (gap at x=8)
            ctx.fillRect(0, 14 * u, 8 * u, u)
            ctx.fillRect(9 * u, 14 * u, 6 * u, u)

            // Inner frame ring
            ctx.fillRect(2 * u, 2 * u, 6 * u, u)
            ctx.fillRect(11 * u, 2 * u, 2 * u, u)
            ctx.fillRect(2 * u, 2 * u, u, 11 * u)
            ctx.fillRect(12 * u, 2 * u, u, 11 * u)
            ctx.fillRect(2 * u, 12 * u, 11 * u, u)

            // Bridges matching /usr/share/omarchy/icon.png
            ctx.fillRect(7 * u, u, u, 2 * u)
            ctx.fillRect(u, 7 * u, u, u)
            ctx.fillRect(7 * u, 13 * u, u, u)
          }
        }

        // Fancy gilded script/serif label: THEMES
        PlainText {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Math.round(parent.height * 0.56)
          text: "Themes"
          color: "#fae4ab"
          font.family: "Noto Serif"
          font.pixelSize: Math.max(10, Math.round(back.width * 0.13))
          font.bold: true
          font.italic: true
          font.letterSpacing: 0.6
        }

        // Classic MTG 5-orb pentagon ring at the bottom of the medallion
        Item {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Math.round(parent.height * 0.72)
          width: Math.round(parent.width * 0.74)
          height: Math.round(parent.height * 0.22)

          Repeater {
            model: back.orbColors
            delegate: Rectangle {
              required property var modelData
              required property int index
              readonly property int count: back.orbColors.length
              readonly property real t: count > 1 ? index / (count - 1) : 0.5
              readonly property real arcY: Math.sin(t * Math.PI) * (parent.height * 0.34)
              readonly property int orbD: Math.max(7, Math.round(back.width * 0.088))
              width: orbD
              height: orbD
              radius: orbD / 2
              antialiasing: true
              x: Math.round(t * (parent.width - orbD))
              y: Math.round(arcY)
              color: modelData
              border.width: 1
              border.color: Qt.darker(modelData, 1.55)

              // Tiny specular dot
              Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: Math.max(1, Math.round(parent.height * 0.15))
                width: Math.max(3, Math.round(parent.width * 0.44))
                height: Math.max(2, Math.round(parent.height * 0.24))
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.52)
              }
            }
          }
        }
      }
    }
  }
}
