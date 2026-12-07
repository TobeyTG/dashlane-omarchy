<div align="center" width="150px">
  <img style="width: 150px; height: auto;" src="https://raw.githubusercontent.com/TobeyTG/dashlane-omarchy/master/assets/logo.svg" alt="Logo - Dashlane for Omarchy" />
</div>
<div align="center">
  <h1>Dashlane for Omarchy</h1>
  <p>Your Dashlane vault in the Omarchy bar, menu and a native app — on the official CLI</p>
  <a href="https://github.com/TobeyTG/dashlane-omarchy/releases">
    <img alt="GitHub release" src="https://img.shields.io/github/v/release/tobeytg/dashlane-omarchy?include_prereleases&label=release&logo=github">
  </a>
  <a href="https://github.com/TobeyTG/dashlane-omarchy/actions/workflows/ci.yml">
    <img alt="CI" src="https://github.com/TobeyTG/dashlane-omarchy/actions/workflows/ci.yml/badge.svg">
  </a>
  <a href="LICENSE">
    <img alt="License" src="https://img.shields.io/github/license/tobeytg/dashlane-omarchy">
  </a>
</div>

---

A plugin for [Omarchy](https://omarchy.org) that brings [Dashlane](https://www.dashlane.com/) to Linux outside the browser: a 🔒 in the bar with a quick-copy popup, a native vault app with a details sidebar, and a "Passwords" submenu in the Omarchy menu.

Everything runs on the official [`dcli`](https://github.com/Dashlane/dashlane-cli). No reverse engineering, no custom crypto: the vault is decrypted only by `dcli`.

![screenshot](docs/screenshot.png)

## Requirements
Quickshell (`omarchy-shell`), `jq`, `wl-clipboard`, `libnotify`, `curl` — Omarchy ships these — and `hypridle` (`sudo pacman -S hypridle`), which locks the vault with the screen. `install.sh` checks and lists anything missing. `dcli` is downloaded pinned and sha256-checked (x86_64 only — upstream publishes no Linux ARM build).

## Installation

```bash
omarchy plugin add https://github.com/TobeyTG/dashlane-omarchy --enable
```

Click the 🔒 in the bar → **Finish setup** → **Open app** → **Log in with dcli**. That's it.

☝️ *Finish setup* runs `install.sh`: it downloads the pinned `dcli` release (sha256-checked), generates the menu and adds the launcher entry, whose icon follows your Omarchy theme and icon set. You can also run it yourself after `git clone`.

☝️ The first login happens in a terminal running the official `dcli sync` — email, master password, device code. After that, unlocking (e.g. after the screen locked) is a master-password field in the app; accounts that need a 2FA code at every login keep using the terminal.

## Usage

**Bar popup** — click the 🔒 (or bind `omarchy-shell shell toggle tobeytg.dashlane`): type, `⏎` copies the password, `^L` login, `^O` one-time code, `^⏎` opens the app.

**App** — `dashlane-app`, the "Dashlane" launcher entry, or middle-click the 🔒:

| Key | Action |
|---|---|
| `⏎` | copy password |
| `^L` / `^E` / `^O` | copy login / email / one-time code |
| `→` `Tab` / `←` `Esc` | open / close details |
| `^S` / `^N` | reveal password (10 s) / show note |
| `^U` | open website |
| `^R` | reload · `PgUp` `PgDn` `^Home` `^End` jump |

**Menu** — `omarchy menu summon passwords` → entry → copy password / login / OTP.

☝️ New vault entries show up in the app on `^R` and in the menu after *Passwords → Sync vault* (`dashlane-menu-sync`).

Handy keybinds for `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + SHIFT + P", "Passwords", "dashlane-app")
o.bind("SUPER + ALT + P",   "Passwords menu", "omarchy-menu summon passwords")
```

Widget options in `~/.config/omarchy/shell.json`:

```bash
omarchy bar set tobeytg.dashlane closeDelay 0 --json # ms the popup lingers after copy (default 600)
omarchy bar set tobeytg.dashlane copyNotification false --json # no "Copied" notification from the menu (default true)
omarchy bar set tobeytg.dashlane menu false --json && dashlane-menu-sync   # no Passwords submenu in the Omarchy menu (default true)
```

☝️ Copying from the menu shows "Copied password" with the entry's name for about 5 s. Omarchy sets that length (its shortest notification), so the plugin can only turn it off. The popup and the app show their own "Copied" instead.

## Security

- **Auth and crypto are `dcli`'s.** Pinned release, sha256-verified. Unlock is dcli's own prompt.
- **Secrets never enter the UI wholesale.** `dashlane-list` strips `password`/`otpSecret` and bounds what it returns (size, entry count, field length). Nothing is prefetched: a password, note or OTP is fetched only when you reveal or copy it, and is dropped on entry change, close, quit or lock. Fields travel through pipes only (never argv, never disk) — but they do pass through the `dashlane-copy` shell process and its short-lived clipboard helper, which holds the value in memory for the 30s until it clears the clipboard.
- **"Cleared" means at the application level.** QML/JS strings can't be scrubbed from memory; the same is true inside `dcli` (Node). Memory forensics on a live session are out of scope — see SECURITY.md.
- **Clipboard.** `wl-copy --sensitive` (Omarchy's clipboard history skips it; needs wl-clipboard ≥ 2.2.2, which Omarchy ships — older versions fall back to a plain copy), cleared after 30 s.
- **Unlock.** The app's password field hands the master password to `dashlane-unlock` over a pipe, which passes it to one `dcli` call as `DASHLANE_MASTER_PASSWORD` (dcli's own supported input) — never argv, never disk. Like the other secrets, it can't be scrubbed from the app's memory; the field is cleared as soon as you press ⏎.
- **A lock beats work in flight.** A lock takes effect when its `dcli lock` runs. Unlock and lock take turns: a lock waits for an unlock already running, then locks, and any unlock queued or asked for meanwhile never unlocks. An unlock runs only when Omarchy's shell confirms the screen is unlocked; no answer means no unlock. A copy whose lock check (right after it publishes) sees a lock never reaches the clipboard, or withdraws it. If it can't confirm the value is gone, it clears nothing more and you get a critical "Could not clear the clipboard" notification. A copy that passed that check first, including one that ran while a lock still waited for an unlock, is done: its value stays until its 30s clear, as before. The screen locks right away and doesn't wait for the vault. Every `dcli` call the shell, lock, unlock and copy make (not install or a manual `dcli sync`), and every clipboard read and clear, has a time limit and is killed if it ignores it. The clipboard is cleared only when it provably still holds the copied value; one that doesn't answer is left alone (it may hold something newer) and you're told. Publishing to the clipboard (`wl-copy`) has no limit: it returns once the selection is set. Limits: if `dcli lock` fails, the vault stays unlocked and you get a critical "Could not lock the vault" notification. If `$XDG_RUNTIME_DIR` isn't writable, locks run without this coordination, as before this change.
- **Lock.** The vault locks (`dcli lock`) whenever the Omarchy lock screen comes up — keybind, menu or idle — before and after suspend, and at the start of every session (after a reboot or logout). A private `hypridle` listens for Hyprland's lock and sleep events. Next use asks for your master password. The bar icon shows the vault state (󰌾 locked, 󰌿 unlocked; refreshed every ~30 s). The bar widget runs the watcher (`dashlane-lock-watch`), so keep it enabled.
- **Not covered:** autofill and domain matching — keep the browser extension for in-browser logins. Password history isn't exported by `dcli`.

☝️ Like every desktop password manager, the vault is readable by anything running as your user while it's unlocked. Lock it (it does so with the screen) and don't run untrusted code.

## Development

```bash
test/test.sh                                                        # self-tests with a fake dcli
DASHLANE_JSON=$PWD/test/vault.json PATH=$PWD/test/fake:$PATH dashlane-app   # app with fixture data, no login
omarchy plugin validate .
```

```
manifest.json, BarWidget.qml, Panel.qml   the Omarchy plugin (bar icon + popup)
app/                                      the Quickshell app (Vault.qml holds all dcli-facing logic)
bin/                                      dashlane-list / -field / -copy / -unlock / -lock / -lock-watch / -menu-sync / -sync / -app
install.sh · uninstall.sh                 the non-plugin bits
```

`./uninstall.sh` reverts everything except `dcli` and its vault.

## 📝 License

[MIT License](LICENSE)

Not affiliated with Dashlane. Made by [TobeyTG](https://tobeytg.de/) ✌️
