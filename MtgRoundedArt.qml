import QtQuick
import QtQuick.Effects

Item {
  id: artFrame

  property string artUrl: ""
  property var colors: ({
    background: "#161822",
    surface: "#222638",
    accent: "#7aa2f7"
  })
  property var frame: ({
    frameTop: "#222638",
    frameMid: "#1b1f2e",
    frameBot: "#161822"
  })
  property real cornerRadius: 7
  property int decodeWidth: 320
  property int decodeHeight: 200
  property real frameYOffset: 0
  property real frameHeight: 1
  property real imageOpacity: 1.0

  default property alias overlayContent: overlayHost.data

  readonly property bool useGpuMask: artFrame.GraphicsInfo.api !== GraphicsInfo.Software

  // Source layer containing wallpaper + fallback swatch gradient
  Rectangle {
    id: artContent
    anchors.fill: parent
    radius: artFrame.cornerRadius
    color: (artFrame.colors && artFrame.colors.background) ? artFrame.colors.background : "#161822"
    clip: true
    layer.enabled: artFrame.useGpuMask
    layer.smooth: true
    visible: !artFrame.useGpuMask

    Rectangle {
      anchors.fill: parent
      radius: artFrame.cornerRadius
      visible: artImg.status !== Image.Ready
      gradient: Gradient {
        GradientStop { position: 0.0; color: (artFrame.colors && artFrame.colors.background) ? artFrame.colors.background : "#161822" }
        GradientStop { position: 0.55; color: (artFrame.colors && artFrame.colors.surface) ? artFrame.colors.surface : "#222638" }
        GradientStop { position: 1.0; color: Qt.darker((artFrame.colors && artFrame.colors.surface) ? artFrame.colors.surface : "#222638", 1.18) }
      }
    }

    Image {
      id: artImg
      anchors.fill: parent
      source: artFrame.artUrl
      fillMode: Image.PreserveAspectCrop
      clip: true
      asynchronous: true
      cache: true
      smooth: true
      opacity: artFrame.imageOpacity
      sourceSize.width: artFrame.decodeWidth
      sourceSize.height: artFrame.decodeHeight
    }
  }

  // Anti-aliased rounded mask matching cornerRadius
  Rectangle {
    id: artMask
    anchors.fill: parent
    radius: artFrame.cornerRadius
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

  // Software-backend corner-rounding fallback (never allocated on GPU)
  Loader {
    anchors.fill: parent
    active: !artFrame.useGpuMask
    sourceComponent: Canvas {
      anchors.fill: parent
      antialiasing: true
      renderStrategy: Canvas.Cooperative
      property color topCol: (artFrame.frame && artFrame.frame.frameTop) ? artFrame.frame.frameTop : "#222638"
      property color midCol: (artFrame.frame && artFrame.frame.frameMid) ? artFrame.frame.frameMid : "#1b1f2e"
      property color botCol: (artFrame.frame && artFrame.frame.frameBot) ? artFrame.frame.frameBot : "#161822"
      property real rad: artFrame.cornerRadius
      property real yOff: artFrame.frameYOffset
      property real fullH: Math.max(1, artFrame.frameHeight)
      onTopColChanged: requestPaint()
      onMidColChanged: requestPaint()
      onBotColChanged: requestPaint()
      onRadChanged: requestPaint()
      onYOffChanged: requestPaint()
      onFullHChanged: requestPaint()
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        var r = Math.min(rad, width * 0.5, height * 0.5)
        var w = width
        var h = height
        var grad = ctx.createLinearGradient(0, -yOff, 0, fullH - yOff)
        grad.addColorStop(0.0, topCol)
        grad.addColorStop(0.5, midCol)
        grad.addColorStop(1.0, botCol)
        ctx.fillStyle = grad
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(w, 0)
        ctx.lineTo(w, h)
        ctx.lineTo(0, h)
        ctx.closePath()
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
  }

  Item {
    id: overlayHost
    anchors.fill: parent
  }
}
