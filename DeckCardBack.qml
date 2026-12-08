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
        anchors.margins: Math.max(3, Math.round(parent.width * 0.036))
        radius: Math.max(4, Math.round(parent.width * 0.032))
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0.88, 0.72, 0.38, 0.42)
      }

      // Single crisp vector Canvas for razor-straight corner diamonds + enlarged Omarchy labyrinth mark
      Canvas {
        id: backEmblem
        anchors.fill: parent
        antialiasing: true
        smooth: true
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          ctx.clearRect(0, 0, width, height)
          var w = width
          var h = height

          // 4 crisp anti-aliased vector corner diamonds (straight edges, no rotated-rect staircasing)
          var dr = Math.max(4.0, w * 0.042)
          var padX = Math.max(10, w * 0.115)
          var padY = Math.max(10, h * 0.085)
          var corners = [
            [padX, padY],
            [w - padX, padY],
            [padX, h - padY],
            [w - padX, h - padY]
          ]
          ctx.fillStyle = "rgba(217, 180, 104, 0.80)"
          for (var i = 0; i < corners.length; i++) {
            var cx = corners[i][0]
            var cy = corners[i][1]
            ctx.beginPath()
            ctx.moveTo(cx, cy - dr)
            ctx.lineTo(cx + dr, cy)
            ctx.lineTo(cx, cy + dr)
            ctx.lineTo(cx - dr, cy)
            ctx.closePath()
            ctx.fill()
          }

          // Slightly enlarged Omarchy labyrinth emblem in burnished gold (15x15 exact grid)
          var logoSize = Math.max(36, Math.round(w * 0.48))
          var u = logoSize / 15.0
          var ox = (w - logoSize) * 0.5
          var oy = h * 0.41 - logoSize * 0.5
          var grad = ctx.createLinearGradient(ox, oy, ox + logoSize, oy + logoSize)
          grad.addColorStop(0.0, "#fff0bd")
          grad.addColorStop(0.5, "#dfb55b")
          grad.addColorStop(1.0, "#a87e30")
          ctx.fillStyle = grad

          ctx.fillRect(ox, oy, 15 * u, u)
          ctx.fillRect(ox, oy, u, 15 * u)
          ctx.fillRect(ox + 14 * u, oy, u, 15 * u)
          ctx.fillRect(ox, oy + 14 * u, 8 * u, u)
          ctx.fillRect(ox + 9 * u, oy + 14 * u, 6 * u, u)

          ctx.fillRect(ox + 2 * u, oy + 2 * u, 6 * u, u)
          ctx.fillRect(ox + 11 * u, oy + 2 * u, 2 * u, u)
          ctx.fillRect(ox + 2 * u, oy + 2 * u, u, 11 * u)
          ctx.fillRect(ox + 12 * u, oy + 2 * u, u, 11 * u)
          ctx.fillRect(ox + 2 * u, oy + 12 * u, 11 * u, u)

          ctx.fillRect(ox + 7 * u, oy + u, u, 2 * u)
          ctx.fillRect(ox + u, oy + 7 * u, u, u)
          ctx.fillRect(ox + 7 * u, oy + 13 * u, u, u)
        }
      }

      // Classic MTG 5-orb color dot arc below the Omarchy logo
      Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.72)
        width: Math.round(parent.width * 0.68)
        height: Math.round(parent.height * 0.16)

        Repeater {
          model: back.orbColors
          delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property int count: back.orbColors.length
            readonly property real t: count > 1 ? index / (count - 1) : 0.5
            readonly property real arcY: Math.sin(t * Math.PI) * (parent.height * 0.34)
            readonly property int orbD: Math.max(8, Math.round(back.width * 0.095))
            width: orbD
            height: orbD
            radius: orbD / 2
            antialiasing: true
            x: Math.round(t * (parent.width - orbD))
            y: Math.round(arcY)
            color: modelData
            border.width: 1
            border.color: Qt.darker(modelData, 1.55)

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
