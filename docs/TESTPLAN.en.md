# Verification and regression checklist — HalleyMac

## 0.6.0 Beta · Build 20 historical release acceptance (published October 13, 2026)

**Published pre-release:** the author confirmed installed Build 20 DMG acceptance, silent notifications and final dialog layout. The steps below are retained for future regression testing. Remaining fault scenarios are listed in the [0.6.x roadmap](ROADMAP.en.md).

1. On `release/0.6.0-beta-build20`, close all HalleyMac processes and save any open Word files. Run `Tests/ProtectedOperationTests.swift`, `Tests/CoreTests.swift` and `Tests/ConcurrentSessionTests.swift` with the source files listed in the Italian test plan, followed by `bash ./build.sh`.
2. Verify `CFBundleShortVersionString=0.6.0`, `CFBundleVersion=20`, arm64 and Mach-O `LC_BUILD_VERSION minos 12.0`. Run `plutil -lint` and strict code-signing checks and confirm `LICENSE`/`NOTICE` are bundled.
3. Run `bash ./scripts/build_dmg.sh artifacts`. Check for `HalleyMac-0.6.0-beta-build20-arm64.dmg` and `DMG_SHA256SUMS.txt`. The packager validates version, Mach-O deployment target, mounted volume and Finder background, while refusing to overwrite an existing output.
4. In the artifacts folder run `shasum -a 256 -c DMG_SHA256SUMS.txt`, mount **that DMG** and install by dragging the app to Applications. Start the installed app and verify About displays **0.6.0 Beta Build 20**.
**Final dialog-layout refinement (pending visual QA):** the exit confirmation now has the short title “Documenti in lavorazione” and three short paragraphs. The restored-operation confirmation uses “Invio manuale a Halley”, two separated paragraphs, and “Verifica e invia” / “Annulla”. Check both dialogs in Light and Dark appearances. Ensure cancel still means **no upload** and an explicit confirmation still requires two Word CLOSED observations.

5. With authorized dummy acts, repeat one normal Word/Halley upload, three concurrent edits closed out of order and one original-operation manual recovery after restarting HalleyMac. The original Halley tab must finish waiting and show the intended content; acknowledged uploads should use **silent native notifications**, without success debug alerts.
6. Confirm the previously released 0.5.2 Beta Build 19 and protected local copies remain intact.
7. If any check fails, **do not** publish `v0.6.0-beta` or start GitHub Actions. Document the failure and fix it before tagging.

**Known Beta QA gaps:** interrupted network POST, denied Keychain access, expired remote sessions and concurrent cross-tenant stress testing. An HTTP acknowledgment does not by itself prove downstream portal processing.



## 0.6.0: Keychain-protected manual completion (historical Build 20 QA)

The new recovery flow keeps the Halley host and operation ID in macOS Keychain, associated with the local session UUID. No upload is restarted automatically. A manual completion action is available only for a pending RTF with a valid prepared Keychain record and no prior document POST attempt.

The upload-attempt marker is persisted BEFORE sending. Network timeouts, crashes or unclear acknowledgments block any second attempt until the user verifies the outcome in the portal. Earlier saved copies without protected operation metadata remain file-only recoveries.

### Acceptance on Mac

1. Compile the new branch and run the offline CoreTests, ConcurrentSessionTests and ProtectedOperationTests. Then run the normal macOS build.
2. Create TWO fresh test documents from two waiting Halley browser tabs; save them in Word but leave Word open.
3. Quit and relaunch HalleyMac. Confirm both new local copies and the manual upload action appear.
4. Try the action while Word still has the file open; it must refuse to upload. Save and close both documents.
5. Explicitly complete the first original operation and verify both HTTP confirmation and the ORIGINAL web tab's state and content.
6. Repeat for the second document. Confirm there is no file swap, duplicate POST or second recovery action after acknowledgment.
7. Confirm that older, uncertain and missing-Keychain copies do not expose the upload action.

**Author-reported result (2026-10-13):** successful on-device recovery of the original Halley operation following restart. UX refinement: the recovered-copy menu action is now «Invio manuale» (Manual upload); a confirmed HTTP 200 + OK upload uses the same **silent native notification** as normal uploads, with no debug success alert. Errors and uncertain responses still show alerts. Verify this UI change after rebuilding.

### Acceptance results and further tests before merge

- Denied Keychain access: fail safely, retain files and never POST.
- Interrupted POST: preserve uncertain state; never offer another attempt after restart.
- Unexpected termination after marking an attempt: prohibit retransmission.
- Expired portal operation: verify browser behavior separately from HTTP acknowledgment.
- If possible, test two authorized tenants without including identifying URLs, IDs or document content in the report.

