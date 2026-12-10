#!/usr/bin/env bash
# Self-check: menu generation from a fixture, idempotent re-run, no secrets leaked,
# metadata filter strips secrets, copy never puts the secret in argv.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/bin:$PWD/test/fake:$PATH"
export DASHLANE_SHELL_JSON=/dev/null   # never read the dev machine's own shell.json
unset HYPRLAND_INSTANCE_SIGNATURE         # the lock watcher keys its session mark on it
tmp=$(mktemp); printf '{\n  "personal": {"icon":"","label":"Personal"}\n}\n' > "$tmp"
DASHLANE_MENU_FILE=$tmp dashlane-menu-sync test/vault.json >/dev/null
DASHLANE_MENU_FILE=$tmp dashlane-menu-sync test/vault.json >/dev/null   # idempotent
[[ $(grep -c '>>> dashlane' "$tmp") == 1 ]]
grep -q '"personal"' "$tmp"                                   # existing entries preserved
[[ $(grep -c '"passwords\.[0-9]*":' "$tmp") == 3 ]]
[[ $(grep -c 'Copy OTP' "$tmp") == 1 ]]                       # only GitHub has otp
if grep -qE '"(aaa|bbb|ccc)"|x-secret|JBSWY3DP' "$tmp"; then echo "FAIL: secret in menu"; exit 1; fi
# Parse exactly like Omarchy does (MenuModel.js stripJsonc: drop // lines, drop trailing commas)
perl -0pe 's/^\s*\/\/[^\n]*(\n|$)//gm; s/,(\s*[}\]])/$1/g' "$tmp" | jq . >/dev/null
# ...both when user entries follow the block (above) and on a fresh file where "}" follows it directly
fresh=$(mktemp); printf '{\n}\n' > "$fresh"; DASHLANE_MENU_FILE=$fresh dashlane-menu-sync test/vault.json >/dev/null
perl -0pe 's/^\s*\/\/[^\n]*(\n|$)//gm; s/,(\s*[}\]])/$1/g' "$fresh" | jq . >/dev/null || { echo "FAIL: fresh menu does not parse like Omarchy"; exit 1; }; rm "$fresh"
# menu=false in shell.json: the submenu is removed, user entries stay, dcli is never called
off=$(mktemp); echo '{"bar":{"left":[{"id":"tobeytg.dashlane","menu":false}]}}' > "$off"
DASHLANE_SHELL_JSON=$off DASHLANE_MENU_FILE=$tmp DCLI_LOCKED=1 dashlane-menu-sync >/dev/null
! grep -q 'dashlane' "$tmp" || { echo "FAIL: menu=false left the Passwords submenu"; exit 1; }
grep -q '"personal"' "$tmp" || { echo "FAIL: menu=false dropped user entries"; exit 1; }
rm "$off"
rm "$tmp"; echo "menu-sync ok"

# malformed ids never reach a shell action string
bad=$(mktemp); jq '. + [{"id":"x; rm -rf ~","title":"Evil","url":"https://evil.example","password":"p"}]' test/vault.json > "$bad"
tmp2=$(mktemp); printf '{\n}\n' > "$tmp2"
DASHLANE_MENU_FILE=$tmp2 dashlane-menu-sync "$bad" 2>"$tmp2.err" >/dev/null
grep -q "unexpected ids" "$tmp2.err" || { echo "FAIL: malformed id not reported"; exit 1; }
grep -q "rm -rf" "$tmp2" && { echo "FAIL: malformed id reached the menu"; exit 1; }
[[ $(grep -c '"passwords\.[0-9]*":' "$tmp2") == 3 ]] || { echo "FAIL: good entries dropped with the bad one"; exit 1; }
rm -f "$bad" "$tmp2" "$tmp2.err"; echo "malformed ids filtered ok"

# titles reach the menu's shell actions quoted: a hostile title stays one literal argument
evil=$(mktemp); jq --arg t "a'b \$(touch /tmp/pwned) \"c" '[.[0] | .title = $t]' test/vault.json > "$evil"
tmp3=$(mktemp); printf '{\n}\n' > "$tmp3"; DASHLANE_MENU_FILE=$tmp3 dashlane-menu-sync "$evil" >/dev/null
action=$(grep '\.pw"' "$tmp3" | sed -E 's/,$//; s/^ *"[^"]*": //' | jq -r .action)
eval "set -- $action"; [[ $4 == "$(jq -r '.[0].title' "$evil")" ]] || { echo "FAIL: title not quoted in menu action"; exit 1; }
rm -f "$evil" "$tmp3"; echo "menu titles quoted ok"

