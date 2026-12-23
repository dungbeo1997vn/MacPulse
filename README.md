# MacPulse

MacPulse is a local-first macOS monitor that shows which IDE or app is consuming CPU and memory, which processes belong to each development workload, and when sustained high load needs attention.

## Status

Current scope (M1–M5 minimal):

- **Overview** in four window layouts — wide 1240 × 820, compact 680 × 704, small 380 × 560, and ultra-small 280 × 256 — with system CPU busy, memory pressure, swap, and the running GUI app list (ranked by CPU by default, tie-broken by footprint; CPU/footprint totals include app helpers and child processes). There is no separate Top workloads section on Overview; workload detail lives in the Workloads screen.
- **Workloads**: process grouping for Xcode, Simulator, VS Code, and Codex CLI with evidence level (exact/inferred/shared/unknown), coverage per metric, and an expandable process tree.
- **Force Quit**: manual, per-app only, from a GUI app row's context menu. It re-verifies the exact app instance, asks for confirmation (naming the app and warning about unsaved changes), and reports the observed outcome. Alerts never trigger it.
- **History & alerts (M4)**: in-memory ring buffer (60 seconds or 5 minutes, bounded), CPU/memory sustained-load episodes with rearm and cooldown, an Alerts screen with contributors captured at trigger time, and Settings for sampling interval, history window, rule toggles, and opt-in macOS notifications.
- **M5 (minimal)**: Debug and locally built Release `MacPulse.app` bundles for local verification. There is no notarization, DMG, or public distribution yet.

## Requirements

- macOS 14 or later (deployment target), Apple Silicon. Developed and checked on an M1 Pro with 32 GiB running macOS 27.3; macOS 14 itself is not yet verified at runtime.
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
- No telemetry and no network use.
- Minimal metadata only: no full argv, environment, working directory, project contents, prompts, credentials, or Keychain data; no raw paths in snapshots, history, or logs.
- Force Quit is the only mutating action, is manual and per-app, and requires confirmation.
- History stays in memory for the current run. Saved sessions on disk are planned as a separate opt-in step (M4b) and are not included yet.
- macOS notifications are off by default and only requested when you enable them in Settings.

## Known limitations

- RAM used follows the Activity Monitor definition (App + Wired + Compressed) from `host_statistics64`; it is an estimate, not a sum of per-process footprints.
- Chart gaps are preserved across sleep, wake, and missing samples.
- Fan speed (RPM) is read from AppleSMC where supported (verified on M1 Pro) and shown per fan in the small Overview; fanless or unsupported Macs hide it, and unreadable channels report Unavailable.
- Workload attribution is evidence-based; ambiguous processes stay in Shared/Unattributed instead of being guessed.
- Performance budgets in `PLANS.md` (e.g. average CPU under 1% of one core in the background, footprint under 100 MB, measured on a Release build) have not been measured yet; the app has only been built and tested in Debug. Optimization work so far (icon caching, bounded alert history, background sampling throttle) is verified by unit tests and code inspection, not by before/after CPU/RSS measurements.

## Credits

- UI font: Inter (variable font, SIL Open Font License 1.1), bundled in `MacPulse/Resources/` with its license in `Inter-OFL.txt`.

## License

To be confirmed by the maintainer. No license has been chosen yet.
