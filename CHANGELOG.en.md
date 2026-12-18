# Changelog

## [0.8.2 — Build 36] — December 2026 · in testing, not yet released

- **Faster signing:** the token and certificate search now starts together with the document download instead of waiting for it. The signing component reads the document only once HalleyMac has saved it, with the same checks as before. If the download fails, it stops and the prepared folder is removed.
- **Record already sent:** if Halley gives a signature a record number already used for an earlier upload, the upload stays blocked as before, but the window now says so clearly and asks to repeat the request from Halley. The log records `signature.return.record_already_sent` instead of the generic `signature.return.blocked`.

## [0.8.2 Beta — Build 35] — 17 December 2026 · [Released](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta)

- **New-version notice:** at most once a day HalleyMac checks the GitHub releases and shows a newer one in the menu, which only opens the release page. It sends no HalleyMac or Halley data (GitHub sees the IP address, like any site) and never downloads or installs anything; turn it off in Preferences › Aggiornamenti.
- **Halley receipt:** when Halley answers exactly «ok» to the signature upload, the «Firme CAdES recenti» menu shows «Ricevuto da Halley» instead of «risposta ricevuta». A response that declares an error now stays «Invio incerto» and the signed copy is no longer removed by cleanup.
- **One signature at a time:** if one is already open, a new request is refused before Halley is told, so Halley does not hang waiting.
- **Rejected documents:** if a file to sign is not a valid PDF or `.p7m` envelope, only its shape (size and header type) is kept in the «Istruzioni-firma» log folder, never its content.
- **New bundle id** `io.github.tiertoast.halleymac` instead of the prototype name: preferences and the last certificate used are carried over on first launch. macOS may ask again for Word automation and notification permissions.
- **Tighter instruction diagnostics:** in the «Istruzioni-firma» folder, key, function and extension names appear only if they are known Halley names; any other name becomes a measure, since it could contain a surname or a number.
- The event log is now `halleymac.log` (formerly `halley-0.5.0.log`, renamed automatically).
- Cleanup: removed prototype compile flags, 19 scripts from builds 0.7–26 and build-machine paths from the binaries; bundle verification now rejects them.

## [0.8.1 Beta — Build 34] — December 2026 · first release with digital signatures

- **Halley no longer times out while signing:** the gestionale waits about 20 seconds for the plugin, then asks «ripetere la richiesta?» (repeat the request?). HalleyMac now tells Halley right away that it has taken the signing request, as it already does for Word, and the page waits until the `.p7m` arrives. Tested on Apple Silicon and Intel with a single signature after a long wait and multi-file signing; co-signature from a second token on Apple Silicon.
- The log records the announcement outcome (`signature.start_post.ok` / `.failed`); signing continues either way.
- **Signing several files from the gestionale:** HalleyMac reads the document list sent by Halley and checks every destination before signing. Certificate and PIN are confirmed once in a single window; documents are signed in sequence (stopping at the first error) and all `.p7m` files go back to Halley in one upload. Up to 10 documents at a time.
- Rejected signing instructions: their structure, without PIN, addresses, names or numbers, is saved in `~/Library/Logs/HalleyMac/Istruzioni-firma/` for diagnosis.
- Co-signing of already signed `.p7m` documents; the PIN entered in Halley is reused.
- Reorganised signing window; clear message and «Riprova» (retry) when no token is connected, without downloading the document again; last used certificate preselected.
- «Firme CAdES recenti» menu (document, date, outcome, Show in Finder, Open in Signum); copies in `Firme-CAdES`, cleaned up according to the retention setting.
- Universal app for Apple Silicon and Intel; XCTest suites for both architectures.
- New Liquid Glass icon (Icon Composer) and updated About window; Keychain items renamed without «prototipo».

## [0.8.0 — Build 26] — 2026-10-30 · Private Daily Driver (not released)

