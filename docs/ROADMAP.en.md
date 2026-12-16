# Roadmap

## Current status — 0.8.1 Build 33 (private)

- [x] Signum/OpenSC CAdES, CMS verification and Halley Cloud return (0.8.0 Build 26).
- [x] Co-signing of already signed `.p7m` files; the PIN entered in Halley is reused (0.8.1).
- [x] Reorganised signing window: «Riprova» (retry) when no token is connected, last certificate preselected.
- [x] «Firme CAdES recenti» menu and copies in `Firme-CAdES`, cleaned up according to Preferences.
- [x] **Signing several files from the gestionale** (Build 33): one window and one confirmation, sequential signatures, a single upload to Halley. Developer-tested on two protocol PDFs on December 16, 2026.
- [x] Universal Apple Silicon and Intel app; XCTest suites on both architectures.
- [ ] **Intel test with the token** before merging into `main` ([PR #35](https://github.com/tiertoast/HalleyMac/pull/35)); launch, download and the “no token” message are already verified on Intel.
- [ ] Multi-file signing of protocol `.p7m` attachments: Halley currently fails server-side before calling the plugin; to retry in other procedures.
- [ ] Other Macs/OpenSC and separate CNS cards.

[Build 26](BUILD_26.md) · [Signum/OpenSC contract](SIGNUM_MIGRATION_0.8.md) (Italian). The 0.6.x milestones below are historical.

### Reliability still to test (from former issue #4)
- [ ] Network loss during an in-flight POST (RTF and CAdES): copy and `attempted` state kept, no retry.
- [ ] Denied, locked or unavailable Keychain: no unprotected POST, document always recoverable.
- [ ] Forced quit of HalleyMac in critical phases (before and after `attempted`): no duplicate upload.
- [ ] Two distinct Halley tenants at once, given authorized access to a second one.
- [ ] Expired Halley session or midnight reset: recovery without repeated POSTs.
- [ ] Token failures while signing (removal, blocked PIN).

**Decided:** no system notifications for errors (former issue #2). Errors and uncertain outcomes stay in explicit in-app alerts, so an uncertain upload never looks finished.

**[0.6.1 Beta · Build 21](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)** is the latest published pre-release. It improves upload receipt checks, distinguishes menu states and introduces reversible archived notices. [0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) remains available. In-flight network interruption, denied Keychain and separate tenant-host testing remain on the Beta roadmap.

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

## [0.6.0 Beta — Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) ✅ Released October 13, 2026

Version 0.6.0 supports up to **three concurrent Halley document operations**, each with an independent UUID, protected RTF, Microsoft Word close tracker and upload. PRs #21–25 were merged, with published-release documentation completed in PR #26.

### Implemented and author-verified on Apple Silicon Mac mini

- [x] Independent `halley://` requests, serialized Word queries, rapid and out-of-order closes, fourth-request rejection and unrelated open Word documents.
- [x] Bounded AppleScript `-1700/-1712` handling that never treats errors as a confirmed document close.
- [x] Force-quit Word while two RTFs are active: local copies preserved and manual recovery successful. Mac sleep/wake with two active operations.
- [x] Post-restart local recovery menu for protected pending, uncertain and missing-manifest RTF copies.
- [x] For **new** operations, `UUID/host/nrec` stored in macOS Keychain with a monotonic `prepared → attempted` marker before any POST; explicit original-operation “Invio manuale” only if no upload was attempted, with two Word CLOSED checks.
- [x] No automatic retry after uncertain uploads; silent native success notification only after HTTP `200 + OK`, with existing error dialogs retained.
- [x] Author-tested offline checks, Build 20 DMG installation and updated confirmation dialogs; [installer and checksums](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) published.

**Known limit:** local copies created before protected Keychain operation tracking can be recovered as RTF files only, not as their original remote operations. Version 0.6.0 remains Beta; macOS 12.0 is the declared deployment target, not a verified runtime compatibility guarantee for every macOS 12+ version.

## 0.6.x — Reliability, compatibility and UI polish

Historical. Open reliability tests are listed under “Current status”; compatibility stays in [issue #3](https://github.com/tiertoast/HalleyMac/issues/3).

### [0.6.1 Beta · Build 21](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta) — released October 13, 2026 ✅

**Published and verified on GitHub:** [PR #29](https://github.com/tiertoast/HalleyMac/pull/29) (features) and [PR #30](https://github.com/tiertoast/HalleyMac/pull/30) (Build 21 packaging) are merged. Annotated `v0.6.1-beta` targets `cc5aa4e14406d7efdb6128c2a078e7677e2a8d25` and the [GitHub pre-release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta) has the DMG, checksum and notes. The author confirmed six offline suites, macOS compilation, normal upload, loss of network **before** Word closes, independent menu counts, Light/Dark layout, reversible archived notices and refreshed menus after cleanup. [Beta test plan and limitations](TESTPLAN_0.6.1.md).
- [x] **Disconnect before Word closes:** protected RTF, uncertain outcome and no automatic retry (author-tested), plus offline transport/status/ACK error tests.
- [ ] **Loss of network during an in-flight POST:** distinct targeted experiment still outstanding; retain RTF/`attempted` and never retry without verification.
- [ ] **Denied or locked Keychain:** safely refuse unprotected transfers, keep the RTF and audit stale Keychain records.
- [ ] **Crash/restart around the upload attempt:** verify no duplicate uploads and no false confirmation before and after `attempted`.
- [x] **Several browsers on one Halley tenant/host:** author-tested 2–3 concurrent documents with separate logins in different browsers.
- [ ] **Two distinct Halley tenants/hosts:** verify host/nrec isolation across separate authorized hosts if access to another tenant is available; offline tests already cover tenant separation.

- [x] **23:50 reminder (0.6.1):** at most one silent notice a day, only during active unsent Word edits, with an independent Preferences toggle. **Offline policy tests passed; actual 23:50 delivery still unverified.** No forced upload.
- [x] **Session status and local copies (0.6.1):** separate editing/review counts, reversible notice archiving, timestamped local copies, refresh after Delete all and an opt-out for the Archived copies submenu without deleting RTFs.

### Subsequent refinement — 0.6.2+
- [ ] **Expired operation and midnight web-session reset:** the author reports that Halley web resets sessions at **00:00** and requires re-login. Never assume that an old nrec is still valid or retry an uncertain POST; investigate with dummy documents.
- [ ] **macOS/Word/browser matrix**, VoiceOver, keyboard, Light/Dark, increased contrast and reduced transparency.
- [ ] **Optional Liquid Glass after design review only:** the decorative glass surface around Preferences buttons was removed at the author's request. Future selective use on macOS 26+ must preserve a native AppKit fallback on macOS 12–25.
- [x] ~~Native failure notifications~~: evaluated and dropped (see “Current status”). Privacy-preserving logs without tenant hostnames, nrec or act titles kept.
- [ ] Evaluate Developer ID signing and Apple notarization while maintaining local source builds.

## [0.7.x — Digital signature feasibility](https://github.com/tiertoast/HalleyMac/issues/5) ✅ superseded by 0.8
- [x] Windows workflow studied on authorized test documents.
- [x] Middleware: OpenSC with Signum, isolated PKCS#11 worker.
- [x] Attached CAdES and return to Halley with the same multipart as the Windows plugin.
- [x] PIN never stored or logged; signing kept separate from document editing.

## 1.0 — Internal stable release
- [ ] Regression tests and recovery procedures complete.
- [ ] Accessibility, privacy review and documented installation/update/rollback.
- [ ] Release quality assurance approved for the intended internal use.

Digital signature integration is **not** a condition for 1.0; schedule it independently if it requires vendor support.
