import QtQuick
import qs.Commons as Commons
import qs.Ui
import "DeckModel.js" as DeckModel

BarWidget {
  id: root
  moduleName: "p0werj0int.mtg-theme-switcher"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string pluginId: "p0werj0int.mtg-theme-switcher"
  readonly property bool deckOpen: !!(root.bar && root.bar.shell
    && typeof root.bar.shell.isPluginOpen === "function"
    && root.bar.shell.isPluginOpen(pluginId))

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Nerd Font md-cards glyph (U+F0638)
    text: "\u{F0638}"
    active: root.deckOpen
    tooltipText: DeckModel.plain(strings.t("bar.tooltipIdle"), 80)
    onPressed: function(mouseButton) {
      if (!root.bar || !root.bar.shell) return
      if (mouseButton === Qt.RightButton) {
        if (typeof root.bar.shell.summon === "function")
          root.bar.shell.summon(root.pluginId, JSON.stringify({ tab: "favourites" }))
      } else {
        if (typeof root.bar.shell.toggle === "function")
          root.bar.shell.toggle(root.pluginId, "{}")
      }
    }
  }
}
