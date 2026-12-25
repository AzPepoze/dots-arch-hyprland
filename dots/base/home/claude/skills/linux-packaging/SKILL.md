---
name: linux-packaging
description: Facts about building and testing Linux packages (AUR PKGBUILDs, portable tarballs and AppImages with bundled Qt, deb/rpm, GitHub Actions release tests). Use when writing or testing a PKGBUILD, an AppImage or tarball build, or a CI job that installs a package.
---

# linux-packaging

Proven facts, one per bullet, each with how it was seen.

## AUR

- An optional build feature that is switched off when its library is missing must have that library in `makedepends`, or a clean machine builds a package without it.
  - Seen in a clean `archlinux:base-devel` container; the same PKGBUILD worked on a desktop that had the library.
- makepkg uses a file that already sits next to the PKGBUILD under the `source=` name. A `-bin` package can be tested before its release exists.
- Test a `-git` package before merge by adding `#branch=<name>` to its git source.
- `KSXGitHub/github-actions-deploy-aur` has only full tags such as `v4.2.0` (general rule: `github-actions` skill).
  - It writes `.SRCINFO` itself, so the runner needs no `makepkg` (the Ubuntu 24.04 image does not list it).
  - Seen with `git ls-remote --tags` and in the action's `build.sh`.
- `makepkg` can also write a `<name>-debug-...pkg.tar.zst`. A `*.pkg.tar.zst` glob takes it too: delete it, or set `options=('!debug')`.
  - Seen in a release build whose program was already stripped: the debug package was almost empty.

## Bundled Qt

- A portable build carries its own Qt, so a startup check that looks for Qt on the system blocks it on a machine without Qt.
  - linuxdeploy's Qt plugin writes `qt.conf` next to the program; use that file as the marker for bundled Qt.
  - Seen by starting the package in a clean Arch container.
- Installing without errors is not enough: start the program under `xvfb-run` in the clean container and read its log.
- linuxdeploy's Qt plugin bundles only the image plugins installed on the build machine. Without the SVG one, SVG pictures are blank in the package and nothing fails.
  - The Ubuntu 26.04 package is `qt6-svg-plugins`.
  - Seen as a missing logo in a portable build, fixed by installing it.

## Package tests on CI

General CI facts live in the `github-actions` skill.

- On openSUSE, `sudo` has no `/usr/local/bin` in its PATH. Call an installed program by its full path.
- In a clean Arch container, `makepkg -s --noconfirm` on a package that needs umu-launcher picks nvidia-utils as the Vulkan driver (a large download). Install vulkan-swrast and lib32-vulkan-swrast first.
- Native Steam's `steamdeps` waits for a key press on a runner. Flatpak Steam needs `Xvfb -ac` and a writable `/dev/uinput`.

## Flatpak Steam

- A program outside the sandbox reaches Flatpak Steam when `HOME` is `~/.var/app/com.valvesoftware.Steam` while the Steam API starts. Put `HOME` back afterwards.
  - Seen on CI without a signed-in account: `Steam_CreateSteamPipe` returned 1, and 0 with Steam stopped.
- `steam.pid` there holds a pid from inside the sandbox, so it does not match a host process.
- `flatpak enter` works without root but gives the command an empty `HOME`.
