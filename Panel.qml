import QtQuick
import QtQuick.Controls as QQC
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Mini popup under the bar icon: search, ⏎ copies the password, ^L login, ^O OTP,
// "Open app" launches the full window. Metadata only (dashlane-list); copies via dashlane-copy.
Panel {
  id: root
  moduleName: "tobeytg.dashlane"
  ipcTarget: "tobeytg.dashlane"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  // Scripts live next to this file (the repo root is the plugin), so no PATH setup is needed.
  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, ""))
  readonly property string binDir: pluginDir + "bin/"
  function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }   // shell-quote for bar.run()
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  property var entries: []
  property bool locked: false
  property int cursor: 0
  property string toast: ""
  readonly property int maxRows: 8
  readonly property var filtered: {
    var q = search.text.toLowerCase().split(/\s+/).filter(Boolean)
    return entries.filter(function (e) {
      var hay = [e.title, e.url, e.login, e.email].join(" ").toLowerCase()
      return q.every(function (w) { return hay.indexOf(w) >= 0 })
    }).slice(0, maxRows)
  }

  // Keep the cached list between opens (dashlane-list costs ~0.65s); refresh in the background
  // when it's older than 5 minutes or empty, so the popup is instant with the last known entries.
  property double loadedAt: 0
  function open() {
    root.controller.show(); search.text = ""; cursor = 0; idleCheck.running = true
    if (hostWidget && hostWidget.vaultLocked) lockedNow()
    else if (!entries.length || Date.now() - loadedAt > 300000) refresh()
  }
  function openFromHotkey() { open() }
  function close() { root.controller.hide() }
  function toggle() { root.opened ? close() : open() }
  property int lockGen: 0   // bumped on lock; a list load from before it is dropped
  function refresh() { loader.running = false; loader.running = true }
  function host(e) { return ((e && e.url) || "").replace(/^https?:\/\//, "").replace(/^www\./, "").split("/")[0] }
  function name(e) { return (e && (e.title || host(e))) || "untitled" }
  function current() { return filtered[Math.max(0, Math.min(cursor, filtered.length - 1))] || null }
  function copy(field) {
    var e = current(); if (!e) return
    if (copier.running) { showToast("Still copying…"); return }
    if (field === "login" && !e.login && e.email) field = "email"
    copier.field = field; copier.command = [binDir + "dashlane-copy", "--quiet", e.id, field]; copier.running = true; showToast("Copying…")
  }
  function openApp() { close(); if (bar) bar.run(shq(binDir + "dashlane-app")) }
  function finishSetup() { close(); if (bar) bar.run("omarchy-launch-floating-terminal-with-presentation " + shq(pluginDir + "install.sh")) }
  readonly property bool setupDone: dcliCheck.exitCode === 0
  // Without hypridle the vault never locks with the screen; `omarchy plugin update` does not install it.
  Process { id: idleCheck; property int exitCode: 0; command: ["sh", "-c", "command -v hypridle"]; running: true; onExited: function (c) { exitCode = c } }
  Process { id: dcliCheck; property int exitCode: 0; command: ["sh", "-c", "command -v dcli || test -x \"$HOME/.local/bin/dcli\""]; running: true; onExited: function (c) { exitCode = c } }
  function showToast(m) { toast = m; toastTimer.restart() }

  // The master password goes to dashlane-unlock once, over stdin.
  readonly property bool needsUnlock: locked && setupDone
  property string unlockError: ""
  property string pendingPassword: ""
  onNeedsUnlockChanged: if (needsUnlock && opened) pw.forceActiveFocus(); else if (!needsUnlock && opened) search.forceActiveFocus()
  // Paste never reads the clipboard inside the shared shell: Qt's native paste reads the whole
  // selection synchronously. Paste keys and middle-click (the field's context menu is off) go to a
  // helper that reads at most maximumLength bytes within 2s instead.
  // A paste belongs to the opening and the field state (text, cursor, selection) it was asked in:
  // closing the popup, editing the field or changing its selection before the read returns drops it.
  property int pasteGen: 0
  onOpenedChanged: pasteGen++
  Process { id: paster; property var target: null; property string got: ""; property int gen: -1; property string stateAt: ""
    stdout: StdioCollector { onStreamFinished: paster.got = text }   // fires before onExited
    onExited: function (code) {
      var f = paster.target, t = paster.got.split(/\r?\n/)[0], at = paster.stateAt
      paster.target = null; paster.got = ""; paster.stateAt = ""   // stateAt holds the field's text: the master password, for pw
      // 0, or 141 when head stopped reading at the cap; a timeout or failed read leaves the field as it was
      if (code !== 0 || !t || !f || !f.visible || !f.enabled || !f.activeFocus) return
      if (paster.gen !== root.pasteGen || root.fieldState(f) !== at) return
      if (f.selectedText) f.remove(f.selectionStart, f.selectionEnd)
      f.insert(f.cursorPosition, t.slice(0, Math.max(0, f.maximumLength - f.text.length))) } }
  function fieldState(f) { return JSON.stringify([f.text, f.cursorPosition, f.selectionStart, f.selectionEnd]) }   // text, cursor and selection
  function paste(field, primary) {
    if (paster.running) return
    paster.target = field; paster.gen = root.pasteGen; paster.stateAt = root.fieldState(field)
    paster.command = ["bash", "-c", 'timeout -k 1 2 wl-paste -n ' + (primary ? "-p " : "") + '-t text 2>/dev/null | head -c "$1"; s=${PIPESTATUS[0]}; [ "$s" = 0 ] || [ "$s" = 141 ]', "bash", String(field.maximumLength)]
    paster.running = true
  }
  function unlock(p) { if (!p || unlocker.running) return; unlockError = ""; pendingPassword = p; unlocker.running = true }
  Process { id: unlocker; command: [root.binDir + "dashlane-unlock"]; stdinEnabled: true
    onStarted: { write(root.pendingPassword); root.pendingPassword = ""; stdinEnabled = false }
    onExited: function (code) { stdinEnabled = true
      if (code === 0) { root.unlockError = ""; if (root.hostWidget) root.hostWidget.vaultLocked = false; root.refresh() }
      else root.unlockError = code === 4 ? "Locked again meanwhile — try again" : code === 5 ? "Couldn't confirm the screen is unlocked" : "Wrong password" } }

  Process { id: loader; property int gen: 0; command: [root.binDir + "dashlane-list"]
    onStarted: gen = root.lockGen   // per process: a replacement starts only after the old one exits
    stdout: StdioCollector { onStreamFinished: { if (loader.gen !== root.lockGen) return; try { var arr = JSON.parse(text); if (!Array.isArray(arr)) throw new Error("not an array")
      root.entries = arr.filter(function (e) { return e && typeof e === "object" && typeof e.id === "string" }).slice(0, 5000).sort(function (a, b) { return root.name(a).toLowerCase() < root.name(b).toLowerCase() ? -1 : 1 }); root.loadedAt = Date.now() } catch (e) {} } }
    onExited: function (code) { if (loader.gen !== root.lockGen) return; root.locked = code !== 0; if (code !== 0) root.entries = [] } }
  Process { id: copier; property string field; stdout: StdioCollector {}
    onExited: function (code) { if (code === 0) { root.showToast("Copied " + copier.field); closeTimer.restart() } else if (code === 3) root.lockedNow(); else root.showToast("Copy failed") } }
  function lockedNow() { root.lockGen++; root.locked = true; root.entries = []; root.loadedAt = 0 }
  // Prefetch on unlock so the next open is instant.
  Connections { target: root.hostWidget; function onVaultLockedChanged() { if (root.hostWidget.vaultLocked) root.lockedNow(); else root.refresh() } }
  Timer { id: toastTimer; interval: 1200; onTriggered: root.toast = "" }
  Timer { id: closeTimer; interval: Math.max(0, root.setting("closeDelay", 600)); onTriggered: root.close() }

  IpcHandler { target: "tobeytg.dashlane"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() } }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    focusTarget: root.needsUnlock ? pw : search
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      TextField {
        id: pw
        maximumLength: 1024
        visible: root.needsUnlock
        width: parent.width
        password: true
        enabled: !unlocker.running
        placeholderText: unlocker.running ? "Unlocking…" : "Master password"
        foreground: root.fg
        font.family: root.fontFamily
        QQC.ContextMenu.menu: null   // Qt 6.9+ field menu: its Paste would bypass the bounded helper
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.MiddleButton; onPressed: { parent.forceActiveFocus(); root.paste(parent, true) } }
        Keys.onPressed: function (ev) {
          ev.accepted = true
          if (ev.matches(StandardKey.Paste)) root.paste(pw, false)
          else if (ev.key === Qt.Key_Escape) root.close()
          else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
            if (ev.modifiers & Qt.ControlModifier) root.openApp(); else { root.unlock(text); text = "" } }
          else ev.accepted = false
        }
      }

      TextField {
        id: search
        maximumLength: 256
        visible: !root.needsUnlock
        width: parent.width
        placeholderText: loader.running && !root.entries.length ? "Loading…" : "Search"
        enabled: !root.locked
        foreground: root.fg
        font.family: root.fontFamily
        onTextChanged: root.cursor = 0
        QQC.ContextMenu.menu: null   // Qt 6.9+ field menu: its Paste would bypass the bounded helper
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.MiddleButton; onPressed: { parent.forceActiveFocus(); root.paste(parent, true) } }
        Keys.onPressed: function (ev) {
          var ctrl = ev.modifiers & Qt.ControlModifier
          ev.accepted = true
          if (ev.matches(StandardKey.Paste)) root.paste(search, false)
          else if (ev.key === Qt.Key_Escape) root.close()
          else if (ev.key === Qt.Key_Down) root.cursor = Math.min(root.cursor + 1, root.filtered.length - 1)
          else if (ev.key === Qt.Key_Up) root.cursor = Math.max(root.cursor - 1, 0)
          else if (ctrl && (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)) root.openApp()   // before the plain ⏎ branch
          else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { if (root.locked) root.openApp(); else root.copy("password") }
          else if (ctrl && ev.key === Qt.Key_L) root.copy("login")
          else if (ctrl && ev.key === Qt.Key_O) root.copy("otp")
          else ev.accepted = false
        }
      }

      Text { visible: root.setupDone && idleCheck.exitCode !== 0; width: parent.width; wrapMode: Text.Wrap; color: Commons.Color.urgent; font.family: root.fontFamily; font.pixelSize: Style.font.caption
        text: "Vault won't lock with the screen. Install hypridle: sudo pacman -S hypridle" }
      Text { visible: !!root.unlockError; text: root.unlockError; color: Commons.Color.urgent; font.family: root.fontFamily; font.pixelSize: Style.font.caption }
      Button { visible: root.locked && !root.setupDone; text: "Finish setup"; onClicked: root.finishSetup() }

      Repeater {
        model: root.filtered
        Rectangle {
          required property var modelData
          required property int index
          width: column.width; height: Style.space(40); radius: Style.space(8)
          color: index === root.cursor ? Style.selectedFillFor(root.fg, Commons.Color.accent) : (rowHover.hovered ? Style.hoverFillFor(root.fg, Commons.Color.accent) : "transparent")
          HoverHandler { id: rowHover; onHoveredChanged: if (hovered) root.cursor = index }
          TapHandler { onTapped: { root.cursor = index; root.copy("password") } }
          Row { anchors.fill: parent; anchors.leftMargin: Style.space(10); anchors.rightMargin: Style.space(10); spacing: Style.space(10)
            Text { anchors.verticalCenter: parent.verticalCenter; text: "󰌾"; color: Commons.Color.accent; font.family: root.fontFamily; font.pixelSize: Style.font.caption + 2 }
            Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Style.space(30); spacing: 0
              Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.name(modelData); color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.caption + 2 }
              Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: [modelData.login || modelData.email, root.host(modelData)].filter(Boolean).join(" · "); color: Qt.darker(root.fg, 1.5); font.family: root.fontFamily; font.pixelSize: Style.font.caption } }
          }
        }
      }
      Text { visible: !root.locked && root.filtered.length === 0 && root.entries.length > 0; text: "No matches"; color: Qt.darker(root.fg, 1.5); font.family: root.fontFamily; font.pixelSize: Style.font.caption }

      PanelSeparator { width: parent.width }
      Row { width: parent.width; spacing: Style.space(8)
        Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - openBtn.width - Style.space(8); elide: Text.ElideRight
          text: root.toast || "⏎ password  ^L login  ^O otp  ^⏎ app"; color: root.toast ? Commons.Color.accent : Qt.darker(root.fg, 1.5); font.family: root.fontFamily; font.pixelSize: Style.font.caption }
        Button { id: openBtn; text: "Open app"; onClicked: root.openApp() }
      }
    }
  }
}