- Pinned Signum 0.7 Beta 14 (`09316e0`) and OpenSC: attached RSA/SHA-256 CAdES, `signingTime`, CMS verification, Halley Cloud return.
- One native HalleyMac certificate/PIN/“Sign and upload” window with no extra Dock icon; one notification on acknowledged completion.
- PIN via anonymous pipe, isolated PKCS#11 worker, single-use consent, anti-resend state, no retry on uncertain outcomes.
- Offline/GUI tests documented and developer-confirmed end-to-end Cloud test; OpenSC portability and hardware/network failures need more testing.
- Source on `main`, arm64, ad-hoc signed, no 0.8.0 GitHub Release. [Build instructions](docs/BUILD_26.md) (Italian).

## [0.6.1-beta] — 2026-10-13 · Build 21 · [Released](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)

- **Fail-closed uploads:** only an expected HTTPS endpoint, HTTP 200 + `OK` and no transport error count as acknowledged; ambiguous failures never automatically retry.
- **Keychain:** `prepared` matching tenant host/operation ID required before upload, with no second POST for `attempted` operations.
- **Clearer menus:** separate editing/review/upload/opening counts and readable uncertain-upload warnings.
- **Protected local copies:** reversible review notices, timestamps and local file fingerprints without false server acknowledgments.
- **Preferences:** toggle the Archived copies section without deleting files; menu refreshed after Delete all and on reopen; refined Light/Dark controls.
- **23:50 reminder:** silent once-per-day alert only for Word documents still awaiting their first upload; no forced midnight POST.
- **Author-reported QA:** offline suites, macOS build, normal uploads, offline-before-Word-close recovery and UI/file management. Mid-flight POST loss, denied Keychain and broader compatibility remain unverified.
- **Published release:** [0.6.1 Build 21 DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg), [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt), and [bilingual notes](docs/RELEASE_0.6.1.md). The annotated tag targets the Build 21 main commit; GitHub's DMG asset metadata reports SHA-256 `8bed2b00f15530a21a2c4d76e3d716ddb29943bf52ab58f9e50fb633ee3d5682`.


## [0.6.0-beta] — 2026-10-13 · Build 20 · [Released](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)

- **Three concurrent Halley documents:** independent UUID sessions, per-document menus, serialized Word monitoring and separate uploads. The fourth request is rejected.
- **Word reliability:** bounded retries for transient AppleScript `-1700`/`-1712`; tested with rapidly saved and out-of-order closed Word files.
- **Protected local recovery:** RTF copies remain available after a force-quit of Word or restarting HalleyMac. Uncertain uploads never retry automatically.
- **Original-operation manual recovery:** new sessions store `host + nrec` in macOS Keychain. The “Invio manuale” action is allowed only before any document POST; the persistent `attempted` flag is set before network transmission.
- **Notifications:** successfully recovered manual uploads use only the existing silent native confirmation; errors still show alerts.
- **Author-tested on Apple Silicon Mac mini:** three documents, capacity, force-quit recovery, sleep/wake, app restart and manual completion of original Halley operations. Targeted network/Keychain and two-tenant stress tests remain pending.
- **Release published:** [Build 20 DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg), [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) and [bilingual release notes](docs/RELEASE_0.6.0.md). Author-verified installed DMG, Word/Halley round-trip and final dialog layouts; annotated version tag points to the Build 20 main commit.



## [0.5.2-beta] — 2026-10-12 · Build 19 · [Released](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)