# dashlane-lock-watch: a session lock (via hypridle's on_lock_cmd) locks the vault and flips the icon at once
# shellcheck disable=SC2030  # each block sets its own env in a subshell on purpose
(
  d=$(mktemp -d); export XDG_RUNTIME_DIR=$d FAKE_LOCKED=$d/state FAKE_VAULT=$d/vault DCLI_LOG=$d/dcli.log DASHLANE_STATE_POLL=60
  echo false > "$FAKE_LOCKED"; : > "$DCLI_LOG"; : > "$d/dashlane-session-none"   # not a new session
  PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!
  trap 'kill $w 2>/dev/null || true; rm -rf "$d"' EXIT
  sleep 1.5; ! grep -q '^lock$' "$DCLI_LOG" || { echo "FAIL: vault locked while screen unlocked"; exit 1; }
  [[ $(cat "$d/out") == unlocked ]] || { echo "FAIL: bar icon not told the vault is unlocked"; exit 1; }
  [[ $(cat "$d/dashlane-vault-state") == unlocked ]] || { echo "FAIL: app state file not written"; exit 1; }
  echo true > "$FAKE_LOCKED"; sleep 2.5
  [[ $(grep -c '^lock$' "$DCLI_LOG") == 1 ]] || { echo "FAIL: session lock did not lock the vault"; exit 1; }
  [[ $(tail -1 "$d/out") == locked ]] || { echo "FAIL: icon not told at once that the vault locked"; exit 1; }
  kill $w; wait $w 2>/dev/null || true; sleep 0.3
  ! kill -0 "$(cat "$d/fake-hypridle.pid")" 2>/dev/null || { echo "FAIL: hypridle left running after the watcher stopped"; exit 1; }
  [[ ! -e $d/dashlane-vault-state ]] || { echo "FAIL: stale state file left after the watcher stopped"; exit 1; }
)
echo "lock watcher ok"

# a new session (boot, login) starts with the vault locked; a shell restart in the same session doesn't relock
# shellcheck disable=SC2030,SC2031
(
  d=$(mktemp -d); export XDG_RUNTIME_DIR=$d FAKE_LOCKED=$d/state FAKE_VAULT=$d/vault DCLI_LOG=$d/dcli.log DASHLANE_STATE_POLL=60
  echo false > "$FAKE_LOCKED"; : > "$DCLI_LOG"
  trap 'kill $w 2>/dev/null || true; rm -rf "$d"' EXIT
  for _ in 1 2; do PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true; done
  [[ $(grep -c '^lock$' "$DCLI_LOG") == 1 ]] || { echo "FAIL: new session not locked exactly once"; exit 1; }
  HYPRLAND_INSTANCE_SIGNATURE=next PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true
  [[ $(grep -c '^lock$' "$DCLI_LOG") == 2 ]] || { echo "FAIL: new Hyprland session (runtime dir kept) not locked"; exit 1; }
  FAKE_LOCK_FAIL=1 HYPRLAND_INSTANCE_SIGNATURE=failing PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true
  [[ ! -e $d/dashlane-session-failing ]] || { echo "FAIL: session marked done although the lock failed"; exit 1; }
  echo locked > "$d/dashlane-vault-state"   # stale, from a watcher killed hard; now dcli status fails too
  FAKE_LOCK_FAIL=1 FAKE_STATUS_FAIL=1 HYPRLAND_INSTANCE_SIGNATURE=failing PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true
  [[ ! -e $d/dashlane-session-failing ]] || { echo "FAIL: session marked done from a stale state file"; exit 1; }
  # dcli >= 6.2649 prints Title Case ("Locked: Yes" / "Locked: No"): must still mark the session locked and report unlocked
  rm -f "$FAKE_VAULT"
  FAKE_STATUS_TITLE_CASE=1 HYPRLAND_INSTANCE_SIGNATURE=titlecase PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true
  [[ -e $d/dashlane-session-titlecase ]] || { echo "FAIL: Title Case 'Locked: Yes' did not mark the session locked"; exit 1; }
  echo unlocked > "$FAKE_VAULT"
  FAKE_STATUS_TITLE_CASE=1 HYPRLAND_INSTANCE_SIGNATURE=titlecase PATH="$PWD/test/fake/lockwatch:$PATH" dashlane-lock-watch > "$d/out" & w=$!; sleep 1.5; kill $w; wait $w 2>/dev/null || true
  [[ $(tail -1 "$d/out") == unlocked ]] || { echo "FAIL: Title Case 'Locked: No' not reported as unlocked"; exit 1; }
)
echo "session start lock ok"

