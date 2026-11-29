# VIctory Compatibility Check

A Windows PowerShell companion for testing [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA). It reads a local play log and prints an allowlisted JSON summary. It makes no changes to the install or settings. Stage is supplied by the tester and defaults to `Unconfirmed`.

```powershell
.\Get-VictoryRun.ps1 -ObservedStage PlayerPicker
.\Get-VictoryRun.ps1 -LogPath 'C:\Temp\victory-play.log' -ObservedStage Playable
.\Get-VictoryRun.ps1 -LogPath 'C:\Temp\victory-play.log' -ObservedStage Playable -LastFrameSamples 30
```

Use `Playable` after you have actually controlled the character. The tool reports the requested frame-generation setting and what Streamline reported at load. It cannot establish whether generated frames were subsequently displayed. Missing fields are reported as `unknown` or `null`; device and memory fields count matching log lines, not distinct crashes. The low-RAM flag is approximate and allows for reserved memory on a nominal 32 GB system. `physicalRamGiB` describes the machine running the script, even when `-LogPath` points to another machine's log.

`recentFrameTimes` summarizes the last 60 frame-time log samples by default. Samples have variable durations. Compare logs from the same route with the same sample count and stop at the same point before opening a menu. `longestMs` captures the worst frame, while `over100MsPercent` indicates how frequent severe stalls were. The script cannot infer gameplay boundaries; the tester supplies the stage. Series S render height and actual pipeline worker count let you confirm whether the requested preset took effect.

## Suggested test

1. Establish a baseline with Series S, native 720p, a 30 FPS cap, and frame generation off. If the player picker stalls, record whether a controller's A button and keyboard Enter produced a visible response.
2. On a playable scene, record F3 rendered FPS, displayed FPS and frame time. Repeat the same route with DLSS frame generation 2× and collect the same readings. Keep camera route and settings otherwise consistent. Try three runs per setting before comparing.
3. Log system memory separately from VRAM, and report crashes and failures to reach gameplay alongside successful runs. The menu FPS does not describe gameplay.

## Comparisons worth reproducing

- [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) exposes renderer settings and statistics in F1/F3. Its frame-generation path has additional GPU memory overhead.
- [VI-BR-PORT](https://github.com/edsuuu/VI-BR-PORT) documents settings for an 8 GB card. Its author reports a trade-off between the softer Series S profile and less stable tests with Series X and DLSS Quality.
- [ScarlettPort](https://github.com/ZigZagBoi1/ScarlettPort/blob/main/docs/STATUS.md) documents the difference between getting through menus and rendering a playable world. Its hardware and workloads differ from the other reports.

The companion adds a shareable summary and an explicit tester-confirmed stage. It makes no performance claim. Compatibility and rendering belong to the upstream VIctory and VIctory-NVIDIA contributors. This repository contains only the reporting script and documentation.
