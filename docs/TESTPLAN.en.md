# Verification and regression checklist — HalleyMac

[Italiano](TESTPLAN.md) · **English**

**Reference release: [0.5.0 Beta · Build 16](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta)**

The core Microsoft Word/Halley workflow and the DMG installation were manually validated before release. This checklist is intended for repeat verification after code changes and to track additional robustness scenarios. It does not certify compatibility with every Halley environment or Word release.

**Use only authorized dummy/test documents and accounts.** Never include credentials, RTF files or network captures in issue reports.

## 1. Installation and UI

- Download the DMG from the **Release**, not the temporary GitHub Actions artifacts.
- Open it in Finder: **600 × 400 pt** window, Retina cosmic background, centered HalleyMac heading, rounded arrow and Applications alias. Check that Finder labels are readable.
- Drag HalleyMac to Applications and open it. The comet should appear in the **menu bar** (the absence of a Dock icon is intentional).
- Check **About** (700 × 420 pt): static comet blended into a continuous space background, author, version **0.5.0**, build **16**, GitHub link and unofficial-project disclaimer.
- Under **Preferences → Appearance**, switch between Automatic / Light / Dark with windows open. In Automatic, change the macOS theme and verify the app follows it. The choice must survive restart.
- The app is **ad-hoc signed, not notarized**: any first-run Gatekeeper approval must happen in Privacy & Security, without disabling system-wide protections.

## 2. Word / Halley editing and upload

1. Start HalleyMac and open a dummy document from the authorized web app through `halley://`.
2. Confirm that Microsoft Word directly opens **the intended file**.
3. Edit and save to the original RTF, close that document, and verify upload and final text in the web interface.
4. Repeat by opening and closing a document **without changes**: the expected upload must still occur.
5. With unrelated Word files already open, ensure HalleyMac monitors only its specific document and does not close Word or other files.
6. With authorized test environments, repeat sequentially on two direct `*.halleyas.com` tenants; no URLs or documents should cross between tenants.
7. If monitoring fails, confirm the **manual upload fallback** remains available.

**Uncertain uploads:** HTTP `OK` indicates server receipt, but not necessarily completion of every subsequent application step. Check Halley before retrying to avoid duplicates.

## 3. Retention and cleanup safeguards

- Set **1 / 7 / 30 days / Never** in Preferences and confirm persistence after reopening the window and restarting the app. The default is **7 days**.
- Inspect the counters for local, acknowledged and protected sessions.
- Regular cleanup must remove only acknowledged copies whose content matches the recorded SHA-256 checksum.
- **Keep** pending, uncertain, unclassified, legacy, or post-upload modified files.
- Cleanup operations must obey protections while Word or a Halley request is active.
- **“Delete all…”** is separate from regular cleanup: it requires two confirmations and the exact text `ELIMINA`, then moves the entire local document directory to the Trash and recreates it when allowed. Canceling must leave files untouched.

## 4. Further robustness testing

- Network unavailable or interrupted during download/upload.
- Closing Word without saving recent edits.
- Word already running with unrelated files.
- Restarting HalleyMac or Word with a pending document.
- Repeated, overlapping, or concurrent requests: **do not assume multi-operation support**.
- Recovering from uncertain server responses without duplicate uploads.
- Accessibility, VoiceOver, and different macOS/Word version combinations.

For each test, record the **macOS version, Word version, app build/commit, browser, scenario, and outcome**. Use anonymized diagnostic events only.

## Local automated tests

```bash
xcrun swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

Check Word monitoring without contacting Halley:

```bash
./test-word-monitor.sh
```

Build the app and installer locally:

```bash
bash ./build.sh
bash ./scripts/build_dmg.sh artifacts
```

**GitHub Actions runs only on manual request**, preventing macOS runner usage on every commit; offline tests and installer builds can run locally.
