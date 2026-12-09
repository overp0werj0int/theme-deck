import QtQuick
import qs.Commons as Commons

Item {
  id: stack

  property int cardCount: 0
  property real dealProgress: 1.0
  property bool interactive: true
  property bool upsideDown: false
  property real xStackSign: -1
  property color accentColor: "#7aa2f7"
  property color bgColor: "#161822"
  property color surfaceColor: "#222638"
  property bool isLightTheme: false
  property bool showCountBadge: true

  signal clicked()

  // Fat deck thins smoothly as cards deal into hand, never reaching zero (18 -> 9..11 cards thick)
  readonly property int maxLayers: 18
  readonly property int minLayers: Math.max(8, Math.min(11, Math.max(8, Math.round(cardCount / 8))))
  readonly property real visibleLayers: maxLayers - (maxLayers - minLayers) * Math.max(0, Math.min(1, dealProgress))
  readonly property real layerStep: Math.max(0.9, width * 0.007)
  readonly property real stackThicknessPx: visibleLayers * layerStep
  readonly property real cardRadius: Math.max(8, Math.round(width * 0.062))
  property real hoverLift: (interactive && deckArea.containsMouse) ? -7 : 0

  Behavior on hoverLift { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }

  // Deep grounded blurred shadow under the fat deck stack
  SoftShadow {
    anchors.fill: parent
    cached: true
    offset: Qt.vector2d(-stack.xStackSign * 4, 14)
    radius: stack.cardRadius
    blur: 28
    spread: 2
    color: Qt.rgba(0, 0, 0, stack.isLightTheme ? 0.36 : 0.68)
  }

  // Physical stacked card-stock slices giving authentic fat deck thickness
  Repeater {
    model: 18
    delegate: Rectangle {
      required property int index
      visible: index < Math.ceil(stack.visibleLayers)
      x: Math.round(stack.xStackSign * index * 0.25)
      y: Math.round(-index * stack.layerStep + stack.hoverLift * (index / 18.0) * 0.45)
      width: stack.width
      height: stack.height
      radius: stack.cardRadius
      antialiasing: true
      color: (index % 2 === 0) ? "#1b1822" : "#2b2530"
      border.width: 1
      border.color: (index % 3 === 0)
        ? Qt.rgba(0.86, 0.78, 0.62, 0.34)
        : Qt.rgba(0.55, 0.50, 0.44, 0.22)
    }
  }

  // Subtle accent hover aura behind the top card
  SoftShadow {
    visible: stack.interactive && deckArea.containsMouse
    x: Math.round(stack.xStackSign * stack.visibleLayers * 0.25)
    y: Math.round(-stack.stackThicknessPx + stack.hoverLift)
    width: parent.width
    height: parent.height
    offset: Qt.vector2d(0, 2)
    radius: stack.cardRadius
    blur: 22
    spread: 2
    color: Qt.rgba(stack.accentColor.r, stack.accentColor.g, stack.accentColor.b, 0.55)
  }

  // Top face-down card with ornate Omarchy Themes card back
  DeckCardBack {
    id: topDeckCard
    x: Math.round(stack.xStackSign * stack.visibleLayers * 0.25)
    y: Math.round(-stack.stackThicknessPx + stack.hoverLift)
    width: parent.width
    height: parent.height
    rotation: stack.upsideDown ? 180 : 0
    accentColor: stack.accentColor
    bgColor: stack.bgColor
    surfaceColor: stack.surfaceColor
  }

  // Compact deck count pill resting on the tabletop centered directly above the deck stack
  Rectangle {
    visible: stack.showCountBadge
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round(-stack.stackThicknessPx - height - 10)
    height: 20
    width: Math.round(stackCntTxt.implicitWidth) + 14
    radius: 10
    color: Qt.rgba(0.06, 0.05, 0.09, 0.88)
    border.width: 1
    border.color: (stack.interactive && deckArea.containsMouse) ? stack.accentColor : "#caa255"

    PlainText {
      id: stackCntTxt
      anchors.centerIn: parent
      anchors.verticalCenterOffset: 0.5
      text: String(stack.cardCount)
      color: "#fae4ab"
      font.family: Commons.Style.font.family
      font.pixelSize: 10
      font.bold: true
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
    }
  }

  MouseArea {
    id: deckArea
    anchors.fill: parent
    anchors.topMargin: -Math.round(stack.stackThicknessPx + 6)
    enabled: stack.interactive
    hoverEnabled: stack.interactive
    cursorShape: stack.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: {
      if (stack.interactive) stack.clicked()
    }
  }
}
