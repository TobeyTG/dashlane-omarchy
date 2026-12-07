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
      else root.unlockError = code === 4 ? "Locked again meanwhile — try again" : code === 5 ? "Couldn't confirm the screen is unlocked" : "Wrong password" } }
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
  // One request counter per field. A clear (entry change, close, lock) bumps all three, hiding a
  // field bumps only its own: a fetch still in flight for an older request is dropped instead of
  // refilling the sidebar or landing under another entry, and never cancels another field's reveal.
  property var req: ({ password: 0, note: 0, otp: 0 })
  function bump(which) {
    var r = Object.assign({}, root.req); r[which]++; root.req = r
    var p = which === "otp" ? otpFetcher : fielder; p.pending = p.pending.filter(function (w) { return w !== which })
  }
  function clearSecrets() { root.bump("password"); root.bump("note"); root.bump("otp"); root.shownPassword = ""; root.otpCode = ""; root.otpShown = false; root.noteText = ""; pwTimer.stop(); noteTimer.stop() }
  function closeSidebar() { root.sidebarOpen = false; root.clearSecrets() }

  // Two processes so a slow/looping OTP refresh can never block a password/note reveal.
  // Each run prints "<request> <field> <entry id>" before the value, so a result is matched to the
  // request, field and entry that started it even if it arrives late (Process.running turns true only once the
  // child has started, so the running check alone can't rule out a second start in the same tick).
  // A request made while another run is going waits in its process's `pending` queue (one slot per
  // field) and starts from onExited itself: no deferred call, so no gap in which the selection could
  // change, and entry changes, closes and locks empty the queue (bump).
  Process { id: fielder; property int runReq: -1; property string runWhich: ""; property var pending: []
    stdout: StdioCollector { onStreamFinished: {
      var r = root.splitReq(text)
      if (r.req !== root.req[r.which] || !root.sidebarOpen || !root.selected || r.id !== root.selected.id) return   // stale request: drop it
      if (r.which === "password") { root.shownPassword = r.value; pwTimer.restart() }
      else if (r.which === "note") { root.noteText = r.value; noteTimer.restart() }
    } }
    onExited: root.startPending(fielder) }
  Process { id: otpFetcher; property int runReq: -1; property string runWhich: ""; property var pending: []
    stdout: StdioCollector { onStreamFinished: {
      var r = root.splitReq(text)
      if (r.which !== "otp" || r.req !== root.req.otp || !root.otpShown || !root.sidebarOpen || !root.selected || r.id !== root.selected.id) return   // stale request: drop it
      root.otpCode = r.value } }
    onExited: root.startPending(otpFetcher) }
  function splitReq(t) {
    var nl = t.indexOf("\n"), tag = nl < 0 ? [] : t.slice(0, nl).split(" ")   // Dashlane ids are GUIDs; one with a space fails closed (nothing shown)
    return tag.length !== 3 ? { req: -1, which: "", id: "", value: "" } : { req: Number(tag[0]), which: tag[1], id: tag[2], value: t.slice(nl + 1).replace(/\n$/, "") }
  }
  function startPending(proc) { if (!proc.pending.length) return; var w = proc.pending[0]; proc.pending = proc.pending.slice(1); root.fetch(w) }
  function fetch(which) {
    if (!root.selected) return
    var proc = which === "otp" ? otpFetcher : fielder, req = root.req[which]
    if (proc.running) {   // this very request: let it finish; anything else waits its turn
      if ((proc.runWhich !== which || proc.runReq !== req) && proc.pending.indexOf(which) < 0) proc.pending = proc.pending.concat([which])
      return
    }
    proc.runReq = req; proc.runWhich = which
    proc.command = ["sh", "-c", 'printf "%s %s %s\\n" "$1" "$3" "$2"; exec dashlane-field "$2" "$3"', "sh", String(req), root.selected.id, which]
    proc.running = true
  }
  readonly property bool fetching: (fielder.running && fielder.runReq === root.req[fielder.runWhich]) || fielder.pending.length > 0
  function togglePassword() {
    if (root.shownPassword) { root.bump("password"); root.shownPassword = ""; pwTimer.stop() }
    else root.fetch("password")
  }
  function toggleNote() { if (root.noteText) { root.bump("note"); root.noteText = "" } else root.fetch("note") }
  Timer { id: noteTimer; interval: 60000; onTriggered: root.noteText = "" }   // notes are read, not glanced at: 60s
  function toggleOtp() { if (root.otpShown) { root.bump("otp"); root.otpShown = false; root.otpCode = "" } else { root.otpShown = true; root.fetch("otp") } }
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
