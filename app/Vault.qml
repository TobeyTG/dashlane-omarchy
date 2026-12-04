pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// All vault access. Nothing here talks to dcli directly: the bin/ scripts do, and they
// strip secrets (dashlane-list) or hand over exactly one field on demand (dashlane-field).
// Secrets held here (shownPassword, otpCode, noteText) are fetched only on an explicit user
// action (reveal / copy / show note) and cleared on entry change, sidebar close, or timeout —
// "cleared" = reference dropped; JS strings can't be zeroed.
Singleton {
  id: root

  // ---- list ----
  property var entries: []
  property string query: ""
  property string status: "Loading vault…"
  property bool locked: false
  property bool loggingIn: false
  readonly property var filtered: entries.filter(function (e) { return matches(e, query) })

  // Written by dashlane-lock-watch: known locked → show the password field at once; the probe still runs.
  // Watched for the whole session: a lock while a secret is revealed drops it at once.
  FileView { id: stateFile; path: Quickshell.env("XDG_RUNTIME_DIR") + "/dashlane-vault-state"; blockLoading: true; printErrors: false
    watchChanges: true; onFileChanged: reload()
    onLoaded: if (text().trim() === "locked" && !root.locked) root.lockedNow() }
  Component.onCompleted: { if (stateFile.text().trim() === "locked") { root.locked = true; root.status = "" }; loader.running = true }
  property int lockGen: 0   // bumped on lock; a list load that started before it is dropped
  Process {
    id: loader
    property int gen: 0
    command: ["dashlane-list"]
    onStarted: gen = root.lockGen
    stdout: StdioCollector { onStreamFinished: if (loader.gen === root.lockGen) root.parse(text) }
    onExited: function (code) { if (loader.gen !== root.lockGen) return; root.locked = code !== 0; if (code === 0) root.loggingIn = false; else root.status = "" }
  }
  function parse(t) {
    try {
      var arr = JSON.parse(t)
      if (!Array.isArray(arr)) throw new Error("not an array")   // dashlane-list also bounds size/lengths
      arr = arr.filter(function (e) { return e && typeof e === "object" && typeof e.id === "string" }).slice(0, 5000)
      arr.sort(function (a, b) { return root.name(a).toLowerCase() < root.name(b).toLowerCase() ? -1 : 1 })
      root.entries = arr; root.status = ""
      if (Quickshell.env("DASHLANE_TEST_OPEN") && arr.length) {   // screenshot/test hook: open an entry, reveal or copy
        root.select(arr.find(function (e) { return e.hasOtp }) || arr[0], true)
        if (Quickshell.env("DASHLANE_TEST_OPEN") === "copy") testCopy.start(); else root.togglePassword()
      }
    } catch (e) { root.status = "Could not parse vault output" }
  }
  Timer { id: testCopy; interval: 1500; onTriggered: root.copy(root.selected, "password") }
  function reload() { root.status = "Loading vault…"; root.locked = false; loader.running = false; loader.running = true }

  // Login opens a floating terminal running the official CLI. The launcher detaches, so we
  // poll dcli every 3s while locked until the vault opens.
  Process { id: login; command: ["omarchy-launch-floating-terminal-with-presentation", "dcli sync"]; onStarted: root.loggingIn = true }
  function startLogin() { login.running = true }

  // The master password goes to dashlane-unlock once, over stdin.
  property bool unlocking: unlocker.running
  property string unlockError: ""
  property string pendingPassword: ""
  Process { id: unlocker; command: ["dashlane-unlock"]; stdinEnabled: true
    onStarted: { write(root.pendingPassword); root.pendingPassword = ""; stdinEnabled = false }
    onExited: function (code) { stdinEnabled = true
      if (code === 0) { root.unlockError = ""; root.reload() }
      else root.unlockError = "Wrong password" } }
  function unlock(pw) { if (!pw || unlocker.running) return; root.unlockError = ""; root.pendingPassword = pw; unlocker.running = true }
  // probe: re-run the loader without touching locked/status, so the locked view doesn't flicker
  Timer { running: root.locked && root.loggingIn; interval: 3000; repeat: true; onTriggered: { loader.running = false; loader.running = true } }

  // ---- selection / sidebar ----
  property var selected: null
  property bool sidebarOpen: false
  property string shownPassword: ""
  property string otpCode: ""
  property string noteText: ""
  function select(entry, open) {
    if (root.selected !== entry) { root.selected = entry; root.clearSecrets() }
    if (open && entry) root.sidebarOpen = true
  }
  // Every clear (entry change, close, hide, lock) bumps these: a fetch still in flight for an
  // older request is dropped instead of refilling the sidebar or landing under another entry.
  property int fieldReq: 0
  property int otpReq: 0
  function clearSecrets() { root.fieldReq++; root.otpReq++; root.shownPassword = ""; root.otpCode = ""; root.otpShown = false; root.noteText = ""; pwTimer.stop(); noteTimer.stop() }
  function closeSidebar() { root.sidebarOpen = false; root.clearSecrets() }

  // Two processes so a slow/looping OTP refresh can never block a password/note reveal.
  Process { id: fielder; property string which; property string forId: ""; property int req: -1
    stdout: StdioCollector { onStreamFinished: {
      var t = text.replace(/\n$/, "")
      if (fielder.req !== root.fieldReq || !root.sidebarOpen || !root.selected || fielder.forId !== root.selected.id) return   // stale request: drop it
      if (fielder.which === "password") { root.shownPassword = t; pwTimer.restart() }
      else if (fielder.which === "note") { root.noteText = t; noteTimer.restart() }
    } } }
  Process { id: otpFetcher; property string forId: ""; property int req: -1
    stdout: StdioCollector { onStreamFinished: {
      if (otpFetcher.req !== root.otpReq || !root.otpShown || !root.sidebarOpen || !root.selected || otpFetcher.forId !== root.selected.id) return   // stale request: drop it
      root.otpCode = text.replace(/\n$/, "") } } }
  function fetch(which) {
    if (!root.selected) return
    if (which === "otp") { if (!otpFetcher.running) { otpFetcher.req = root.otpReq; otpFetcher.forId = root.selected.id; otpFetcher.command = ["dashlane-field", root.selected.id, "otp"]; otpFetcher.running = true } return }
    if (fielder.running) return
    fielder.which = which; fielder.forId = root.selected.id; fielder.req = root.fieldReq
    fielder.command = ["dashlane-field", root.selected.id, which]; fielder.running = true
  }
  readonly property bool fetching: fielder.running
  function togglePassword() {
    if (root.shownPassword) { root.fieldReq++; root.shownPassword = ""; pwTimer.stop() }
    else root.fetch("password")
  }
  function toggleNote() { if (root.noteText) { root.fieldReq++; root.noteText = "" } else root.fetch("note") }
  Timer { id: noteTimer; interval: 60000; onTriggered: root.noteText = "" }   // notes are read, not glanced at: 60s
  function toggleOtp() { if (root.otpShown) { root.otpReq++; root.otpShown = false; root.otpCode = "" } else { root.otpShown = true; root.fetch("otp") } }
  property bool otpShown: false
  function reveal(entry) { root.select(entry, true); root.togglePassword() }
  Timer { id: pwTimer; interval: 10000; onTriggered: root.shownPassword = "" }

  // OTP: fetched only after the user reveals it, then refreshed at each 30s boundary while
  // revealed (dcli costs ~0.6s per call). Copy never needs a reveal: dashlane-copy fetches itself.
  property int otpLeft: 30
  Timer { interval: 1000; repeat: true; triggeredOnStart: true
    running: root.sidebarOpen && root.otpShown
    onTriggered: { var left = 30 - (Math.floor(Date.now() / 1000) % 30); if (left > root.otpLeft) root.fetch("otp"); root.otpLeft = left } }

  // ---- actions ----
  signal toast(string message)
  Process { id: copier; property string what; property var entry: ({})
    stdout: StdioCollector {}
    onExited: function (code) { if (code === 3) root.lockedNow(); else root.toast(code === 0 ? "Copied " + copier.what + " · " + root.host(copier.entry) : "Copy failed") } }
  function lockedNow() { root.lockGen++; root.closeSidebar(); root.entries = []; root.locked = true }
  function copy(entry, field) {
    if (!entry) return
    if (copier.running) { root.toast("Still copying…"); return }
    if (field === "login" && !entry.login && entry.email) field = "email"   // skip dcli's failing login lookup
    copier.what = field; copier.entry = entry
    copier.command = ["dashlane-copy", "--quiet", entry.id, field, root.host(entry)]; copier.running = true; root.toast("Copying " + field + "…")
  }
  Process { id: opener }
  function openUrl(entry) {
    if (!entry || !entry.url) return
    opener.command = ["xdg-open", /^https?:\/\//.test(entry.url) ? entry.url : "https://" + entry.url]
    opener.running = true; root.toast("Opened " + root.host(entry))
  }

  // ---- helpers ----
  function host(e) { return ((e && e.url) || "").replace(/^https?:\/\//, "").replace(/^www\./, "").split("/")[0] }
  function name(e) { return (e && (e.title || root.host(e))) || "untitled" }
  function initial(e) { return root.name(e).charAt(0).toUpperCase() }
  function matches(e, q) {
    if (!q) return true
    var hay = [e.title, e.url, e.login, e.email].join(" ").toLowerCase()
    return q.toLowerCase().split(/\s+/).every(function (w) { return hay.indexOf(w) >= 0 })
  }
}
