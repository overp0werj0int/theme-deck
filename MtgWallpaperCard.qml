import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: wpCard

  property var themeData: null
  property string wallpaperPath: ""
  property bool isElevated: false
  property bool isHovered: false
  property bool isLightTheme: false
  property real floatOffset: 0

  property int outerPad: 5
  property int sectionPad: 5
  property real outerRadius: 9
  property real innerRadius: 6
  property real artRadius: 4
  property int decodeWidth: 320
  property int decodeHeight: 200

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
  readonly property var frame: DeckModel.themeCardFrame(colors, themeData ? themeData.mode : "dark")
  readonly property string artUrl: DeckModel.fileUrl(wallpaperPath)

  readonly property real targetLift: isElevated ? -9 : (isHovered ? -4 : 0)
  property real liftOffset: targetLift
  Behavior on liftOffset { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }

  // Grounded blurred shadow on the playmat (deepens & softens as the card elevates)
  SoftShadow {
    anchors.centerIn: parent
    width: parent.width * (wpCard.isElevated ? 0.99 : 0.95)
    height: parent.height * (wpCard.isElevated ? 0.94 : 0.90)
    offset: Qt.vector2d(0, wpCard.isElevated ? (10 - wpCard.floatOffset * 0.45) : (wpCard.isHovered ? 6 : 3))
    radius: wpCard.outerRadius
    blur: wpCard.isElevated ? 26 : (wpCard.isHovered ? 16 : 10)
    spread: wpCard.isElevated ? 0 : -1
    color: Qt.rgba(0, 0, 0, wpCard.isElevated
      ? (wpCard.isLightTheme ? 0.30 : 0.66)
      : (wpCard.isHovered
          ? (wpCard.isLightTheme ? 0.22 : 0.50)
          : (wpCard.isLightTheme ? 0.16 : 0.42)))
    Behavior on blur { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }
  }

  // Landscape card using the exact shared MtgCardFrame + MtgRoundedArt (border, theme area, rounded wallpaper)
  MtgCardFrame {
    id: cardShell
    x: 0
    y: wpCard.liftOffset + wpCard.floatOffset
    width: parent.width
    height: parent.height
    scale: wpCard.isElevated ? 1.07 : (wpCard.isHovered ? 1.03 : 0.98)
    frame: wpCard.frame
    outerRadius: wpCard.outerRadius
    innerRadius: wpCard.innerRadius
    outerPad: wpCard.outerPad
    bottomPad: wpCard.outerPad
    showSheen: wpCard.isElevated

    Behavior on scale { NumberAnimation { duration: Commons.Style.duration(180); easing.type: Easing.OutCubic } }

    MtgRoundedArt {
      anchors.fill: parent
      anchors.margins: wpCard.sectionPad
      artUrl: wpCard.artUrl
      colors: wpCard.colors
      frame: wpCard.frame
      cornerRadius: wpCard.artRadius
      decodeWidth: wpCard.decodeWidth
      decodeHeight: wpCard.decodeHeight
      frameYOffset: wpCard.sectionPad
      frameHeight: cardShell.innerFrame.height
      imageOpacity: wpCard.isElevated ? 1.0 : (wpCard.isHovered ? 0.96 : 0.88)
    }
  }
}
