import QtQuick
import QtQuick.Effects

Item {
  id: root

  property vector2d offset: Qt.vector2d(0, 8)
  property real radius: 8
  property real blur: 20
  property real spread: 0
  property color color: Qt.rgba(0, 0, 0, 0.45)
  property bool cached: false

  readonly property bool isSoftware: root.GraphicsInfo.api === GraphicsInfo.Software

  // Hardware-accelerated Gaussian SDF shadow on GPU (OpenGL / Vulkan)
  RectangularShadow {
    anchors.fill: parent
    visible: !root.isSoftware
    offset: root.offset
    radius: root.radius
    blur: root.blur
    spread: root.spread
    color: root.color
    cached: root.cached
  }

  // Gaussian-weighted feathered shadow fallback when running under software backend
  Repeater {
    model: root.isSoftware ? 9 : 0
    delegate: Rectangle {
      required property int index
      readonly property real frac: (index + 1) / 9.0
      readonly property real expand: root.spread + root.blur * (0.72 * frac - 0.14)
      readonly property real weight: Math.exp(-2.6 * frac * frac)
      x: root.offset.x - expand
      y: root.offset.y - expand
      width: Math.max(2, root.width + expand * 2)
      height: Math.max(2, root.height + expand * 2)
      radius: Math.min(width / 2, height / 2, Math.max(0, root.radius + expand * 0.85))
      color: Qt.rgba(root.color.r, root.color.g, root.color.b, root.color.a * 0.18 * weight)
    }
  }
}