# a failed vault lock is reported (stderr, critical notification, exit code), unless the startup retry asks for quiet
# shellcheck disable=SC2030,SC2031  # each block sets its own env in a subshell on purpose
(
  log=$(mktemp); vault=$(mktemp); export NOTIFY_LOG=$log FAKE_VAULT=$vault FAKE_LOCK_FAIL=1 PATH="$PWD/test/fake/lockwatch:$PATH"
  dashlane-lock --vault-only 2>/dev/null && { echo "FAIL: failed lock exited 0"; exit 1; }
  grep -q 'Could not lock' "$log" || { echo "FAIL: failed lock not notified"; exit 1; }
  : > "$log"; DASHLANE_LOCK_QUIET=1 dashlane-lock --vault-only 2>/dev/null || true
  [[ ! -s $log ]] || { echo "FAIL: quiet lock still notified"; exit 1; }
  rm -f "$FAKE_VAULT"; unset FAKE_LOCK_FAIL FAKE_VAULT; DCLI_LOCKED=1 dashlane-lock --vault-only 2>/dev/null || { echo "FAIL: already-locked vault reported as a failed lock"; exit 1; }
  [[ ! -s $log ]] || { echo "FAIL: already-locked vault notified"; exit 1; }
  DCLI_LOCKED=1 FAKE_STATUS_TITLE_CASE=1 dashlane-lock --vault-only 2>/dev/null || { echo "FAIL: Title Case already-locked vault reported as a failed lock"; exit 1; }
  [[ ! -s $log ]] || { echo "FAIL: Title Case already-locked vault notified"; exit 1; }
  rm -f "$log"
)
echo "failed lock reported"

