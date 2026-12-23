---
name: miniaudio
description: Facts about the miniaudio C audio library (ma_device, ma_engine, PulseAudio/PipeWire backend). Use when opening, closing or switching audio devices with miniaudio, or when closing a device hangs or sound stops after an output disappears.
---

# miniaudio

## Closing a device (0.11.26, PulseAudio backend)

- Call `ma_device_stop()` before `ma_device_uninit()`.
  - `ma_device_uninit()` no longer stops the device or wakes the PulseAudio loop; it only joins the worker thread.
  - When the output is gone, that thread sleeps in `pa_mainloop_iterate()` forever, so uninit hangs.
  - `ma_device_stop()` wakes the loop through `onDeviceDataLoopWakeup`.
- Proven with a gdb stack trace and `miniaudio.h` (`ma_device_uninit`, `ma_device_stop`, `ma_device_data_loop__pulse`).

## Losing an output (PulseAudio backend)

- A device opened with an explicit `pDeviceID` gets `PA_STREAM_DONT_MOVE`: it does not move to another output when its own disappears. Reopen it yourself.
- A device opened with `pDeviceID = NULL` is opened without that flag.
- The monitor source of an output has the id `<sink id>.monitor` (`ma_device_id.pulse`).

## Switching output without losing sounds

- Create `ma_engine` with `noDevice = MA_TRUE`, plus channels and sample rate.
- Open your own playback `ma_device` and call `ma_engine_read_pcm_frames()` in its data callback.
- Reopen only the `ma_device` to switch; sounds stay loaded and keep playing.

## Testing a lost output

```
pactl load-module module-null-sink sink_name=test_out
pactl unload-module <id printed by load-module>
```
