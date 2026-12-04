import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

// Bar button: left-click toggles the mini vault popup, middle-click opens the full app.
BarWidget {
  id: root
  moduleName: "tobeytg.dashlane"
  // Vertical bar: span the bar's width, stack by the icon slot; horizontal: the reverse.
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  function injectPanel() {
    var t = panelLoader.item; if (!t) return
    t.bar = root.bar; t.settings = root.settings; t.anchorItem = button; t.hostWidget = root
  }
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  function open() { if (panelLoader.item) panelLoader.item.openFromHotkey() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch() }
  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  // Locks the vault with the screen; its "locked"/"unlocked" lines drive the icon.
  property bool vaultLocked: true
  Process { running: true
    command: [decodeURIComponent(Qt.resolvedUrl("bin/dashlane-lock-watch").toString().replace(/^file:\/\//, ""))]
    stdout: SplitParser { onRead: function (line) { root.vaultLocked = line !== "unlocked" } } }

  Loader { id: panelLoader; active: true; source: Qt.resolvedUrl("Panel.qml"); visible: false
    onLoaded: { root.injectPanel(); Qt.callLater(root.injectPanel) } }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vaultLocked ? "󰌾" : "󰌿"
    slotSize: Style.bar.statusSlot
    fontSize: Style.font.caption
    tooltipText: root.vaultLocked ? "Vault locked" : "Vault unlocked"
    onPressed: function (b) {
      if (!panelLoader.item) return
      if (b === Qt.MiddleButton) panelLoader.item.openApp()
      else panelLoader.item.toggle()
    }
  }
}
