import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Rectangle {
  id: popover

  property var strings: null
  property string activeHex: ""
  property int tolerance: 32

  // Live theme-synced chrome colors
  property color bgColor: Qt.rgba(0.08, 0.09, 0.12, 0.95)
  property color surfaceColor: Qt.rgba(0.14, 0.16, 0.22, 0.85)
  property color outlineColor: Qt.rgba(0.48, 0.64, 0.97, 0.5)
  property color subtleBorderColor: Qt.rgba(1, 1, 1, 0.16)
  property color fgColor: "#f2f4fa"
  property color mutedColor: "#9aa2b5"
  property color accentColor: Commons.Color.accent
  property color accentFillColor: Qt.rgba(0.48, 0.64, 0.97, 0.25)
  property color urgentColor: "#f7768e"

  signal colorSelected(string hex)
  signal toleranceSelected(int deg)
  signal cleared()
  signal closeRequested()

  width: 316
  height: col.implicitHeight + 24
  radius: 12
  color: popover.bgColor
  border.width: 1
  border.color: popover.outlineColor

  SoftShadow {
    anchors.fill: parent
    offset: Qt.vector2d(0, 12)
    radius: parent.radius
    blur: 28
    spread: 1
    color: Qt.rgba(0, 0, 0, 0.48)
    z: -1
  }

  function t(key, fallback) {
    return strings ? strings.t(key) : fallback
  }

  Column {
    id: col
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: 12
    spacing: 10

    Row {
      width: parent.width
      spacing: 8

      PlainText {
        width: parent.width - clearBtn.width - 8
        anchors.verticalCenter: parent.verticalCenter
        text: popover.t("color.title", "Search by Color")
        color: popover.fgColor
        font.family: "Noto Serif"
        font.pixelSize: 13
        font.bold: true
      }

      Rectangle {
        id: clearBtn
        width: clearTxt.implicitWidth + 14
        height: 22
        radius: 6
        color: popover.activeHex
          ? Qt.rgba(popover.urgentColor.r, popover.urgentColor.g, popover.urgentColor.b, 0.22)
          : popover.surfaceColor
        border.width: 1
        border.color: popover.activeHex ? popover.urgentColor : popover.subtleBorderColor

        PlainText {
          id: clearTxt
          anchors.centerIn: parent
          text: popover.t("action.clear", "Clear")
          color: popover.activeHex ? popover.urgentColor : popover.mutedColor
          font.family: Commons.Style.font.family
          font.pixelSize: 10
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: popover.cleared()
        }
      }
    }

    PlainText {
      width: parent.width
      text: popover.t("color.subtitle", "Filter cards whose palette matches a target hue")
      color: popover.mutedColor
      font.family: Commons.Style.font.family
      font.pixelSize: 10
      wrapMode: Text.WordWrap
    }

    // Swatch grid (5 x 3)
    Grid {
      columns: 5
      spacing: 8
      width: parent.width

      Repeater {
        model: DeckModel.COLOR_SEARCH_SWATCHES
        delegate: Rectangle {
          required property var modelData
          readonly property bool isChosen: popover.activeHex.toLowerCase() === modelData.hex.toLowerCase()
          width: (popover.width - 24 - 32) / 5
          height: 30
          radius: 7
          color: modelData.hex
          border.width: isChosen ? 2 : 1
          border.color: isChosen ? popover.fgColor : popover.subtleBorderColor

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              hexInput.text = modelData.hex
              popover.colorSelected(modelData.hex)
            }
          }
        }
      }
    }

    // Custom hex input row
    Row {
      width: parent.width
      spacing: 8

      PlainText {
        anchors.verticalCenter: parent.verticalCenter
        text: popover.t("color.hexLabel", "Target Hex")
        color: popover.mutedColor
        font.family: Commons.Style.font.family
        font.pixelSize: 11
      }

      Rectangle {
        width: 18
        height: 18
        radius: 9
        anchors.verticalCenter: parent.verticalCenter
        color: DeckModel.isValidHex(hexInput.text) ? hexInput.text : (popover.activeHex || popover.accentColor)
        border.width: 1
        border.color: popover.subtleBorderColor
      }

      Rectangle {
        width: 108
        height: 26
        radius: 6
        color: popover.surfaceColor
        border.width: 1
        border.color: hexInput.activeFocus ? popover.accentColor : popover.subtleBorderColor

        TextInput {
          id: hexInput
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          verticalAlignment: TextInput.AlignVCenter
          text: popover.activeHex || "#"
          color: popover.fgColor
          font.family: Commons.Style.font.family
          font.pixelSize: 12
          maximumLength: 7
          selectByMouse: true
          onTextEdited: {
            if (DeckModel.isValidHex(text)) popover.colorSelected(text.toLowerCase())
          }
          Keys.onEscapePressed: popover.closeRequested()
        }
      }
    }

    // Tolerance pills (Strict / Balanced / Broad)
    Row {
      width: parent.width
      spacing: 6

      PlainText {
        anchors.verticalCenter: parent.verticalCenter
        text: popover.t("color.tolerance", "Hue Match")
        color: popover.mutedColor
        font.family: Commons.Style.font.family
        font.pixelSize: 11
      }

      Repeater {
        model: [
          { label: popover.t("color.tight", "Strict"), deg: 18 },
          { label: popover.t("color.balanced", "Balanced"), deg: 32 },
          { label: popover.t("color.broad", "Broad"), deg: 52 }
        ]
        delegate: Rectangle {
          required property var modelData
          readonly property bool selected: popover.tolerance === modelData.deg
          height: 24
          width: tolTxt.implicitWidth + 14
          radius: 6
          color: selected ? popover.accentFillColor : popover.surfaceColor
          border.width: 1
          border.color: selected ? popover.accentColor : popover.subtleBorderColor

          PlainText {
            id: tolTxt
            anchors.centerIn: parent
            text: modelData.label
            color: selected ? popover.fgColor : popover.mutedColor
            font.family: Commons.Style.font.family
            font.pixelSize: 10
            font.bold: selected
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: popover.toleranceSelected(modelData.deg)
          }
        }
      }
    }
  }
}
