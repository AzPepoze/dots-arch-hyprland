---
name: electron
description: Facts and fixes for Electron installs and tooling (binary download/extraction, electron-vite). Use when Electron fails to install, reports "Electron uninstall" or a missing path.txt, electron-vite won't start, or when working with safeStorage data.
---

# electron

Proven facts about Electron tooling, one per bullet, each with its source.

## Install: binary missing / "Electron uninstall"

- Node 24.16+ and 26.1+ break Electron's install script: `extract-zip@2.0.1` (with `yauzl@2.10.0`) extracts only the first file, never settles its promise, and the process exits 0.
  - Symptoms: `node_modules/electron/dist` holds one file, `node_modules/electron/path.txt` is missing, `electron-vite dev` throws `Error: Electron uninstall`.
  - Seen on Node v26.15.0 with electron 38.8.6 on Linux; reported for Electron 40-42 on Linux and Windows.
  - Source: https://github.com/electron/electron/issues/51619 (upstream: max-mapper/extract-zip#154).
- Fix: override `yauzl` to `^3.3.1` (pnpm: `overrides:` in `pnpm-workspace.yaml`; npm: `overrides` in `package.json`), reinstall, then re-run `node node_modules/electron/install.js` (or `pnpm rebuild electron`).
  - Proved: extract-zip 2.0.1 + yauzl 3.4.0 on Node v26.15.0 extracts the full electron 38.8.6 zip (74 files).
- Quick repair without reinstall: extract the cached zip from `~/.cache/electron/<cache-key>/electron-v<version>-<platform>-<arch>.zip` into `node_modules/electron/dist`, write `electron` to `node_modules/electron/path.txt`, `chmod +x dist/electron`.
  - The zip's sha256 is listed in `node_modules/electron/checksums.json` under its file name; compare before extracting.
  - The zip contains `version` (must equal the package version) and `electron.d.ts`; `install.js` moves `electron.d.ts` up to `node_modules/electron/`.

## Linux: safeStorage not available

- On a desktop Electron does not recognise (seen on Hyprland), `safeStorage` picks the `basic_text` backend and `isEncryptionAvailable()` is `false`, even with gnome-keyring running and unlocked.
- Fix: start Electron with `--password-store=gnome-libsecret`. With electron-vite: `electron-vite dev -- --password-store=gnome-libsecret`.
  - Proved on electron 38.8.6: a script printing `safeStorage.getSelectedStorageBackend()` and `isEncryptionAvailable()` gave `basic_text false` without the flag, `gnome_libsecret true` with it.

## Windows: where safeStorage keeps its key

- The key is protected with DPAPI: safe from other Windows users, not from other programs of the same user.
  - Source: https://www.electronjs.org/docs/latest/api/safe-storage
- Format (Chromium `os_crypt`): the value is `v10` + 12-byte nonce + AES-256-GCM ciphertext with its tag. The key is `os_crypt.encrypted_key` in the app's `Local State` file: base64, prefix `DPAPI`, then the DPAPI blob.
  - Source: https://chromium.googlesource.com/chromium/src.git/+/main/components/os_crypt/sync/os_crypt_win.cc
- The synchronous `safeStorage` API is deprecated and planned for removal in Electron 46.
