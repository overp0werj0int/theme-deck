import QtQuick
import qs.Commons as Commons

Item {
  id: ring

  property var manaColors: []
  property bool animateFloat: true
  property bool isLightTheme: false
  property bool mirrored: false
  property real orbitRadius: 38
  property int orbSize: 22

  width: 112
  height: 112

  property real floatY: 0
  SequentialAnimation on floatY {
    running: ring.animateFloat && ring.visible && ring.manaColors && ring.manaColors.length > 0 && Commons.Style.duration(100) > 0
    loops: Animation.Infinite
    NumberAnimation { from: ring.mirrored ? -4 : 0; to: ring.mirrored ? 0 : -4; duration: ring.mirrored ? 2300 : 2200; easing.type: Easing.InOutSine }
    NumberAnimation { from: ring.mirrored ? 0 : -4; to: ring.mirrored ? -4 : 0; duration: ring.mirrored ? 2300 : 2200; easing.type: Easing.InOutSine }
  }

  Item {
    id: disk
    anchors.horizontalCenter: parent.horizontalCenter
    y: ring.floatY
    width: parent.width
    height: parent.height

    transform: [
      Rotation { origin.x: disk.width / 2; origin.y: disk.height / 2; axis { x: 1; y: 0; z: 0 } angle: 28 },
      Rotation { origin.x: disk.width / 2; origin.y: disk.height / 2; axis { x: 0; y: 1; z: 0 } angle: ring.mirrored ? -14 : 14 },
      Rotation { origin.x: disk.width / 2; origin.y: disk.height / 2; axis { x: 0; y: 0; z: 1 } angle: ring.mirrored ? 8 : -8 }
    ]

    Repeater {
      model: ring.manaColors
      delegate: Item {
        required property var modelData
        required property int index
        readonly property real angleRad: (index * 60 + (ring.mirrored ? 90 : -90)) * Math.PI / 180
        width: ring.orbSize
        height: ring.orbSize
        x: Math.round(disk.width / 2 + Math.cos(angleRad) * ring.orbitRadius - width / 2)
        y: Math.round(disk.height / 2 + Math.sin(angleRad) * ring.orbitRadius - height / 2)

        SoftShadow {
          anchors.horizontalCenter: parent.horizontalCenter
          y: parent.height - 5 - ring.floatY * 0.65
          width: Math.round(ring.orbSize * 0.82)
          height: Math.round(ring.orbSize * 0.46)
          offset: Qt.vector2d(0, 3)
          radius: height / 2
          blur: 10
          spread: 1
          color: Qt.rgba(0, 0, 0, ring.isLightTheme ? 0.26 : 0.54)
        }

        SoftShadow {
          anchors.fill: parent
          cached: true
          offset: Qt.vector2d(0, 0)
          radius: ring.orbSize / 2
          blur: 11
          spread: 1
          color: Qt.rgba(Qt.color(modelData).r, Qt.color(modelData).g, Qt.color(modelData).b, ring.isLightTheme ? 0.32 : 0.46)
        }

        Rectangle {
          anchors.fill: parent
          radius: ring.orbSize / 2
          color: modelData
          border.width: 1.5
          border.color: Qt.darker(modelData, 1.45)

          Rectangle {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 2.5
            width: Math.round(ring.orbSize * 0.45)
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.44)
          }
        }
      }
    }
  }
}
