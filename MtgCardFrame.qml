import QtQuick
import QtQuick.Effects

Item {
  id: shell

  property var frame: ({
    outer: "#13151d",
    frameTop: "#222638",
    frameMid: "#1b1f2e",
    frameBot: "#161822"
  })
  property real outerRadius: 13
  property real innerRadius: 9
  property int outerPad: 8
  property int bottomPad: 8
  property bool showSheen: false
  property Item backdropSource: null
  property rect backdropRect: Qt.rect(0, 0, 0, 0)

  default property alias innerContent: innerFrame.data
  property alias outerOverlay: outerOverlayHost.data
  readonly property alias innerFrame: innerFrame

  readonly property bool useGpuBackdrop: shell.GraphicsInfo.api !== GraphicsInfo.Software
    && shell.backdropSource !== null
    && shell.backdropRect.width > 0
    && shell.backdropRect.height > 0
  readonly property color outerColor: Qt.color((frame && frame.outer) ? frame.outer : "#13151d")

  property string backdropVersion: ""

  // Only instantiate GPU backdrop blur pipeline for the active centered card;
  // capture on demand (live: false) instead of re-rendering the full battlefield 60x/sec
  Loader {
    id: backdropLoader
    anchors.fill: parent
    active: shell.useGpuBackdrop
    sourceComponent: Item {
      anchors.fill: parent

      Rectangle {
        id: outerBlurMask
        anchors.fill: parent
        radius: shell.outerRadius
        antialiasing: true
        color: "#ffffff"
        layer.enabled: true
        layer.smooth: true
        visible: false
      }

      ShaderEffectSource {
        id: borderBackdropCapture
        anchors.fill: parent
        visible: false
        live: false
        hideSource: false
        sourceItem: shell.backdropSource
        sourceRect: shell.backdropRect
        Component.onCompleted: Qt.callLater(scheduleUpdate)
        onSourceItemChanged: Qt.callLater(scheduleUpdate)
        onSourceRectChanged: Qt.callLater(scheduleUpdate)
      }

      Connections {
        target: shell
        function onBackdropVersionChanged() {
          Qt.callLater(borderBackdropCapture.scheduleUpdate)
        }
      }

      MultiEffect {
        anchors.fill: parent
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
    }
  }

  // Smooth 90% opacity outer card border tinted with theme outer color
  Rectangle {
    anchors.fill: parent
    radius: shell.outerRadius
    antialiasing: true
    color: Qt.rgba(shell.outerColor.r, shell.outerColor.g, shell.outerColor.b, 0.90)
  }

  // Subtle metallic foil sheen across focused / elevated card
  Rectangle {
    anchors.fill: parent
    anchors.margins: 1
    radius: Math.max(0, shell.outerRadius - 1)
    visible: shell.showSheen
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.0) }
      GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.03) }
      GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.07) }
      GradientStop { position: 0.65; color: Qt.rgba(1, 1, 1, 0.02) }
      GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
    }
  }

  // Inner theme-colored card body
  Rectangle {
    id: innerFrame
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.topMargin: shell.outerPad
    anchors.leftMargin: shell.outerPad
    anchors.rightMargin: shell.outerPad
    anchors.bottomMargin: shell.bottomPad
    radius: shell.innerRadius
    antialiasing: true
    gradient: Gradient {
      GradientStop { position: 0.0; color: (shell.frame && shell.frame.frameTop) ? shell.frame.frameTop : "#222638" }
      GradientStop { position: 0.50; color: (shell.frame && shell.frame.frameMid) ? shell.frame.frameMid : "#1b1f2e" }
      GradientStop { position: 1.0; color: (shell.frame && shell.frame.frameBot) ? shell.frame.frameBot : "#161822" }
    }
  }

  // Optional overlay host over the full card (used by MtgThemeCard for bottom strip & click area)
  Item {
    id: outerOverlayHost
    anchors.fill: parent
  }
}
