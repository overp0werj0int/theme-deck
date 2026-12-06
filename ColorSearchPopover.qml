import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Rectangle {
  id: popover

  property var strings: null
  property string activeHex: ""
  property int tolerance: 32

  signal colorSelected(string hex)
  signal toleranceSelected(int deg)
  signal cleared()
  signal closeRequested()

  width: 316
  height: col.implicitHeight + 24
  radius: 12
  color: Qt.rgba(0.08, 0.09, 0.12, 0.96)
  border.width: 1
  border.color: Qt.rgba(1, 1, 1, 0.16)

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
        color: "#f2f4fa"
        font.family: "Noto Serif"
        font.pixelSize: 13
        font.bold: true
      }

      Rectangle {
        id: clearBtn
        width: clearTxt.implicitWidth + 14
        height: 22
        radius: 6
        color: popover.activeHex ? Qt.rgba(0.95, 0.42, 0.46, 0.22) : Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: popover.activeHex ? Qt.rgba(0.95, 0.42, 0.46, 0.65) : Qt.rgba(1, 1, 1, 0.12)

        PlainText {
          id: clearTxt
          anchors.centerIn: parent
          text: popover.t("action.clear", "Clear")
          color: popover.activeHex ? "#ff9ba3" : "#9aa2b5"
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
      color: "#9aa2b5"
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
          border.color: isChosen ? "#ffffff" : Qt.rgba(1, 1, 1, 0.22)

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
        color: "#c5ccdc"
        font.family: Commons.Style.font.family
        font.pixelSize: 11
      }

      Rectangle {
        width: 18
        height: 18
        radius: 9
        anchors.verticalCenter: parent.verticalCenter
        color: DeckModel.isValidHex(hexInput.text) ? hexInput.text : (popover.activeHex || "#4a5160")
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.35)
      }

      Rectangle {
        width: 108
        height: 26
        radius: 6
        color: Qt.rgba(1, 1, 1, 0.07)
        border.width: 1
        border.color: hexInput.activeFocus ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.16)

        TextInput {
          id: hexInput
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          verticalAlignment: TextInput.AlignVCenter
          text: popover.activeHex || "#"
          color: "#f2f4fa"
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
        color: "#c5ccdc"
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
          color: selected ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.26) : Qt.rgba(1, 1, 1, 0.06)
          border.width: 1
          border.color: selected ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.14)

          PlainText {
            id: tolTxt
            anchors.centerIn: parent
            text: modelData.label
            color: selected ? "#ffffff" : "#b8c0d4"
            font.family: Commons.Style.font.family
            font.pixelSize: 10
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
