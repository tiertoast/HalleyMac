# Roadmap

The **0.4.6 Beta** workflow is the frozen functional reference. UI work must not change protocol behavior without dedicated regression tests.

## 0.5.0 — Identity and native macOS UX (preview)
- [x] Original blue/purple comet app icon and monochrome menu bar template.
- [x] Clear menu with Ready / Editing / Uploading / Needs attention states.
- [x] Compact static two-panel About (700 × 420 pt), author/version on the left and centered approved comet over a nebula on the right.
- [x] Compact 600 × 400 pt DMG installer: HiDPI space background, rounded reference arrow, app/Applications aliases; user visual verification pending.
- [x] Preferences for document retention: 1/7/30 days or never.
- [x] Persistent session state, safe cleanup restricted to acknowledged files, with SHA-256 verification.
- [x] Legacy, pending and uncertain copies remain protected; cleanup paused while Word runs.
- [x] Appearance preference: Automatic / Light / Dark (Automatic by default), menu/windows update without restart.
- [ ] Complete manual Word / Halley regression tests on macOS.
- [ ] Review accessibility / VoiceOver behavior.


## 0.5.1 — Notifications
- [ ] Optional upload-success notification using macOS notifications.
- [ ] Actionable error notifications, without confidential names or document content.
- [ ] Keep the manual upload option.

## 0.6.0 — Reliability / multi-device tests
- [ ] Mac mini and MacBook test matrix and supported environments.
- [ ] Handle concurrent/overlapping edit requests safely (currently Beta has one pending upload).
- [ ] Recover from Word crash, network loss, reboot and uncertain response without duplicate uploads.
- [ ] Temporary document lifecycle and configurable retention.
- [ ] Safe configuration for multiple authorized Halley environments; never widen allowlists silently.
- [ ] CI testing, developer onboarding, package/signing/notarization strategy.

## 0.7.x — Digital signature feasibility (research, separate module)
- [ ] Observe original Windows signature workflow with authorized dummy documents.
- [ ] Confirm smart-card/Bit4id middleware compatibility on the target macOS versions.
- [ ] Determine PDF/CAdES/PAdES contracts and secure round-trip to Halley.
- [ ] Never store PINs or private keys; isolate signing from document editing.

## 1.0 — Internal stable release
- [ ] Regression tests and recovery procedures complete.
- [ ] Accessibility, privacy review and documented installation/update/rollback.
- [ ] Release quality assurance approved for the intended internal use.

Digital signature integration is **not** a condition for 1.0; schedule it independently if it requires vendor support.
