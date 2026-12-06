import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: ribbon

  property var deck: []
  property int selectedIndex: 0
  property color borderColor: Qt.rgba(1, 1, 1, 0.22)
  property color needleFill: "#ffffff"
  property color needleBorder: "#111318"
  property real activeHuePosition: {
    if (!deck || selectedIndex < 0 || selectedIndex >= deck.length) return 0.04
    return DeckModel.spectrumPositionForHue(deck[selectedIndex].hue)
  }

  signal jumpRequested(real normalizedPos)

  height: 18

  // Main rounded chromatic spectrum bar (Neutral segment 0..8% + 0..360 deg Hue)
  Rectangle {
    id: track
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.right: parent.right
    height: mouseArea.containsMouse ? 10 : 7
    radius: height / 2
    border.width: 1
    border.color: ribbon.borderColor
    clip: true

    Behavior on height { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }

    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.00; color: "#22242a" }
      GradientStop { position: 0.06; color: "#b8bdc8" }
      GradientStop { position: 0.08; color: "#ff3b4e" }
      GradientStop { position: 0.23; color: "#ffbf36" }
      GradientStop { position: 0.39; color: "#4cd964" }
      GradientStop { position: 0.54; color: "#34d2e0" }
      GradientStop { position: 0.69; color: "#4a7dff" }
      GradientStop { position: 0.85; color: "#c25eff" }
      GradientStop { position: 1.00; color: "#ff3b4e" }
    }

    // Tiny theme presence markers along the ribbon
    Repeater {
      model: Math.min(ribbon.deck ? ribbon.deck.length : 0, 96)
      delegate: Rectangle {
        required property int index
        readonly property real pos: DeckModel.spectrumPositionForHue(ribbon.deck[index].hue)
        x: Math.round(pos * track.width) - 1
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: track.height - 2
        radius: 1
        color: Qt.rgba(1, 1, 1, index === ribbon.selectedIndex ? 0.0 : 0.45)
      }
    }
  }

  // Active hue needle indicator
  Rectangle {
    id: needle
    x: Math.max(4, Math.min(ribbon.width - width - 4, ribbon.activeHuePosition * ribbon.width - width / 2))
    anchors.verticalCenter: parent.verticalCenter
    width: 10
    height: 16
    radius: 5
    color: ribbon.needleFill
    border.width: 2
    border.color: ribbon.needleBorder

    Behavior on x { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onPressed: function(mouse) {
      if (ribbon.width > 0) ribbon.jumpRequested(mouse.x / ribbon.width)
    }
    onPositionChanged: function(mouse) {
      if (pressed && ribbon.width > 0) ribbon.jumpRequested(mouse.x / ribbon.width)
    }
  }
}
