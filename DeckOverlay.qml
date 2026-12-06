import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Ui

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property bool opened: false

  readonly property string pluginDir: {
    if (manifest && manifest.__sourceDir) return String(manifest.__sourceDir)
    var u = String(Qt.resolvedUrl("."))
    if (u.indexOf("file://") === 0) u = u.slice(7)
    return u.replace(/\/$/, "")
  }

  function open(payloadJson) {
    opened = true
    deckView.prepareOpen(payloadJson)
  }

  function close() {
    opened = false
    deckView.prepareClose()
  }

  function dismiss() {
    close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "p0werj0int.mtg-theme-switcher")
  }

  function toggle() {
    if (opened) dismiss()
    else open("{}")
  }

  // Parameterless IPC surface (matches Omarchy plugin security guidelines)
  IpcHandler {
    target: "p0werj0int.mtg-theme-switcher"
    function open(): void { root.open("{}") }
    function close(): void { root.dismiss() }
    function toggle(): void { root.toggle() }
    function rescan(): void { deckView.runScan() }
  }

  OverlayWindow {
    id: overlay
    shown: root.opened
    WlrLayershell.namespace: "omarchy-mtg-theme-deck"

    DeckView {
      id: deckView
      anchors.fill: parent
      omarchyPath: root.omarchyPath
      pluginDir: root.pluginDir
      active: root.opened
      onDismissRequested: root.dismiss()
    }
  }
}
