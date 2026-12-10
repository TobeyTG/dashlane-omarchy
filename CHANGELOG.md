# Changelog

## [0.4.5](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.4.4...v0.4.5) (2026-12-10)


### Bug Fixes

* **cli:** match dcli status Locked line case-insensitively ([#26](https://github.com/TobeyTG/dashlane-omarchy/issues/26)) ([58d1c64](https://github.com/TobeyTG/dashlane-omarchy/commit/58d1c64a06cfa677ff9e68a64a81f277355e671e))

## [0.4.4](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.4.3...v0.4.4) (2026-12-07)


### Bug Fixes

* **security:** unlock only on a confirmed unlocked screen ([#24](https://github.com/TobeyTG/dashlane-omarchy/issues/24)) ([9a00232](https://github.com/TobeyTG/dashlane-omarchy/commit/9a00232cbe5a89d6138df13594fa9195e6e0fe43))

## [0.4.3](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.4.2...v0.4.3) (2026-12-07)


### Bug Fixes

* **security:** no unlock on a locked screen, kill hung calls ([#22](https://github.com/TobeyTG/dashlane-omarchy/issues/22)) ([216a61f](https://github.com/TobeyTG/dashlane-omarchy/commit/216a61ff4f75ad961bd1981ce8b467942dd890af))

## [0.4.2](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.4.1...v0.4.2) (2026-12-04)


### Bug Fixes

* **security:** a lock beats unlocks and copies already in flight ([#20](https://github.com/TobeyTG/dashlane-omarchy/issues/20)) ([72b9872](https://github.com/TobeyTG/dashlane-omarchy/commit/72b98728684759892643c43385d9e8c078e7ef32))

## [0.4.1](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.4.0...v0.4.1) (2026-12-04)


### Bug Fixes

* **bar:** Omarchy 4.5+ / Qt 6.12 compatibility, bind reveals, bound paste ([#18](https://github.com/TobeyTG/dashlane-omarchy/issues/18)) ([e26852a](https://github.com/TobeyTG/dashlane-omarchy/commit/e26852a8cbb810360da432c58cf72b0b3705a62d))

## [0.4.0](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.3.0...v0.4.0) (2026-12-03)


### Features

* **copy:** name the entry in the menu's copy notification ([#14](https://github.com/TobeyTG/dashlane-omarchy/issues/14)) ([567cf7d](https://github.com/TobeyTG/dashlane-omarchy/commit/567cf7d365318fb505421ac16269f9732d560065))
* **lock:** lock the vault on boot and around suspend ([#15](https://github.com/TobeyTG/dashlane-omarchy/issues/15)) ([f5f5d03](https://github.com/TobeyTG/dashlane-omarchy/commit/f5f5d0372fd4e109ca02708c37e4d9a7bef92e60))


### Bug Fixes

* **copy:** detect --sensitive without a pipefail race ([bd4d4f3](https://github.com/TobeyTG/dashlane-omarchy/commit/bd4d4f31438ba086fd6d01adb312b8296a418016))
* **security:** keep entry names out of history, report failed locks ([5e6ab26](https://github.com/TobeyTG/dashlane-omarchy/commit/5e6ab26238369115838d446012248ab1cc32c2f4))
* **security:** never delay the screen lock on a failed-lock report ([3da37a4](https://github.com/TobeyTG/dashlane-omarchy/commit/3da37a4b80785dc0a007bc0e7797aee942225170))

## [0.3.0](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.2.0...v0.3.0) (2026-11-29)


### Features

* **bar:** warn in the popup when hypridle is missing ([#13](https://github.com/TobeyTG/dashlane-omarchy/issues/13)) ([6f38eca](https://github.com/TobeyTG/dashlane-omarchy/commit/6f38eca72370ada69e68a5a6c2b6c1a5951602e2))
* **icon:** launcher icon in the theme's colors and icon set ([#11](https://github.com/TobeyTG/dashlane-omarchy/issues/11)) ([eb4b2c1](https://github.com/TobeyTG/dashlane-omarchy/commit/eb4b2c12039c62cfe35db2ce1cf1daabb61a7aaa))
* **lock:** lock the vault with the screen, unlock in the app ([#8](https://github.com/TobeyTG/dashlane-omarchy/issues/8)) ([c9cce27](https://github.com/TobeyTG/dashlane-omarchy/commit/c9cce2736b4301dbe3bc7a55b4b92c1b944b880f))
* **menu:** option to turn off the Passwords submenu ([#7](https://github.com/TobeyTG/dashlane-omarchy/issues/7)) ([0cd0d5b](https://github.com/TobeyTG/dashlane-omarchy/commit/0cd0d5bee9590f2d6940909dfdb9076847ef1fe0))
* **ui:** row actions on hover, key icon, leaner details pane ([#9](https://github.com/TobeyTG/dashlane-omarchy/issues/9)) ([e60a47f](https://github.com/TobeyTG/dashlane-omarchy/commit/e60a47f92c3c1fda0614a8c773a4ef9e0d4e49b8))


### Bug Fixes

* **install:** accept identical files left by another clone ([#6](https://github.com/TobeyTG/dashlane-omarchy/issues/6)) ([c8adbcc](https://github.com/TobeyTG/dashlane-omarchy/commit/c8adbcc2969860f48b9192ad31b06478842b947f))

## [0.2.0](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.1.2...v0.2.0) (2026-09-09)


### Features

* **bar:** make the popup close delay configurable ([#3](https://github.com/TobeyTG/dashlane-omarchy/issues/3)) ([bea9349](https://github.com/TobeyTG/dashlane-omarchy/commit/bea93494d2c42475d3077536fa72f3bc2b43032b))

## [0.1.2](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.1.1...v0.1.2) (2026-09-02)


### Bug Fixes

* **security:** bound stdin copy, auto-hide notes, no /tmp marker file ([87dbe5b](https://github.com/TobeyTG/dashlane-omarchy/commit/87dbe5b6bae36db4f44c713f199456d986fcd63d))
* **security:** bound vault data, no prefetch, safe install, pin CI ([e5e44eb](https://github.com/TobeyTG/dashlane-omarchy/commit/e5e44eb39f7e245da6916bff884e71d9a297d69d))

## [0.1.1](https://github.com/TobeyTG/dashlane-omarchy/compare/v0.1.0...v0.1.1) (2026-08-29)


### Bug Fixes

* **app:** stop the locked view flickering while polling for login ([f1d4630](https://github.com/TobeyTG/dashlane-omarchy/commit/f1d46302f385b46770ed656fc92fb0bc99ab6aae))
* **bar:** make Ctrl+Enter open the app; reject copies while one runs ([54d45fd](https://github.com/TobeyTG/dashlane-omarchy/commit/54d45fdf15a72947bd0f39482ec3fe384fe0b4cb))
* **cli:** usage errors, dcli fallback on PATH, empty-title menu labels ([fdc219b](https://github.com/TobeyTG/dashlane-omarchy/commit/fdc219b8f46ca0eee2c141198f808c206b0531ae))
* **copy:** 5-min login window (overridable), warn when --sensitive is unavailable ([6e4610b](https://github.com/TobeyTG/dashlane-omarchy/commit/6e4610b594b8b9a51bbefa3a57961a0abadac0da))
* **copy:** bound the login wait and match the dcli sync process tightly ([dfdd553](https://github.com/TobeyTG/dashlane-omarchy/commit/dfdd553815805271424f0080f038bac201d14ced))
* **copy:** feature-detect wl-copy --sensitive (absent before wl-clipboard 2.2.2) ([b06b9a0](https://github.com/TobeyTG/dashlane-omarchy/commit/b06b9a02c9d91885a8005968965696bdff530860))
* **install:** curl instead of gh, arch check, never downgrade dcli, preflight ([6cdaf1f](https://github.com/TobeyTG/dashlane-omarchy/commit/6cdaf1f122d7d8910e1dc0bda02dfbe30c9a2428))
* **menu:** only allow safe entry ids in shell actions ([55c3f95](https://github.com/TobeyTG/dashlane-omarchy/commit/55c3f95136f8a0ec28baba02b7b945c20bbff573))
* **plugin:** decode and shell-quote the plugin path ([aaa0fbe](https://github.com/TobeyTG/dashlane-omarchy/commit/aaa0fbececc864f7252e2bd54fbf03a5a8a5683c))

## [0.1.0](https://github.com/TobeyTG/dashlane-omarchy/releases/tag/v0.1.0) (2026-08-30)

First public release: bar popup, native app with details sidebar, Omarchy menu — all on the official `dcli`.

### Features

* Omarchy menu plugin and Quickshell vault app on top of dcli ([4248c71](https://github.com/TobeyTG/dashlane-omarchy/commit/4248c71))
* **app:** locked screen with dcli login flow ([449034f](https://github.com/TobeyTG/dashlane-omarchy/commit/449034f))
* **copy:** pipe secrets through wl-copy, reveal, open URL, 30s auto-clear ([00de0a2](https://github.com/TobeyTG/dashlane-omarchy/commit/00de0a2))
* **security:** metadata-only listing, sensitive clipboard, pinned dcli, vault lock ([33fe689](https://github.com/TobeyTG/dashlane-omarchy/commit/33fe689))
* **app:** details sidebar with masked password, live OTP, note on demand ([846239d](https://github.com/TobeyTG/dashlane-omarchy/commit/846239d))
* **install:** wire dashlane-lock into hypridle; add uninstall.sh ([2aae455](https://github.com/TobeyTG/dashlane-omarchy/commit/2aae455))
* **bar:** bar widget plugin that opens the app ([1b9fda3](https://github.com/TobeyTG/dashlane-omarchy/commit/1b9fda3))
* **bar:** mini vault popup with search and copy, Spotify-style ([382b297](https://github.com/TobeyTG/dashlane-omarchy/commit/382b297))
* **app:** prefetch the selected entry's password for instant reveal/copy ([2a2e0b1](https://github.com/TobeyTG/dashlane-omarchy/commit/2a2e0b1))
* **plugin:** repo root is the Omarchy plugin (tobeytg.dashlane) ⚠ BREAKING ([af0cb76](https://github.com/TobeyTG/dashlane-omarchy/commit/af0cb76))
* **app:** shorter toasts, no duplicate notification, more keyboard shortcuts ([7acd97c](https://github.com/TobeyTG/dashlane-omarchy/commit/7acd97c))

### Bug Fixes

* **cli:** close stdin on dcli calls so a locked vault fails fast ([2783994](https://github.com/TobeyTG/dashlane-omarchy/commit/2783994))
* **cli:** keep save-master-password on, lock via dcli lock only ([c2770b0](https://github.com/TobeyTG/dashlane-omarchy/commit/c2770b0))
* **test:** make negated assertions fail under set -e ([8256d7a](https://github.com/TobeyTG/dashlane-omarchy/commit/8256d7a))
* **app:** keep the window from growing when the toast appears ([d55333d](https://github.com/TobeyTG/dashlane-omarchy/commit/d55333d))

### Performance

* one dcli call per copy; separate OTP fetcher; refresh OTP only at 30s boundary ([7489e41](https://github.com/TobeyTG/dashlane-omarchy/commit/7489e41))
* **copy:** resolve login vs email at the caller to avoid a retry ([52a991c](https://github.com/TobeyTG/dashlane-omarchy/commit/52a991c))
* **bar:** cache popup list with 5-min refresh; show fetching/copying feedback ([daf300b](https://github.com/TobeyTG/dashlane-omarchy/commit/daf300b))