This section documents pre-release testing. 0.6.0 Beta Build 20 is now published; the unresolved failure-mode tests remain open.


## 0.6.0 — Safe post-restart local-copy recovery (historical QA)

**Scope:** expose protected RTF copies again, **not** resume interrupted uploads automatically. The on-disk manifest deliberately contains no tenant host, `nrec` or upload instructions, so a safe repeat POST cannot be reconstructed after a restart. Use authorized dummy acts only.

1. Run the complete offline tests; the new `Tests/CoreTests.swift` assertions cover **pending, uncertain, missing manifests, active-session exclusions and symbolic files**.
2. Build and install `feature/0.6.0-restart-recovery`, quitting any other HalleyMac instance first.
3. Open **two dummy acts** in Word, save changes but **do not close** the Word documents. Quit HalleyMac from its menu and confirm the pending-session warning, then relaunch it.
4. The menu should show **“Copie da verificare dopo riavvio”** for the two new copies (older protected items may also be present). Each entry must open a folder with `DocumentoHalley.RTF`; review edits in Word. **No automatic upload** may occur when HalleyMac launches.
5. Open **“Come recuperare senza invii duplicati…”**: it must explain how to check the right act in the Halley portal first, start a fresh edit request and carefully transfer retained changes into the **new** session if necessary.
6. Currently active sessions must be excluded from recovered copies; acknowledged documents must not show. Uncertain or missing-manifest copies remain locally recoverable (offline tests avoid real network failures).
7. Restart repeatedly: the menu must not delete or alter files or send HTTP requests. Confirm access via the general temporary-documents folder.

**Intentional limitation:** session-specific network instructions are not persisted, so automatic POST resumption cannot be performed safely. Always verify the target act on the portal before making another edit request.


## 0.6.0 — Concurrent controller (regression and remaining QA)

**Not released.** The author has built, installed and tested three concurrent Word/Halley documents on the Mac mini, and passed the force-quit Word scenario with two documents recovered and manually uploaded. Network/uncertain POST, HalleyMac restart and denied Automation permissions remain to be tested. Use authorized dummy documents and environments only.

1. Build the experimental branch with `bash ./build.sh` and run it only after quitting the official HalleyMac. Run offline checks:
   ```bash
   xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
   /tmp/halley-session-tests
   ```
2. Single-document regression: open, edit, save and close one RTF from `halley://`; verify exactly one POST to the correct tenant and acknowledgment notification only after HTTP `200` + `OK`.
3. Open **two separate acts in the same tenant** and close the second first; each RTF must reach its proper destination, without swaps or duplicate uploads.
4. Open **three distinct acts**, preferably spanning two authorized tenants, and close out of order. A **fourth request** must be rejected before any opening POST.
5. Disable automatic upload and verify per-document menu recovery. Submit a document manually only after saving and closing the corresponding Word file.
6. Try to open the same act twice: the second invocation must be rejected without replacing the first.
7. Simulate Word termination or denied automation: preserve local documents. Other sessions must remain unaffected and require observed OPEN -> CLOSED plus two stable reads for automatic upload.
   - [x] Word force-quit with **two Halley documents**: independent alerts, protected local files, both manual uploads succeeded (2026-10-13).
   - [ ] Revoked Automation permission and per-session fallback still need dedicated QA.
8. Simulate network timeout or missing acknowledgment: mark the session **uncertain**, preserve the RTF and never retry POST automatically. Check the portal before choosing the manual release action.
9. Confirm cleanup/exit protections, notifications, and privacy-safe diagnostic logs with multiple sessions; no tenant URL, record number or act title in menu/logs. Track any portal **“HPlugin_2 not responding”** warnings separately; do not claim they are fixed by concurrency.

### 2026-10-13 regression — Word -1700 with three out-of-order closures

- **Observed:** three documents were opened and edited; during two out-of-order closure trials, one triggered AppleScript error **-1700**. The author recovered the correct file via the per-document manual upload.
- **Fourth request:** rejected correctly. **Duplicates:** the Halley web portal prevents re-editing the same act; HalleyMac's duplicate-invocation guard has not yet been exercised end-to-end.
- **Candidate fix:** `WordStatus.applescript` avoids coercion inside Word and will not infer CLOSED from an unreadable document path. Per-session **-1700/-1712** errors are retried up to four times without POST, followed by per-document manual recovery if persistent.
- [x] Author rebuilt and installed the fix, repeatedly closing and saving documents in changing sequences and in quick succession; correct uploads, with -1700 not reproduced.
- [x] Stress-tested with unrelated Word files open: -1700 not reproduced. Controlled simulation of an unreadable Word document path still needs validation of the never-infer-CLOSED safeguard.
- [ ] Verify that -1743 (automation permission denied) still reports promptly and that one document's failure does not stop monitoring unrelated sessions.

