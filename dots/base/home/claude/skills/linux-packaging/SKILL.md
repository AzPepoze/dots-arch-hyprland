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

## Bundled Qt

- A portable build carries its own Qt, so a startup check that looks for Qt on the system blocks it on a machine without Qt.
  - linuxdeploy's Qt plugin writes `qt.conf` next to the program; use that file as the marker for bundled Qt.
  - Seen by starting the package in a clean Arch container.
- Installing without errors is not enough: start the program under `xvfb-run` in the clean container and read its log.

## GitHub Actions

- `gh api .../jobs/<id>/logs` refuses logs with colours unless `--allow-escape-sequences` is given.
- `actions/download-artifact` can take a file from another run with `run-id` and `github-token` (needs `actions: read`).
- Tests that check for a desktop library pass locally and fail on a runner that lacks it. Replace that check in the test.
- On openSUSE, `sudo` has no `/usr/local/bin` in its PATH. Call an installed program by its full path.
