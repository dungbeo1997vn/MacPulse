# MacPulse

MacPulse is a local-first macOS monitor that shows which IDE or app is consuming CPU and memory, which processes belong to each development workload, and when sustained high load needs attention.

## Status

Current scope (M1–M5 minimal):

- **Overview** in four window layouts — wide 1240 × 820, compact 680 × 704, small 380 × 560, and ultra-small 280 × 256 — with system CPU busy, memory pressure, swap, and the running GUI app list (ranked by CPU by default, tie-broken by footprint; CPU/footprint totals include app helpers and child processes). There is no separate Top workloads section on Overview; workload detail lives in the Workloads screen.
- **Workloads**: process grouping for Xcode, Simulator, VS Code, and Codex CLI with evidence level (exact/inferred/shared/unknown), coverage per metric, and an expandable process tree.
- **Force Quit**: manual, per-app only, from a GUI app row's context menu. It re-verifies the exact app instance, asks for confirmation (naming the app and warning about unsaved changes), and reports the observed outcome. Alerts never trigger it.
- **History & alerts (M4)**: in-memory ring buffer (60 seconds or 5 minutes, bounded), CPU/memory sustained-load episodes with rearm and cooldown, an Alerts screen with contributors captured at trigger time, and Settings for sampling interval, history window, rule toggles, and opt-in macOS notifications.
- **Session marks**: on wide/compact layouts, add a manual mark (e.g. “Build started”) on the activity chart and select it to see CPU, memory pressure, swap, fan RPM, thermal state, CPU temperature, and the top workload around that moment. Marks live only in memory for the current run; marks inside a data gap report no sample instead of interpolating.
- **Menu bar**: a persistent menu bar item shows CPU busy, RAM used/total, and a memory-pressure symbol next to RAM in a fixed-width bordered label. Clicking it opens a popover with system details, **Check for Updates…**, Open, and Quit.
- **Fan speed**: per-fan RPM read via AppleSMC where supported, shown in all Overview layouts (compact line in ultra-small); fanless/unsupported Macs hide it.
- **Thermal state & CPU temperature**: system thermal level (Nominal/Fair/Serious/Critical) from `ProcessInfo.thermalState`, shown next to fan speed in all Overview layouts, plus CPU temperature in °C read via AppleSMC (hottest of sensors `TC10`–`TC13`, verified on M1 Pro; machines without those keys hide the °C value). The thermal level is an operating-system state, not a temperature.
- **Distribution & updates**: signed DMGs are published on GitHub Releases, and Sparkle auto-update checks that feed (opt-in prompt on second launch, manual check anytime from the menu bar popover). Builds are not notarized yet, so the first launch needs a Gatekeeper trust step (right-click → Open).
- **M5 (minimal)**: Debug and locally built Release `MacPulse.app` bundles for local verification.

## Install

Download the latest DMG from [GitHub Releases](https://github.com/dungbeo1997vn/MacPulse/releases/latest), drag `MacPulse.app` into `/Applications`, then open it. Because builds are not notarized yet, the first launch may need right-click → **Open** to get past Gatekeeper. After that, Sparkle can update the app in place from future Releases.

## Requirements

- macOS 14 or later (deployment target), Apple Silicon. Developed on an M1 Pro with 32 GiB running macOS 27.3; also checked on macOS 14 and macOS 26.7.3 machines.
- Apple Silicon first. Xcode 27 / Swift 6 toolchain for building from source.

## Build

```sh
xcodebuild build \
  -project MacPulse.xcodeproj \
  -scheme MacPulse \
  -destination 'platform=macOS' \
  -configuration Debug
```

The app bundle is produced under your DerivedData directory (`Build/Products/Debug/MacPulse.app`).

Run the unit tests with:

```sh
xcodebuild test \
  -project MacPulse.xcodeproj \
  -scheme MacPulse \
  -destination 'platform=macOS'
```

## Privacy and permissions

- Local-only and read-only for monitoring: no sudo, Full Disk Access, task ports of other processes, SIP changes, or privileged helpers.
- No telemetry. The only network use is Sparkle checking this repository's Releases for updates, after the permission prompt shown on second launch (declining disables automatic checks; manual checks remain available).
- Minimal metadata only: no full argv, environment, working directory, project contents, prompts, credentials, or Keychain data; no raw paths in snapshots, history, or logs.
- Force Quit is the only mutating action, is manual and per-app, and requires confirmation.
- History stays in memory for the current run unless you explicitly save a session snapshot: **Save current session** in Settings writes the current history window and marks to a local JSON file (Application Support/MacPulse/SavedSessions, newest 50 kept) that you can reopen or delete in the app. No continuous recording.
- macOS notifications are off by default and only requested when you enable them in Settings.

## Known limitations

- RAM used follows the Activity Monitor definition (App + Wired + Compressed) from `host_statistics64`; it is an estimate, not a sum of per-process footprints.
- Chart gaps are preserved across sleep, wake, and missing samples.
- Fan speed (RPM) is read from AppleSMC where supported (verified on M1 Pro and on a macOS 14 machine) and shown per fan in every Overview layout; fanless or unsupported Macs hide it, and unreadable channels report Unavailable.
- Workload attribution is evidence-based; ambiguous processes stay in Shared/Unattributed instead of being guessed.
- Performance budgets in `PLANS.md` (e.g. average CPU under 1% of one core in the background, footprint under 100 MB, measured on a Release build) have not been measured yet. Optimization work so far (icon caching, bounded alert history, background sampling throttle) is verified by unit tests and code inspection, not by before/after CPU/RSS measurements.

## Credits

- UI font: Inter (variable font, SIL Open Font License 1.1), bundled in `MacPulse/Resources/` with its license in `Inter-OFL.txt`.

## License

MIT — see [LICENSE](LICENSE). UI font Inter is under SIL Open Font License 1.1 (see Credits).