**Do not merge the concurrent controller PR or release** until network/uncertain POST, denied Automation permissions, restart recovery and two-tenant isolation are validated. Word force-quit and two manual recoveries have passed. The three-document workflow itself passed Mac-based QA. No GitHub Actions or DMG publication yet.


## 0.6.0 development — session registry foundation QA

`HalleySessionRegistry.swift` is Foundation-only and **is not yet wired into the Word/Halley editing flow**. The current 0.5.2 release remains single-document.

Run offline tests on a Mac with Swift:

```bash
xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
/tmp/halley-session-tests
```

Tests cover three independent sessions, rejecting a fourth, duplicate invocations, the same `nrec` in separate tenants, conflicting document targets, out-of-order completion, invalid transitions and no duplicate POST after uncertain upload.

Also compile with `bash ./build.sh` and rerun the existing **single-document** Word/Halley regression; this tranche does not enable concurrent editing.

Controller integration will require authorized on-device tests with two or three dummy documents, at least two tenants, out-of-order closure, user cancellations and portal timeout behavior, preserving local copies when upload acknowledgment is uncertain.


## Completed acceptance — 0.5.2 Beta Build 19 (2026-10-12)

The author confirmed all five accessibility tests on [PR #17](https://github.com/tiertoast/HalleyMac/pull/17) and final Build 19 testing (compilation, launch, DMG installation and Word/Halley workflow). The [v0.5.2-beta Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) has been published with SHA-256 checksums. Keep the following steps for regression testing; they do not certify all macOS versions.

1. Build from `v0.5.2-beta` (or the exact released source revision) using `bash ./build.sh`, offline tests and `codesign --verify --deep --strict --verbose=2 dist/HalleyMac.app`.
2. Check `CFBundleShortVersionString=0.5.2`, `CFBundleVersion=19`, architecture `arm64` and `LC_BUILD_VERSION minos 12.0`.
3. Launch the definitive app, check the comet, windows, VoiceOver and keyboard navigation; use authorized dummy documents only for Word/Halley checks.
4. Build `artifacts/HalleyMac-0.5.2-beta-build19-arm64.dmg`, validate its SHA-256 checksum from the correct directory and install **the actual DMG** on the Mac mini for final acceptance.
5. Tag and GitHub pre-release `v0.5.2-beta` were published after QA. Preserve `v0.5.1-beta.1`; do not trigger GitHub Actions without explicit request.




## 0.5.2 accessibility QA — historical test record

This section retains the development PR's verification plan. The author reported **all five tests passed**, and 0.5.2 Beta Build 19 is now the published release.

1. Compile on Apple Silicon with `bash ./build.sh`; verify compilation, signing and `LC_BUILD_VERSION minos 12.0`. **Do not build or publish a new DMG** before validation.
2. Enable VoiceOver (`Command-F5`, where available) and inspect **About**: GitHub and License must be clear actionable buttons; the decorative comet must not interrupt reading.
3. In **Preferences**, test accessible names for Appearance and Retention popups, notification checkbox, document statistics and Open folder / Clean / Delete all actions. Existing destructive confirmation steps must remain intact.
4. With macOS keyboard navigation enabled, use `Tab` and `Shift-Tab` to traverse and activate controls without unintended settings changes.
5. Use VoiceOver on the comet menu-bar item and verify operational status changes remain discoverable without exposing document names or tenant URLs.
6. Review Automatic, Light, and Dark themes, secondary text contrast and macOS text/accessibility preferences; note clipping in fixed-size windows.
7. Repeat an authorized Word/Halley round trip and manual recovery check: this PR **does not change** the protocol, document lifecycle or auto-upload. Concurrent requests are outside this milestone.

**Initial accessibility tests passed according to the author's on-device report.** Keep all future screenshots and results free of administrative information.


## 0.5.1 Beta Build 18 compatibility regression (2026-10-12)

The published Build 17 executable carried **`LC_BUILD_VERSION minos 27.2`**, despite declaring macOS 12.0 in its plist. It was blocked on an Apple Silicon Mac mini running macOS 27.0.1. **Build 18 was validated and released on 2026-10-12**; retain these checks for future builds:

1. Compile the definitive source with `bash ./build.sh`; verify `otool -l dist/HalleyMac.app/Contents/MacOS/HalleyMac | grep -A 6 LC_BUILD_VERSION` reports **`minos 12.0`** and `file` reports `arm64`.
2. Verify app version `0.5.1`, bundle build `18`, and ad-hoc signature via `codesign --verify --deep --strict --verbose=2 dist/HalleyMac.app`.
3. Launch on the macOS 27.0.1 Mac mini; check menu-bar comet, About, and Preferences.
4. Verify an authorized Word/Halley round trip (edited and unmodified documents) and recovery behavior without retrying uncertain uploads blindly.
5. Package `HalleyMac-0.5.1-beta-build18-arm64.dmg` and `DMG_SHA256SUMS.txt`; check SHA-256, LICENSE/NOTICE, and executable Mach-O requirements inside the mounted DMG.
6. Test **the app installed from the actual DMG** on the Mac mini before publishing the new `v0.5.1-beta.1` tag and pre-release. The `minos 12.0` field alone does not guarantee runtime compatibility with every macOS 12+ release.



### Source-maintenance regression checks

- Run `bash -n build.sh install.sh scripts/build_dmg.sh` to verify shell syntax.
- Run offline protocol tests and compile the current Build 19 using `bash ./build.sh`.
- Confirm **Open temporary documents folder** opens the same directory as the folder button in Preferences.
- While uploading, check the readability of the upload-status menu item in Light and Dark modes.
- Re-test a confirmed automatic upload and an upload with notifications disabled; document behavior and feedback should remain unchanged.
- Regenerate the DMG and verify the approved Finder artwork and standard mounted-volume icon.

## 0.5.1 release checks (pre-publication history)

Build 17 passed local QA and its code is already merged into `main`. Checks recorded before the public release and retained for future regression testing:

1. Build updated `main` using `bash ./build.sh`. Confirm `dist/HalleyMac.app/Contents/Resources/LICENSE` contains the official **PolyForm Noncommercial 1.0.0** text, and `NOTICE` contains `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
2. Run `bash ./scripts/build_dmg.sh artifacts`; the script now checks both license files inside the mounted app.
3. Inspect the DMG in Finder, including the ad-hoc signature, standard mounted icon and approved artwork; briefly test app launch and notifications.
4. Include the license URL and the required copyright notice in the GitHub 0.5.1 Release notes.
5. **Before publishing the repository or Release, check** Git history, real secrets/administrative data, rights in included assets and security settings.

## 0.5.1 Beta · Build 17 verification (record of tests performed)

**Locally verified** on `feature/0.5.1-polish` before merging into `main`; no GitHub Actions were started.

1. Run offline tests and `bash ./build.sh`. Confirm version `0.5.1` and build `17` in the built app's Info.plist.
2. In **Preferences**, “Notifiche di ricezione documenti” must be on by default for both existing 0.5.0 profiles and clean installs, and the setting must persist.
3. Upload an authorized dummy document automatically. Only after **HTTP 200 + OK** should a silent notification appear: “Il server Halley ha confermato la ricezione del documento.” No filename, record number, URL, or confidential data. macOS may ask for permission on first use.
4. Disable the preference and repeat a confirmed upload: no notification. Re-enable it and check the result. A system-level denial must be respected.
5. For a network failure or unconfirmed response, **never** show a success notification. Preserve the local RTF and existing manual recovery warning.
6. Check that manual upload still works and retains its existing dialog.
7. Run `bash ./scripts/build_dmg.sh artifacts`, open the image in Finder, and confirm the **standard macOS mounted-volume icon**. The HalleyMac app icon, cosmic Finder artwork and drag-to-Applications behavior must remain unchanged.
8. If possible, trigger a Word monitoring failure and confirm a sanitized numeric AppleScript code is present in diagnostics, never document names/URLs/content.

**Follow-up:** comprehensive VoiceOver, keyboard navigation, and contrast work is planned for 0.5.2.

[Italiano](TESTPLAN.md) · **English**

**Reference release: [0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)**

The core Microsoft Word/Halley workflow and the DMG installation were manually validated before release. This checklist is intended for repeat verification after code changes and to track additional robustness scenarios. It does not certify compatibility with every Halley environment or Word release.

**Use only authorized dummy/test documents and accounts.** Never include credentials, RTF files or network captures in issue reports.

## 1. Installation and UI

- Download the DMG from the **Release**, not the temporary GitHub Actions artifacts.
- Open it in Finder: **600 × 400 pt** window, Retina cosmic background, centered HalleyMac heading, rounded arrow and Applications alias. Check that Finder labels are readable.
- Drag HalleyMac to Applications and open it. The comet should appear in the **menu bar** (the absence of a Dock icon is intentional).
- Check **About** (700 × 420 pt): static comet blended into a continuous space background, author, version **0.5.2**, build **19**, GitHub link and unofficial-project disclaimer.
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
xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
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
