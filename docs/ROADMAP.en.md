# Roadmap

**[0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)** is the latest published pre-release, featuring three concurrent document operations and protected manual recovery after restart. [0.5.2 Beta Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) remains available as a previous version. Network, denied Keychain, and concurrent two-tenant failure cases remain under Beta QA.

## 0.5.0 — Native macOS UI and document safeguards ✅ Released 2026-10-10
- [x] Original blue/purple comet app icon and monochrome menu bar template.
- [x] Clear menu with Ready / Editing / Uploading / Needs attention states.
- [x] Compact static two-panel About (700 × 420 pt), author/version on the left and centered approved comet over a nebula on the right.
- [x] Compact 600 × 400 pt DMG installer with HiDPI space background, rounded arrow and Applications alias.
- [x] Preferences for document retention: 1/7/30 days or never.
- [x] Persistent session state, safe cleanup restricted to acknowledged files, with SHA-256 verification.
- [x] Legacy, pending and uncertain copies remain protected; cleanup paused while Word runs.
- [x] Appearance preference: Automatic / Light / Dark (Automatic by default), menu/windows update without restart.
- [x] Manually verify the Word/Halley core flow and DMG installation before the release.
- [x] Initial accessibility and VoiceOver review completed in 0.5.2; extended compatibility testing remains planned for 0.6.0.


