import QtQuick
import qs.Commons as Commons
import "DeckModel.js" as DeckModel

Rectangle {
  id: modal

  property var strings: null
  property var existingThemes: []
  property string activeWallpaperPath: ""
  property string errorMessage: ""
  property bool saving: false

  signal createRequested(var spec)
  signal closeRequested()

  property string themeName: ""
  property string mode: "dark"
  property string bgHex: "#161822"
  property string fgHex: "#d8dce8"
  property string accentHex: "#7aa2f7"
  property string redHex: "#f7768e"
  property string yellowHex: "#e0af68"
  property string greenHex: "#9ece6a"
  property string cyanHex: "#449dab"
  property string blueHex: "#7aa2f7"
  property string magentaHex: "#ad8ee6"
  property int wallpaperChoiceIdx: -1

  readonly property var wallpaperOptions: {
    var out = []
    if (!Array.isArray(existingThemes)) return out
    for (var i = 0; i < existingThemes.length && out.length < 24; i++) {
      var t = existingThemes[i]
      if (t && Array.isArray(t.wallpapers) && t.wallpapers.length > 0) {
        out.push({ name: t.name, path: t.wallpapers[0] })
      }
    }
    return out
  }

  readonly property string chosenWallpaper: {
    if (wallpaperChoiceIdx >= 0 && wallpaperChoiceIdx < wallpaperOptions.length)
      return wallpaperOptions[wallpaperChoiceIdx].path
    return activeWallpaperPath || (wallpaperOptions.length > 0 ? wallpaperOptions[0].path : "")
  }

  readonly property var previewCardData: {
    var bg = DeckModel.normalizeHex(bgHex, "#161822")
    var fg = DeckModel.normalizeHex(fgHex, "#d8dce8")
    var acc = DeckModel.normalizeHex(accentHex, "#7aa2f7")
    var r = DeckModel.normalizeHex(redHex, "#f7768e")
    var y = DeckModel.normalizeHex(yellowHex, "#e0af68")
    var g = DeckModel.normalizeHex(greenHex, "#9ece6a")
    var c = DeckModel.normalizeHex(cyanHex, "#449dab")
    var b = DeckModel.normalizeHex(blueHex, "#7aa2f7")
    var m = DeckModel.normalizeHex(magentaHex, "#ad8ee6")
    var hsl = DeckModel.hexToHsl(acc)
    var identity = mode === "light" && hsl.s < 0.45 ? "W"
      : (hsl.s < 0.14 ? (mode === "light" ? "W" : "B")
        : (hsl.h < 24 || hsl.h >= 330 ? "R"
          : (hsl.h < 66 ? (mode === "light" ? "W" : "M")
            : (hsl.h < 178 ? "G"
              : (hsl.h < 258 ? "U" : "B")))))
    return {
      slug: "preview",
      name: themeName.trim() || "Untitled Theme",
      source: "custom",
      deletable: true,
      mode: mode,
      contrast: 10.5,
      colors: {
        background: bg,
        surface: Qt.tint(bg, Qt.rgba(Qt.color(fg).r, Qt.color(fg).g, Qt.color(fg).b, 0.12)).toString(),
        foreground: fg,
        muted: fg,
        accent: acc,
        red: r,
        yellow: y,
        green: g,
        cyan: c,
        blue: b,
        magenta: m
      },
      mana: {
        identity: identity,
        pips: [identity, "R", "G"],
        pipColors: [acc, r, g],
        label: "Forged · Custom",
        flavor: "Crafted directly inside the MTG Theme Deck."
      },
      wallpapers: chosenWallpaper ? [chosenWallpaper] : [],
      preview: chosenWallpaper
    }
  }

  function t(key, fallback) {
    return strings ? strings.t(key) : fallback
  }

  function applyPreset(preset) {
    mode = preset.mode
    bgHex = preset.bg
    fgHex = preset.fg
    accentHex = preset.acc
    redHex = preset.r
    yellowHex = preset.y
    greenHex = preset.g
    cyanHex = preset.c
    blueHex = preset.b
    magentaHex = preset.m
  }

  function resetForm() {
    themeName = ""
    errorMessage = ""
    saving = false
    wallpaperChoiceIdx = -1
    applyPreset({
      mode: "dark",
      bg: "#161822", fg: "#d8dce8", acc: "#7aa2f7",
      r: "#f7768e", y: "#e0af68", g: "#9ece6a",
      c: "#449dab", b: "#7aa2f7", m: "#ad8ee6"
    })
    Qt.callLater(function() { nameInput.forceActiveFocus() })
  }

  function submit() {
    if (saving) return
    var trimmed = themeName.trim()
    var slug = trimmed.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
    if (slug.length < 2 || slug.length > 48) {
      errorMessage = t("creator.errorName", "Enter a name with letters or numbers (2-40 chars).")
      return
    }
    errorMessage = ""
    saving = true
    createRequested({
      name: trimmed,
      mode: mode,
      wallpaperSource: chosenWallpaper,
      colors: {
        background: DeckModel.normalizeHex(bgHex, "#161822"),
        foreground: DeckModel.normalizeHex(fgHex, "#d8dce8"),
        accent: DeckModel.normalizeHex(accentHex, "#7aa2f7"),
        red: DeckModel.normalizeHex(redHex, "#f7768e"),
        yellow: DeckModel.normalizeHex(yellowHex, "#e0af68"),
        green: DeckModel.normalizeHex(greenHex, "#9ece6a"),
        cyan: DeckModel.normalizeHex(cyanHex, "#449dab"),
        blue: DeckModel.normalizeHex(blueHex, "#7aa2f7"),
        magenta: DeckModel.normalizeHex(magentaHex, "#ad8ee6")
      }
    })
  }

  width: 740
  height: 468
  radius: 16
  color: Qt.rgba(0.07, 0.08, 0.11, 0.97)
  border.width: 2
  border.color: Qt.rgba(1, 1, 1, 0.16)

  // Block clicks passing through to backdrop
  MouseArea { anchors.fill: parent }

  Row {
    anchors.fill: parent
    anchors.margins: 20
    spacing: 22

    // Left: Live MTG Card Preview
    Column {
      width: 248
      spacing: 10
      anchors.verticalCenter: parent.verticalCenter

      MtgThemeCard {
        width: 244
        height: 342
        anchors.horizontalCenter: parent.horizontalCenter
        themeData: modal.previewCardData
        deckIndex: 0
        deckCount: 1
        isCentered: true
        isActiveTheme: false
        isFavourite: true
        animateBob: false
      }

      // Quick MTG Guild/Mana Presets
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Repeater {
          model: [
            { label: "W", col: "#e8dfc8", mode: "light", bg: "#f4efe4", fg: "#2a2620", acc: "#b3842d", r: "#c24438", y: "#c28b22", g: "#3c7d4b", c: "#2b7e8c", b: "#3b66a8", m: "#874b9e" },
            { label: "U", col: "#4997d6", mode: "dark",  bg: "#121a29", fg: "#d6e4f5", acc: "#5ba4f5", r: "#f06e7d", y: "#e0b366", g: "#6ec991", c: "#4ac2d6", b: "#5ba4f5", m: "#a98cf0" },
            { label: "B", col: "#7d6b91", mode: "dark",  bg: "#121017", fg: "#e0dae8", acc: "#a882e6", r: "#e65e77", y: "#d6a95c", g: "#73b888", c: "#5ba8b8", b: "#7b8ee0", m: "#a882e6" },
            { label: "R", col: "#e35d49", mode: "dark",  bg: "#1c1211", fg: "#f2ded8", acc: "#eb674f", r: "#f25c54", y: "#f0a94d", g: "#82bd6e", c: "#58aeb0", b: "#6c8fd9", m: "#cf70b4" },
            { label: "G", col: "#4fae6f", mode: "dark",  bg: "#141d17", fg: "#d8e8dc", acc: "#69bf83", r: "#e06c65", y: "#dbb05e", g: "#69bf83", c: "#54b5a6", b: "#6297cc", m: "#b585c7" }
          ]
          delegate: Rectangle {
            required property var modelData
            width: 30
            height: 24
            radius: 12
            color: modelData.col
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.35)

            PlainText {
              anchors.centerIn: parent
              text: modelData.label
              color: "#15161a"
              font.family: "Noto Serif"
              font.pixelSize: 11
              font.bold: true
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: modal.applyPreset(modelData)
            }
          }
        }
      }
    }

    // Right: Form controls
    Column {
      width: parent.width - 270
      spacing: 12

      // Header
      Row {
        width: parent.width
        spacing: 8

        Column {
          width: parent.width - 32
          spacing: 2

          PlainText {
            text: modal.t("creator.title", "Forge Custom Theme")
            color: "#f4f6fc"
            font.family: "Noto Serif"
            font.pixelSize: 17
            font.bold: true
          }
          PlainText {
            text: modal.t("creator.subtitle", "Design a new Omarchy theme card and save to ~/.config/omarchy/themes/")
            color: "#9aa3b8"
            font.family: Commons.Style.font.family
            font.pixelSize: 10
          }
        }

        Rectangle {
          width: 26
          height: 26
          radius: 13
          color: Qt.rgba(1, 1, 1, 0.08)
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.16)

          PlainText {
            anchors.centerIn: parent
            text: "✕"
            color: "#d4dae8"
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: modal.closeRequested()
          }
        }
      }

      // Theme Name + Dark/Light Mode
      Row {
        width: parent.width
        spacing: 10

        Column {
          width: parent.width - 134
          spacing: 4

          PlainText {
            text: modal.t("creator.name", "Theme Name")
            color: "#c5cde0"
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }

          Rectangle {
            width: parent.width
            height: 32
            radius: 7
            color: Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            border.color: nameInput.activeFocus ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.18)

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              anchors.left: parent.left
              anchors.leftMargin: 10
              visible: !nameInput.text
              text: modal.t("creator.namePlaceholder", "e.g. Phyrexian Dusk")
              color: "#6b748a"
              font.family: Commons.Style.font.family
              font.pixelSize: 12
            }

            TextInput {
              id: nameInput
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              verticalAlignment: TextInput.AlignVCenter
              text: modal.themeName
              onTextEdited: modal.themeName = text
              color: "#f4f6fc"
              font.family: Commons.Style.font.family
              font.pixelSize: 12
              maximumLength: 40
              selectByMouse: true
              Keys.onReturnPressed: modal.submit()
              Keys.onEscapePressed: modal.closeRequested()
            }
          }
        }

        Column {
          width: 124
          spacing: 4

          PlainText {
            text: modal.t("creator.mode", "Appearance")
            color: "#c5cde0"
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }

          Row {
            spacing: 6

            Repeater {
              model: [
                { id: "dark", lbl: "Dark" },
                { id: "light", lbl: "Light" }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool sel: modal.mode === modelData.id
                width: 59
                height: 32
                radius: 7
                color: sel ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.28) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: sel ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.16)

                PlainText {
                  anchors.centerIn: parent
                  text: modelData.lbl
                  color: sel ? "#ffffff" : "#b8c0d4"
                  font.family: Commons.Style.font.family
                  font.pixelSize: 12
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: modal.mode = modelData.id
                }
              }
            }
          }
        }
      }

      // Color Grid (3x3 editable hex fields)
      PlainText {
        text: modal.t("creator.colors", "Mana Palette")
        color: "#c5cde0"
        font.family: Commons.Style.font.family
        font.pixelSize: 11
      }

      Grid {
        columns: 3
        rowSpacing: 8
        columnSpacing: 8
        width: parent.width

        Repeater {
          model: [
            { key: "bgHex",      label: "Background" },
            { key: "fgHex",      label: "Foreground" },
            { key: "accentHex",  label: "Accent" },
            { key: "redHex",     label: "Red" },
            { key: "yellowHex",  label: "Yellow" },
            { key: "greenHex",   label: "Green" },
            { key: "cyanHex",    label: "Cyan" },
            { key: "blueHex",    label: "Blue" },
            { key: "magentaHex", label: "Magenta" }
          ]
          delegate: Rectangle {
            required property var modelData
            width: (parent.width - 16) / 3
            height: 44
            radius: 7
            color: Qt.rgba(1, 1, 1, 0.05)
            border.width: 1
            border.color: colorInput.activeFocus ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.14)

            Row {
              anchors.fill: parent
              anchors.margins: 7
              spacing: 8

              Rectangle {
                width: 24
                height: 24
                radius: 5
                anchors.verticalCenter: parent.verticalCenter
                color: DeckModel.normalizeHex(modal[modelData.key], "#7aa2f7")
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.30)
              }

              Column {
                width: parent.width - 32
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                PlainText {
                  text: modelData.label
                  color: "#8e97ad"
                  font.family: Commons.Style.font.family
                  font.pixelSize: 10
                }

                TextInput {
                  id: colorInput
                  width: parent.width
                  text: modal[modelData.key]
                  color: "#eef1f8"
                  font.family: Commons.Style.font.family
                  font.pixelSize: 12
                  maximumLength: 7
                  selectByMouse: true
                  onTextEdited: {
                    if (DeckModel.isValidHex(text)) modal[modelData.key] = text.toLowerCase()
                  }
                  Keys.onEscapePressed: modal.closeRequested()
                }
              }
            }
          }
        }
      }

      // Wallpaper source cycler
      Row {
        width: parent.width
        spacing: 8

        PlainText {
          id: wpLabel
          anchors.verticalCenter: parent.verticalCenter
          text: modal.t("creator.wallpaper", "Card Artwork")
          color: "#c5cde0"
          font.family: Commons.Style.font.family
          font.pixelSize: 11
        }

        Rectangle {
          height: 28
          width: parent.width - wpLabel.implicitWidth - 8
          radius: 7
          color: Qt.rgba(1, 1, 1, 0.06)
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.14)

          PlainText {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: modal.wallpaperChoiceIdx >= 0 && modal.wallpaperChoiceIdx < modal.wallpaperOptions.length
              ? modal.wallpaperOptions[modal.wallpaperChoiceIdx].name
              : modal.t("creator.wallpaperNone", "Use active theme wallpaper")
            color: "#dce2f0"
            font.family: Commons.Style.font.family
            font.pixelSize: 11
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (modal.wallpaperOptions.length === 0) return
              modal.wallpaperChoiceIdx = (modal.wallpaperChoiceIdx + 1) % modal.wallpaperOptions.length
            }
          }
        }
      }

      // Error message + Footer Buttons
      Row {
        width: parent.width
        spacing: 10

        PlainText {
          width: parent.width - cancelBtn.width - saveBtn.width - 20
          anchors.verticalCenter: parent.verticalCenter
          text: modal.errorMessage
          color: "#ff8c96"
          font.family: Commons.Style.font.family
          font.pixelSize: 11
          elide: Text.ElideRight
        }

        Rectangle {
          id: cancelBtn
          height: 32
          width: cancelTxt.implicitWidth + 24
          radius: 7
          color: Qt.rgba(1, 1, 1, 0.07)
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.16)

          PlainText {
            id: cancelTxt
            anchors.centerIn: parent
            text: modal.t("action.cancel", "Cancel")
            color: "#d4dae8"
            font.family: Commons.Style.font.family
            font.pixelSize: 12
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: modal.closeRequested()
          }
        }

        Rectangle {
          id: saveBtn
          height: 32
          width: saveTxt.implicitWidth + 28
          radius: 7
          color: modal.saving ? Qt.rgba(0.5, 0.5, 0.5, 0.35) : Commons.Color.accent
          border.width: 1
          border.color: Qt.lighter(Commons.Color.accent, 1.25)

          PlainText {
            id: saveTxt
            anchors.centerIn: parent
            text: modal.t("action.save", "Forge Theme")
            color: "#11131a"
            font.family: "Noto Serif"
            font.pixelSize: 12
            font.bold: true
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: modal.submit()
          }
        }
      }
    }
  }
}