- **Accessibility (PR #17):** VoiceOver names and help for About/Preferences controls, explicit Tab/Shift-Tab focus order, accessible menu-bar comet status and improved contrast for selected secondary text.
- **Initial QA:** author confirmed successful compilation/launch, VoiceOver, keyboard navigation, Light/Dark themes and Word/Halley regression checks; the code is merged into `main`.
- **Build 19 preparation:** bundle version 0.5.2, build 19, separately named DMG with arm64 macOS 12.0 deployment target checks.
- **Release published:** [Build 19 DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/HalleyMac-0.5.2-beta-build19-arm64.dmg), SHA-256 checksum and [bilingual release notes](docs/RELEASE_0.5.2.md). Author-reported build, installer and Word/Halley tests passed; GitHub Release assets and SHA-256 digests verified.


## [0.5.1-beta.1] — 2026-10-12 · Build 18 · [Released](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1)

- Explicit Swift `arm64-apple-macosx12.0` deployment target, with Mach-O checks that prevent builds and packaging when `minos` disagrees with `Info.plist`.
- Addresses the Build 17 executable's erroneous macOS 27.2 requirement. The corrected test app launches on an Apple Silicon Mac mini running macOS 27.0.1.
- Build number increased to 18, with a distinct DMG filename. Halley protocol, document handling, UI, and licensing remain unchanged.
- **Released:** [Build 18 DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/HalleyMac-0.5.1-beta-build18-arm64.dmg), SHA-256 checksum, and [bilingual release notes](docs/RELEASE_0.5.1_BUILD18.md). DMG-based installation and the Word/Halley workflow passed on the Mac mini.


## [0.5.1-beta] — 2026-10-11 · Build 17 · [Historical release, superseded by Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta)

- Silent macOS notification after the server acknowledges the upload with HTTP `200` and `OK`. Enabled by default; can be disabled in Preferences. Permission requested on first acknowledged upload or explicit opt-in.
- Generic notification without filenames, URLs, document identifiers or administrative data. Uncertain uploads retain existing warnings and manual recovery.
- DMG installer now uses the default mounted-volume icon; the app icon and custom Finder artwork are unchanged.
- Maintenance: extracted notifications and the privacy-filtered event logger from `main.swift`. Sanitized numeric AppleScript diagnostic codes are now recorded.
- Conservative source polish: removed legacy build commentary, clarified component responsibilities, reused the document-directory setting and aligned menu-status text color with Light/Dark appearance.
- **Locally verified**: offline tests, build, DMG, notifications ON/OFF, and Word/Halley workflow. Code merged into `main`; [0.5.1 pre-release published](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta). The upload protocol is unchanged.
- Prepared public source availability under [PolyForm Noncommercial 1.0.0](LICENSE), [NOTICE](NOTICE) and bilingual documentation. LICENSE and NOTICE are included in the distributed app.
- About window now displays copyright and license details and links to the official PolyForm text.

## [0.5.0-beta] — 2026-10-10 · Build 16 · Released

- Original blue/purple comet icon and monochrome menu bar symbol.
- Compact static two-panel About (700 × 420 pt) featuring the approved comet centered within an expanded blue/purple backdrop.
- Styled 600 × 400 pt drag-to-Applications DMG with HiDPI cosmic background and rounded arrow, alongside ZIP distribution.
- Persistent Automatic / Light / Dark appearance preference for menus, About and Preferences.
- Retention settings (1/7/30 days or never) and confirmed-only manual cleanup.
- Persistent session metadata and SHA-256 comparison against the uploaded document.
- Preserve unknown, pending, uncertain, legacy and post-upload modified copies.
- Word/Halley workflow and DMG installation manually validated before publication.
- Published as a [GitHub Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta); local builds and packaging supported, with GitHub Actions manual-only.

## [0.4.6-beta] — 2026-10-09

- Support direct `*.halleyas.com` tenants without maintaining a municipality list.
- Keep requests and uploads bound to the same originating host and document environment.
- Microsoft Word AppleScript compilation no longer requires Word on CI runners.
- Verified manual edit/save/close/upload on two distinct authorized tenants using one Mac and browser sequentially.
- The independent client remains unofficial and in Beta; parallel document operations still need testing.

## [0.4.5-beta] — 2026-10-09

First verified functional Beta baseline for a single authorized Halley deployment.

- Added native handler for `halley://` on macOS.
- Added validation and retrieval of the temporary instruction file and RTF document.
- Recreated the initial server acknowledgment protocol.
- Added Word integration, document-close monitoring and automatic RTF upload.
- Automatic completion works when the document is saved with changes or closed unchanged.
- Kept manual upload fallback and sanitized event-based diagnostics.
- Removed the debug “Open in Word” confirmation; Word opens directly.

**Validation:** edited and unchanged-document workflows were confirmed in an authorized test environment. macOS/Word version compatibility and error recovery remain Beta testing areas.