## [0.5.1 — Notifications and maintenance](https://github.com/tiertoast/HalleyMac/issues/12) (Build 17, released 2026-10-11)
- [x] Native silent acknowledgment notification, enabled by default and subject to macOS permission, without sensitive identifiers.
- [x] Opt-out preference and re-enable flow.
- [x] Standard macOS mounted-DMG icon; app icon and styled Finder window unchanged.
- [x] Separate notifications and privacy-filtered diagnostics, including valid AppleScript error-code events.
- [x] Local build, offline tests, notifications ON/OFF, DMG, and Word/Halley regression passed; merged into `main`. Manual upload and existing error warnings preserved.
- [x] Merged [PR #10](https://github.com/tiertoast/HalleyMac/pull/10): PolyForm Noncommercial 1.0.0, copyright, About-window license link, LICENSE/NOTICE within the app, bilingual documentation.
- [x] Locally validated the updated app and licensed DMG; Gitleaks reported no findings in Git history.
- [x] Public repository, active `Protect main` ruleset, annotated `v0.5.1-beta` tag and [pre-release with DMG and checksum](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta). [Issue #12](https://github.com/tiertoast/HalleyMac/issues/12) completed.

### Build 18 — macOS compatibility fix ✅ (2026-10-12)
- [x] Explicit Swift `arm64-apple-macosx12.0` target and Mach-O requirement checks before signing and DMG creation.
- [x] App version 0.5.1, build 18, tag `v0.5.1-beta.1`, separate DMG filename and SHA-256 checksum.
- [x] Installation from the actual DMG and Word/Halley workflow verified on an Apple Silicon Mac mini running macOS 27.0.1.
- [x] [Build 18 release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) published with [bilingual release notes](RELEASE_0.5.1_BUILD18.md). Runtime compatibility with all macOS 12+ versions has not been established.

## [0.5.2 — Accessibility](https://github.com/tiertoast/HalleyMac/issues/11) — Build 19 released 2026-10-12 ✅
- [x] [PR #17](https://github.com/tiertoast/HalleyMac/pull/17) merged to `main`: VoiceOver names/help, accessible menu-bar status and keyboard focus order in About/Preferences.
- [x] Author confirmed all five manual tests: UI, Tab/Shift-Tab, VoiceOver, contrast/themes and Word/Halley regression.
- [x] [PR #18](https://github.com/tiertoast/HalleyMac/pull/18) merged: **0.5.2 Beta Build 19**, macOS 12.0 Mach-O minimum check and separately named DMG.
- [x] Author-validated DMG installation, compilation and Word/Halley round trip; local checksum validation reported.
- [x] [Release v0.5.2-beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) published with installer, SHA-256 digest and [bilingual release notes](RELEASE_0.5.2.md). Older macOS 12+ versions still need practical compatibility testing.

## 0.6.0 — Compatibility and reliability ([#3](https://github.com/tiertoast/HalleyMac/issues/3), [#4](https://github.com/tiertoast/HalleyMac/issues/4))

### 0.6.0 kickoff — independent sessions (first tranche, under review)
- [x] Added a **Foundation-only** registry for up to **3 independent sessions**, each with a UUID and explicit preparing, editing, uploading, needs-attention and uncertain phases.
- [x] Prevented duplicate invocations/operations within the same Halley tenant; separate tenants remain isolated. No automatic repeat POST after an uncertain upload.
- [x] Added offline checks for capacity, duplicates, multi-tenant isolation, invalid transitions and out-of-order completion.
- [ ] **Wire the registry into the macOS controller** to replace the current single global request, Word monitor and upload state in `main.swift`.
- [ ] Add accessible per-document menu actions and manual recovery without disclosing URLs or administrative identifiers.
- [ ] Verify the authorized Halley portal can handle overlapping handshakes/uploads; separately investigate browser/plugin timeout messages.
- [ ] Test two/three documents, two tenants, out-of-order close, uncertain upload, unexpected Word termination and single-document regressions on macOS.

**First tranche:** registry and safeguards merged via PR #21; the subsequent multi-document controller was integrated and published in 0.6.0 Beta Build 20.

### 0.6.0 second tranche — Concurrent document controller (Mac-tested, unreleased)
- [x] Wired the registry into the macOS controller: independent `halley://` request, private RTF and UUID for each operation, up to 3 documents.
- [x] Per-document OPEN/CLOSED trackers, serialized Word AppleScript queries and independent uploads regardless of closure order.
- [x] Per-document menu with stable numbers, **Show local copy**, **Send manually** and **Release after review** actions; no tenant, record identifier or document title disclosed.
- [x] Duplicate-operation protection and no repeat POST following uncertain responses; local document safeguards preserved.
- [x] Author-built and installed on the Mac mini; up to 3 simultaneous RTFs, out-of-order and rapid saves/closes, unrelated open Word files; documents returned to the correct acts. The -1700 fault was not reproduced after the mitigation despite repeated stress testing.
- [x] Fourth request rejected, and manual recovery succeeded during the initial -1700 incident. Halley web itself blocked duplicate edits of the same act; app-level duplicate rejection remains covered by offline tests only.
- [x] Force-quit Word with two active Halley documents: two independent alerts, local copies preserved and manual recovery uploads succeeded for both acts (author-tested 2026-10-13).
- [ ] Remaining failure-mode QA: network/uncertain POST, denied automation permissions, two distinct tenants, HalleyMac restart during editing and portal timeouts.
- [x] Initial restart recovery on a dedicated branch: safely list pending/uncertain/unclassified local copies and expose their folders in a menu, without posting or reconstructing tenant/record/credential data. Active session copies are excluded.
- [ ] On-device restart QA with two pending sessions: confirm the menu, local files and no automatic uploads. Full network-session resumption is **not supported** and must not be inferred from a preserved RTF.
- [ ] Validate overlapping portal requests separately; any future secure network-session restoration must preserve privacy and prevent duplicate posts.

**Published release:** 0.6.0 Beta Build 20, with core concurrent editing tested on the Mac mini. Rare failure and resiliency checks remain part of ongoing Beta QA.


### 0.6.0 fourth tranche — Explicit original-operation completion (experimental)
- [x] Protect `UUID + Halley host + nrec` in the **macOS Keychain**, without storing credentials, source document URLs, RTF content or act identifiers in the local manifest.
- [x] Monotonic persisted upload stage `prepared → attempted` recorded **before** any document POST; crashes cannot permit an automatic second upload.
- [x] An explicit “Invio manuale” (Manual upload) action is exposed ONLY for pending copies whose Keychain record confirms no prior POST, with confirmation and two Word CLOSED checks.
- [x] Mark the local manifest `uncertain` before POST and `acknowledged` only after HTTP 200 + OK; never retry uncertain uploads automatically.
- [x] Offline validation/serialization/attempt-state tests added.
- [x] Original-operation recovery after a restart was reported successful by the author on the Mac mini (2026-10-13), following the two-tab test procedure. The refined success-notification UI requires a short regression check.
- [ ] Failure tests: network loss during POST, Keychain denial, crash after marking attempted, two tenants and expired Halley sessions.
- [ ] Copies created before this feature have **no Keychain host/nrec metadata**, so only their local RTFs can be recovered.

**Published in 0.6.0 Beta Build 20:** the original-operation manual recovery path was author-tested on the Mac mini. Specific failure-mode QA remains outstanding.





- [ ] Document supported macOS, Word and browser combinations.
- [ ] Handle concurrent/overlapping edit requests safely (currently Beta has one pending upload).
- [ ] Recover from Word crash, network loss, reboot and uncertain response without duplicate uploads.
- [ ] Separately assess native failure notifications while retaining existing recovery alerts ([#2](https://github.com/tiertoast/HalleyMac/issues/2)).
- [ ] Expand temporary-document lifecycle and recovery tests.
- [ ] Improve management of multiple authorized Halley environments without relaxing host/path validation.
- [ ] Improve tests, development docs and packaging; evaluate Developer ID signing and Apple notarization. Local builds remain supported.

## [0.7.x — Digital signature feasibility](https://github.com/tiertoast/HalleyMac/issues/5) (research, separate module)
- [ ] Observe original Windows signature workflow with authorized dummy documents.
- [ ] Confirm smart-card/Bit4id middleware compatibility on the target macOS versions.
- [ ] Determine PDF/CAdES/PAdES contracts and secure round-trip to Halley.
- [ ] Never store PINs or private keys; isolate signing from document editing.

## 1.0 — Internal stable release
- [ ] Regression tests and recovery procedures complete.
- [ ] Accessibility, privacy review and documented installation/update/rollback.
- [ ] Release quality assurance approved for the intended internal use.

Digital signature integration is **not** a condition for 1.0; schedule it independently if it requires vendor support.
