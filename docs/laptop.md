[Back to README](../README.md)

# Laptop, suspend and Wi-Fi

This page covers suspend and resume, lid handling, power profiles and a Wi-Fi fix for one USB adapter.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Suspend | Sleep mode that keeps the session in memory |
> | Lid | The laptop screen cover |
> | `hypridle` | The Hyprland service that locks the screen and turns the display off when idle |
> | logind | The systemd service that handles power and lid events |
> | UWSM | Universal Wayland Session Manager, which starts and stops the desktop session |
> | DPMS | Display power management, which turns a screen off without changing its settings |
> | TTY | A text console, opened with Ctrl+Alt+F1 to F6 |

## Suspend and resume

This overlay uses the end-4 configuration's single `hypridle` owner, started by Hyprland once per session. It does not add a second `hypridle`, Quickshell, Waybar, AGS, portal, or wallpaper user service. The selected login session is `hyprland-uwsm.desktop`, so UWSM stays responsible for the session lifecycle.

Before suspend, `hypridle` asks logind to lock the session. After resume it runs `~/.config/hypr/scripts/resume.sh`. That script:

1. Waits up to two seconds for Hyprland IPC.
2. Re-enables DPMS on every active output.
3. Requests a best-effort renderer reload.

It finds the active Hyprland instance through `hyprctl`. It does not disable a monitor and does not hardcode `eDP-1` or `eDP-2`.

## Lid handling

There are no lid-switch bindings in this repository.

| Event | Handled by |
|-------|------------|
| Lid close | logind |
| Lid open | Hyprland's normal monitor detection |

Keep panel setup in `~/.config/hypr/monitors.conf` (or `monitors.lua`).

To find a laptop panel, run:

```bash
hyprctl monitors all
```

Look for an output name that starts with `eDP`. Use that name only when you deliberately create a monitor profile.

> [!WARNING]
> Do not use `monitor ...,disable` for lid handling. DPMS keeps the panel's mode, scale, position and workspace assignment. Disabling the monitor loses them.

## Black screen after resume

Switch to another TTY and run this as the logged-in desktop user. Replace `0` with the instance shown by `hyprctl instances` when needed.

```bash
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
hyprctl instances
hyprctl -i 0 dispatch 'hl.dsp.dpms({ action = "enable" })' || hyprctl -i 0 dispatch dpms on
hyprctl -i 0 dispatch 'hl.dsp.force_renderer_reload()'
```

For the legacy dispatcher fallback, use `hyprctl -i 0 dispatch dpms on`.

> [!WARNING]
> Do not kill Hyprland to recover. That leaves session-owned components running. To exit cleanly, use the Quickshell session menu, or run `uwsm stop` from a terminal in the session. UWSM stops the compositor and its session-owned user units.

## Diagnostic report

Collect a focused report with:

```bash
~/.config/hypr/scripts/debug-resume.sh
```

The report covers:

- Hyprland state
- Failed user units
- Relevant kernel and user journal lines (DRM/GPU, suspend/resume, Hyprland, lock/idle, and portals)

No environment variables are printed.

> [!NOTE]
> Renderer recovery can vary with GPU drivers and firmware. This repository does not add NVIDIA options or kernel parameters. Test both the internal panel alone and any external-monitor layout you use.

## Package and power profiles

The installer keeps package ownership in small manifests under [`data/packages/`](../data/packages/README.md). The manifests cover:

- Common session and power packages
- PC and laptop additions
- Optional diagnostics
- GPU userspace stacks
- Conflicting packages to remove

Both PC and laptop profiles use `power-profiles-daemon`.

> [!WARNING]
> Do not run TLP, auto-cpufreq, tuned, system76-power or laptop-mode-tools beside `power-profiles-daemon`.

| Case | What happens |
|------|--------------|
| Conflicting tool installed | The installer shows its exact name and asks before removing it |
| Laptop mode | Adds `brightnessctl` |
| `powertop` | Optional, never enabled with blanket auto-tuning |
| GPU packages | Detected by PCI vendor |
| NVIDIA kernel driver | A separate, explicit choice, since it must match the GPU generation and kernel |

## Realtek RTL8821CU USB Wi-Fi stability

The main management menu includes **Wi-Fi Stability Workarounds**. It opens a submenu for the Realtek RTL8821CU USB adapter (`0bda:c811`). The submenu has one fix for each of these:

| Fix | What it targets |
|-----|-----------------|
| rtw88 deep low-power state | The driver's deepest sleep state |
| NetworkManager Wi-Fi power saving | Wi-Fi power saving in NetworkManager |
| Targeted USB autosuspend | USB autosuspend for this adapter only |

Use **Apply all** to set every fix.

> [!NOTE]
> The changes take effect after a reboot, or after you reconnect the adapter for the USB rule.