# icon templates use only Omarchy's icon colour roles (an unknown {{ key }} renders as nothing)
bad=$(grep -ohE '\{\{ [a-z_]+ \}\}' assets/icons/*/*.svg.tpl | grep -vE '\{\{ icon_(main|main_end|shadow|paper|edge|body|mark|ink) \}\}' || true)
[[ -z $bad ]] || { echo "FAIL: unknown icon colour roles: $bad"; exit 1; }
echo "icon templates ok"

# locked vault: every entry point must fail cleanly, never hang, never fall through
DCLI_LOCKED=1 timeout 5 dashlane-list >/dev/null 2>&1 && { echo "FAIL: list succeeded while locked"; exit 1; }
DCLI_LOCKED=1 timeout 5 dashlane-field aaa password >/dev/null 2>&1 && { echo "FAIL: field succeeded while locked"; exit 1; }
DCLI_LOCKED=1 timeout 5 dashlane-menu-sync >/dev/null 2>&1 && { echo "FAIL: menu-sync succeeded while locked"; exit 1; }
echo "locked-vault paths fail cleanly"

# dashlane-unlock: master password from stdin unlocks; wrong/empty fails; never in dcli's argv
# shellcheck disable=SC2031
(
  log=$(mktemp); export DCLI_LOCKED=1 DCLI_LOG=$log
  printf 'right-pw' | dashlane-unlock || { echo "FAIL: right password did not unlock"; exit 1; }
  printf 'right-pw\n' | dashlane-unlock || { echo "FAIL: password with newline did not unlock"; exit 1; }
  printf 'wrong' | dashlane-unlock && { echo "FAIL: wrong password unlocked"; exit 1; }
  dashlane-unlock </dev/null && { echo "FAIL: empty password unlocked"; exit 1; }
  # never while the screen is locked, even with no lock run since it was asked for: exit 4, dcli never asked
  : > "$log"; rc=0; printf 'right-pw' | FAKE_SCREEN_LOCKED=true dashlane-unlock || rc=$?
  if [[ $rc != 4 ]] || grep -q '^p ' "$log"; then echo "FAIL: unlocked while the screen was locked (rc $rc)"; exit 1; fi
  # ...and not when the shell can't say (down, hung, too old): exit 5
  : > "$log"; rc=0; printf 'right-pw' | FAKE_SCREEN_LOCKED=garbage dashlane-unlock || rc=$?
  if [[ $rc != 5 ]] || grep -q '^p ' "$log"; then echo "FAIL: unlocked without a confirmed unlocked screen (rc $rc)"; exit 1; fi
  # unlock and lock take turns. The fake dcli parks the held call until the test releases it.
  marked() { for _ in $(seq 1 100); do [[ -e $1 ]] && return; sleep 0.05; done; echo "FAIL: fake dcli never reached $1"; exit 1; }
  # a lock while an unlock runs waits for it, then locks: the vault ends locked
  rt=$(mktemp -d); : > "$log"; rc=0
  printf 'right-pw' | XDG_RUNTIME_DIR=$rt FAKE_MARK=$rt/mark FAKE_HOLD=p dashlane-unlock & u=$!
  marked "$rt/mark"; (PATH="$PWD/test/fake/lockwatch:$PATH" XDG_RUNTIME_DIR=$rt dashlane-lock --vault-only 2>/dev/null) & l=$!
  sleep 0.5; ! grep -q '^lock$' "$log" || { echo "FAIL: lock ran while an unlock was in flight"; exit 1; }   # a chance to go wrong
  touch "$rt/mark.go"; wait $u || rc=$?; wait $l
  [[ $rc == 0 && $(grep -v '^status' "$log" | tail -1) == lock ]] || { echo "FAIL: vault not locked after an unlock in flight (rc $rc)"; exit 1; }
  # an unlock asked for while a lock runs never unlocks: exit 4
  rm -f "$rt/mark" "$rt/mark.go"; : > "$log"; rc=0
  (PATH="$PWD/test/fake/lockwatch:$PATH" XDG_RUNTIME_DIR=$rt FAKE_MARK=$rt/mark FAKE_HOLD=lock dashlane-lock --vault-only 2>/dev/null) & l=$!
  marked "$rt/mark"; (printf 'right-pw' | XDG_RUNTIME_DIR=$rt dashlane-unlock) & u=$!
  sleep 0.5; touch "$rt/mark.go"; wait $u || rc=$?; wait $l
  if [[ $rc != 4 ]] || grep -q '^p ' "$log"; then echo "FAIL: unlock asked for during a lock unlocked (rc $rc)"; exit 1; fi
  # a second unlock queued behind a running one, then a lock: whatever the turn order, the lock goes last
  rm -f "$rt/mark" "$rt/mark.go"; : > "$log"
  printf 'right-pw' | XDG_RUNTIME_DIR=$rt FAKE_MARK=$rt/mark FAKE_HOLD=p dashlane-unlock & u=$!
  marked "$rt/mark"; (printf 'right-pw' | XDG_RUNTIME_DIR=$rt dashlane-unlock) & u2=$!
  (PATH="$PWD/test/fake/lockwatch:$PATH" XDG_RUNTIME_DIR=$rt dashlane-lock --vault-only 2>/dev/null) & l=$!
  sleep 0.5; touch "$rt/mark.go"; wait $u $u2 $l || true
  [[ $(grep -v '^status' "$log" | tail -1) == lock ]] || { echo "FAIL: a queued unlock ran after the lock"; exit 1; }
  rm -rf "${rt:?}"
  ! grep -q 'right-pw' "$log" || { echo "FAIL: master password in dcli argv"; exit 1; }
  rm -f "$log"
)
echo "unlock ok"

# dashlane-list (via fake dcli) must not expose password/otpSecret
out=$(dashlane-list)
if grep -qE 'password|otpSecret|JBSWY3DP' <<<"$out"; then echo "FAIL: secret in list"; exit 1; fi
[[ $(jq -r '.[0].hasOtp' <<<"$out") == true ]]
echo "list strips secrets ok"

# dashlane-list bounds the trust boundary: schema, entry count, field length
DASHLANE_JSON=<(echo '{"not":"an array"}') dashlane-list >/dev/null 2>&1 && { echo "FAIL: non-array accepted"; exit 1; }
[[ $(DASHLANE_MAX_ITEMS=1 DASHLANE_JSON=test/vault.json dashlane-list | jq length) == 1 ]] || { echo "FAIL: entry cap not enforced"; exit 1; }
big=$(mktemp); jq --arg t "$(printf 'x%.0s' $(seq 1 900))" 'map(.title = $t)' test/vault.json > "$big"
[[ $(DASHLANE_MAX_FIELD=64 DASHLANE_JSON=$big dashlane-list | jq -r '.[0].title|length') == 64 ]] || { echo "FAIL: field length not clamped"; exit 1; }
DASHLANE_MAX_BYTES=10 DASHLANE_JSON=$big dashlane-list >/dev/null 2>&1 && { echo "FAIL: byte cap not enforced"; exit 1; }
rm -f "$big"; echo "list bounds vault data ok"

# install.sh link(): replaces our own / identical files, refuses anything else
(
  eval "$(sed -n '/^link() {/,/^}/p' install.sh)"
  d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
  echo ours > "$d/src"; echo ours > "$d/clone"; echo theirs > "$d/other"
  ln -s "$d/clone" "$d/a"                                              # identical, other clone → replaced
  ( link "$d/src" "$d/a" ) 2>/dev/null && [[ $(readlink "$d/a") == "$d/src" ]] || { echo "FAIL: identical link not replaced"; exit 1; }
  ln -s "$d/other" "$d/b"
  ( link "$d/src" "$d/b" ) 2>/dev/null && { echo "FAIL: foreign link replaced"; exit 1; }
  [[ $(readlink "$d/b") == "$d/other" ]] || { echo "FAIL: foreign link touched"; exit 1; }
  mkdir "$d/dir"; ln -s "$d/other" "$d/c"
  ( link "$d/dir" "$d/c" ) 2>/dev/null && { echo "FAIL: dir src replaced foreign link"; exit 1; }
  mkfifo "$d/fifo"
  rc=0; timeout 5 bash -c "$(declare -f link); link '$d/src' '$d/fifo'" 2>/dev/null || rc=$?
  [[ $rc == 1 ]] || { echo "FAIL: fifo not refused at once (exit $rc)"; exit 1; }
  [[ -p $d/fifo ]] || { echo "FAIL: fifo touched"; exit 1; }
  true
)
echo "install link() ownership ok"

# dashlane-copy: secret reaches the clipboard, never appears in any process argv
if [[ -z ${WAYLAND_DISPLAY:-} && -n ${CI:-} ]]; then echo "FAIL: CI has no Wayland display — clipboard/argv tests would be skipped"; exit 1; fi
[[ -n ${WAYLAND_DISPLAY:-} ]] || echo "SKIPPED clipboard/argv tests (no WAYLAND_DISPLAY)"
if [[ -n ${WAYLAND_DISPLAY:-} ]]; then
  # locked: copy exits 3 at once (the UI then shows its password field), no terminal, clipboard untouched
  wl-copy --clear; start=$SECONDS; rc=0
  DCLI_LOCKED=1 timeout 60 dashlane-copy --quiet aaa password >/dev/null 2>&1 || rc=$?
  [[ $rc == 3 ]] || { echo "FAIL: locked copy exited $rc, not 3"; exit 1; }
  (( SECONDS - start < 10 )) || { echo "FAIL: locked copy took too long"; exit 1; }
  # not "empty": on a live desktop a clipboard manager may restore an older entry after --clear
  [[ "$(wl-paste -n 2>/dev/null || true)" != *x-secret* ]] || { echo "FAIL: locked copy put a secret on the clipboard"; exit 1; }
  echo "locked copy exits 3, clipboard untouched"
  dashlane-copy aaa password >/dev/null 2>&1 &
  sleep 0.5
  anc=""; a=$$; while [[ $a -gt 1 ]]; do anc+="$a "; a=$(awk '{print $4}' "/proc/$a/stat"); done   # skip our own shell ancestry
  leak=$(pgrep -f 'x-secret-aaa' | grep -vxF -e "${anc// /$'\n'}" || true)
  if [[ -n $leak ]]; then echo "FAIL: secret in argv of pid(s) $leak"; exit 1; fi
  wait; clip_is() { for _ in $(seq 1 20); do [[ "$(wl-paste -n 2>/dev/null)" == "$1" ]] && return; sleep 0.1; done; return 1; }   # wl-copy forks; give its server a moment
  clip_is x-secret-aaa || { echo "FAIL: clipboard"; exit 1; }
  echo "copy ok (secret only in clipboard, not in argv)"
  # a lock while the copy fetches: nothing reaches the clipboard, exit 3
  rt=$(mktemp -d); wl-copy --clear; rc=0
  # shellcheck disable=SC2031  # PATH and XDG_RUNTIME_DIR are set per command here on purpose
  ln -s "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" "$rt/"   # wl-copy still reaches the compositor: a publish would show
  # shellcheck disable=SC2031
  (for _ in $(seq 1 100); do [[ -e $rt/mark ]] && break; sleep 0.05; done   # the fake dcli is parked mid-fetch
   PATH="$PWD/test/fake/lockwatch:$PATH" XDG_RUNTIME_DIR=$rt dashlane-lock --vault-only 2>/dev/null; touch "$rt/mark.go") &
  XDG_RUNTIME_DIR=$rt FAKE_MARK=$rt/mark FAKE_HOLD=p dashlane-copy --quiet aaa password >/dev/null 2>&1 || rc=$?; wait
  [[ $rc == 3 ]] || { echo "FAIL: copy in flight exited $rc after a lock, not 3"; exit 1; }
  sleep 0.3; [[ "$(wl-paste -n 2>/dev/null || true)" != *x-secret* ]] || { echo "FAIL: copy in flight published after a lock"; exit 1; }
  # a lock landing right after the publish: the copy withdraws its own value, exit 3
  rt=$(mktemp -d); wl-copy --clear; rc=0
  # shellcheck disable=SC2031
  ln -s "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" "$rt/"
  # shellcheck disable=SC2031
  PATH="$PWD/test/fake/withdraw:$PATH" XDG_RUNTIME_DIR=$rt dashlane-copy --quiet aaa password >/dev/null 2>&1 || rc=$?
  [[ $rc == 3 ]] || { echo "FAIL: copy published before a lock exited $rc, not 3"; exit 1; }
  sleep 0.3; [[ "$(wl-paste -n 2>/dev/null || true)" != *x-secret* ]] || { echo "FAIL: copy not withdrawn after a lock"; exit 1; }
  # ...but a clipboard that can't be read is never cleared (it may hold something newer): the user is told
  : > "$rt/notify"; rc=0
  # shellcheck disable=SC2031
  PATH="$PWD/test/fake/withdraw:$PWD/test/fake/blindpaste:$PATH" XDG_RUNTIME_DIR=$rt NOTIFY_LOG=$rt/notify dashlane-copy --quiet aaa password >/dev/null 2>&1 || rc=$?
  [[ $rc == 3 ]] || { echo "FAIL: blind withdrawal exited $rc, not 3"; exit 1; }
  clip_is x-secret-aaa || { echo "FAIL: an unreadable clipboard was cleared"; exit 1; }
  grep -q 'Could not clear the clipboard' "$rt/notify" || { echo "FAIL: failed withdrawal not reported"; exit 1; }
  wl-copy --clear; rm -rf "${rt:?}"; echo "lock beats in-flight copy"
  printf 'x-secret-stdin' | dashlane-copy --quiet --stdin password >/dev/null 2>&1
  clip_is x-secret-stdin || { echo "FAIL: stdin copy"; exit 1; }
  echo "stdin copy ok"
  # copyNotification: false turns the notification off
  # shellcheck disable=SC2030,SC2031
  (
    log=$(mktemp); cfg=$(mktemp); export NOTIFY_LOG=$log DASHLANE_SHELL_JSON=$cfg
    echo '{"bar":{"center":[{"id":"tobeytg.dashlane","copyNotification":false}]}}' > "$cfg"
    printf 'x' | dashlane-copy --stdin password; [[ ! -s $log ]] || { echo "FAIL: copyNotification false still notified"; exit 1; }
    DASHLANE_SHELL_JSON=/dev/null; printf 'x' | dashlane-copy --stdin password GitHub; grep -q 'Copied password GitHub' "$log" || { echo "FAIL: no notification by default"; exit 1; }
    grep -q -- '-e -- Copied password GitHub' "$log" || { echo "FAIL: copy notification not transient (entry name would land in history)"; exit 1; }
    rm -f "$log" "$cfg"
  )
  echo "copy notification ok"
fi

# app/Vault.qml: late reveal results are bound to their request (headless quickshell; skipped without it)
# shellcheck disable=SC2031  # PATH set in earlier subshells on purpose; this block uses the outer one
if command -v quickshell >/dev/null; then
  vt=$(mktemp -d); cp test/vault-races/shell.qml app/Vault.qml "$vt"/; mkdir -p "$vt/run"; chmod 700 "$vt/run"
  out=$(env -u LD_LIBRARY_PATH QT_QPA_PLATFORM=offscreen XDG_RUNTIME_DIR="$vt/run" PATH="$PWD/test/vault-races/bin:$PATH" \
    timeout 60 quickshell -p "$vt/shell.qml" 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -oE '(PASS|FAIL) .*|DONE fails=[0-9]+')
  rm -r "${vt:?}"
  grep -q '^DONE fails=0$' <<<"$out" || { echo "FAIL: vault reveal races"; grep -v '^PASS' <<<"$out"; exit 1; }
  echo "vault reveal races ok"
else
  echo "vault reveal races skipped (no quickshell)"
fi
