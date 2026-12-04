// Headless check of app/Vault.qml: a late password, note or OTP result never shows under another
// entry or refills a closed/hidden field. test.sh copies Vault.qml beside this file and runs it
// with quickshell (QT_QPA_PLATFORM=offscreen); prints PASS/FAIL lines and "DONE fails=N".
import QtQuick
import Quickshell
ShellRoot {
  property var steps: []
  property var fn: null
  property int fails: 0
  function check(name, cond) { console.log((cond ? "PASS " : "FAIL ") + name); if (!cond) fails++ }
  function e(id) { return Vault.entries.find(function (x) { return x.id === id }) }
  function next() { if (!steps.length) { console.log("DONE fails=" + fails); Qt.quit(); return } var s = steps.shift(); fn = s[1]; t.interval = s[0]; t.restart() }
  Timer { id: t; onTriggered: { root.fn(); root.next() } }
  id: root
  Component.onCompleted: { console.log("vault " + Vault.status)   // instantiate the singleton: it loads the list
    steps = [   // [wait before, step]
      [800, function () {}],
      // a reveal for B while A's is still running: B's value once A's run ends, never A's
      [0, function () { Vault.reveal(e("A")) }],
      [100, function () { Vault.select(e("B"), true); Vault.togglePassword(); check("fetching shown while B waits", Vault.fetching) }],
      [3000, function () { check("B's password shown, not A's", Vault.shownPassword === "password-of-B") }],
      // closing the sidebar drops a late password and a late note
      [0, function () { Vault.closeSidebar(); Vault.reveal(e("A")) }],
      [100, function () { Vault.closeSidebar() }],
      [3000, function () { check("late password does not refill a closed sidebar", Vault.shownPassword === "" && !Vault.fetching) }],
      [0, function () { Vault.select(e("A"), true); Vault.toggleNote() }],
      [100, function () { Vault.closeSidebar() }],
      [3000, function () { check("late note does not refill a closed sidebar", Vault.noteText === "") }],
      // OTP: switching entries mid-fetch shows the new entry's code; hiding drops a late one
      [0, function () { Vault.select(e("A"), true); Vault.toggleOtp() }],
      [100, function () { Vault.select(e("B"), true); Vault.toggleOtp() }],
      [3000, function () { check("OTP shows B's code, not A's", Vault.otpCode === "otp-of-B") }],
      [0, function () { Vault.select(e("A"), true); Vault.toggleOtp() }],
      [100, function () { Vault.toggleOtp() }],
      [3000, function () { check("hidden OTP not refilled", Vault.otpCode === "" && !Vault.otpShown) }],
      // hiding the password must not cancel a note reveal still in flight
      [0, function () { Vault.closeSidebar(); Vault.reveal(e("A")) }],
      [3000, function () { Vault.toggleNote() }],
      [100, function () { Vault.togglePassword() }],
      [3000, function () { check("hiding the password keeps the note reveal", Vault.noteText === "note-of-A" && Vault.shownPassword === "") }],
      // and the reverse: hiding the note must not cancel a password reveal still in flight
      [0, function () { Vault.closeSidebar(); Vault.select(e("A"), true); Vault.toggleNote() }],
      [3000, function () { Vault.togglePassword() }],
      [100, function () { Vault.toggleNote() }],
      [3000, function () { check("hiding the note keeps the password reveal", Vault.shownPassword === "password-of-A" && Vault.noteText === "") }],
      // show, hide, show OTP before the first fetch ends: the code still arrives
      [0, function () { Vault.closeSidebar(); Vault.select(e("A"), true); Vault.toggleOtp() }],
      [100, function () { Vault.toggleOtp() }],
      [100, function () { Vault.toggleOtp() }],
      [4000, function () { check("OTP shown after show/hide/show", Vault.otpShown && Vault.otpCode === "otp-of-A") }],
      // B's password and note both queued behind A's slow fetch: both appear
      [0, function () { Vault.closeSidebar(); Vault.reveal(e("A")) }],
      [100, function () { Vault.select(e("B"), true); Vault.togglePassword(); Vault.toggleNote() }],
      [3000, function () { check("queued password and note both shown", Vault.shownPassword === "password-of-B" && Vault.noteText === "note-of-B") }],
      // password and OTP restarts that land together both survive
      [0, function () { Vault.closeSidebar(); Vault.reveal(e("A")); Vault.toggleOtp() }],
      [100, function () { Vault.select(e("B"), true); Vault.togglePassword(); Vault.toggleOtp() }],
      [3000, function () { check("queued password and OTP both shown", Vault.shownPassword === "password-of-B" && Vault.otpCode === "otp-of-B") }],
      // a queued reveal is dropped when the selection moves on before it starts
      [0, function () { Vault.closeSidebar(); Vault.reveal(e("A")) }],
      [100, function () { Vault.select(e("B"), true); Vault.togglePassword() }],
      [100, function () { Vault.select(e("A"), true) }],
      [3000, function () { check("queued reveal dropped after selection change", Vault.shownPassword === "" && !Vault.fetching) }],
      // locking drops a late result
      [0, function () { Vault.select(e("A"), true); Vault.togglePassword() }],
      [100, function () { Vault.lockedNow() }],
      [3000, function () { check("late password dropped after lock", Vault.shownPassword === "") }],
      // and a plain reveal still works
      [0, function () { Vault.reload() }],
      [800, function () { Vault.reveal(e("B")) }],
      [800, function () { check("plain reveal", Vault.shownPassword === "password-of-B") }],
    ]
    next() }
}
