import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Item {
  id: wing

  property var themeData: null
  property var wallpapers: []
  property int selectedIndex: 0
  property bool interactive: true
  property bool animateFloat: true
  property bool isLightTheme: false

  property int cardWidth: 130
  property int cardHeight: 86
  property int cardGap: 10
  property int outerPad: 5
  property int sectionPad: 5
  property real outerRadius: 9
  property real innerRadius: 6
  property real artRadius: 4
  property int decodeWidth: 320
  property int decodeHeight: 200

  property real quarterWidth: 416
  property real quarterHeight: 240
  property real maxExpandWidth: 520
  property real maxExpandHeight: 540
  property bool anchorBottom: true
  property bool forceUnstacked: false

  signal wallpaperSelected(int wpIndex)

  property bool stackExpanded: false
  readonly property bool effectiveHovered: forceUnstacked || stackExpanded

  readonly property var layout: DeckModel.wallpaperWingLayout(
    wallpapers ? wallpapers.length : 0,
    {
      cardW: cardWidth,
      cardH: cardHeight,
      gapX: cardGap,
      gapY: cardGap,
      quarterW: quarterWidth,
      quarterH: quarterHeight,
      maxExpandW: maxExpandWidth,
      maxExpandH: maxExpandHeight,
      anchorBottom: anchorBottom,
      hovered: effectiveHovered
    }
  )
  readonly property bool isStacked: layout.isStacked
  readonly property bool isUnstackedNow: layout.unstacked

  width: Math.max(1, layout.width)
  height: Math.max(1, layout.height)

  Behavior on width { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on height { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }

  // Reset expansion cleanly when switching themes
  onThemeDataChanged: {
    collapseTimer.stop()
    if (!wingHover.hovered) stackExpanded = false
  }

  // Non-exclusive hover detector covering the whole wing so cards stay unstacked seamlessly across gaps
  HoverHandler {
    id: wingHover
    onHoveredChanged: {
      if (hovered) {
        collapseTimer.stop()
        if (wing.isStacked) wing.stackExpanded = true
      } else {
        collapseTimer.restart()
      }
    }
  }

  Timer {
    id: collapseTimer
    interval: 160
    repeat: false
    onTriggered: {
      if (!wingHover.hovered) wing.stackExpanded = false
    }
  }

  // Soft ambient float bob
  property real floatY: 0
  SequentialAnimation on floatY {
    running: wing.animateFloat && wing.visible && wing.wallpapers && wing.wallpapers.length > 0 && Commons.Style.duration(100) > 0
    loops: Animation.Infinite
    NumberAnimation { from: 0; to: -4; duration: 2400; easing.type: Easing.InOutSine }
    NumberAnimation { from: -4; to: 0; duration: 2400; easing.type: Easing.InOutSine }
  }

  Repeater {
    model: wing.wallpapers
    delegate: Item {
      id: slotItem
      required property var modelData
      required property int index

      readonly property var slotPos: (wing.layout && wing.layout.items && index < wing.layout.items.length)
        ? wing.layout.items[index]
        : ({ x: 0, y: 0, z: index + 1 })
      readonly property bool isSelectedWp: index === wing.selectedIndex
      readonly property real bobContribution: isSelectedWp
        ? wing.floatY
        : (cardMouse.containsMouse ? wing.floatY * 0.45 : wing.floatY * 0.25)

      x: slotPos.x
      y: slotPos.y
      width: wing.cardWidth
      height: wing.cardHeight
      // Keep stacking front-to-back natural; promote hovered card above peers, and selected card above its stack
      z: cardMouse.containsMouse
        ? 120
        : (isSelectedWp ? 100 : slotPos.z)

      Behavior on x { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }
      Behavior on y { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }

      MtgWallpaperCard {
        anchors.fill: parent
        themeData: wing.themeData
        wallpaperPath: modelData
        isElevated: slotItem.isSelectedWp
        isHovered: wing.interactive && cardMouse.containsMouse
        isLightTheme: wing.isLightTheme
        floatOffset: slotItem.bobContribution
        outerPad: wing.outerPad
        sectionPad: wing.sectionPad
        outerRadius: wing.outerRadius
        innerRadius: wing.innerRadius
        artRadius: wing.artRadius
        decodeWidth: wing.decodeWidth
        decodeHeight: wing.decodeHeight
      }

      MouseArea {
        id: cardMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: wing.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
          if (wing.interactive) wing.wallpaperSelected(index)
        }
      }
    }
  }
}
