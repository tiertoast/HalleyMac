# Public repository and HalleyMac Releases — Checklist

[Italiano](PUBLICATION_CHECKLIST.md) · **English**

**Current release: [0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)**, published with DMG and SHA-256 checksum. 0.5.1 Beta Build 18 remains available as the prior release. No GitHub Actions were started.

## 0.5.2 Beta — Build 19 (2026-10-12)

- [x] [PR #17](https://github.com/tiertoast/HalleyMac/pull/17) merged: VoiceOver accessibility, keyboard focus and contrast improvements. Five manual checks confirmed by the author.
- [x] [PR #18](https://github.com/tiertoast/HalleyMac/pull/18) merged: `CFBundleShortVersionString=0.5.2`, `CFBundleVersion=19`, distinct DMG and arm64/macOS `minos 12.0` packaging guard.
- [x] Author-reported final build, DMG installation, accessibility and Word/Halley workflow QA on an Apple Silicon Mac mini with macOS 27.0.1.
- [x] [Release v0.5.2-beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) published with [bilingual notes](RELEASE_0.5.2.md), `HalleyMac-0.5.2-beta-build19-arm64.dmg` and `DMG_SHA256SUMS.txt`.
- [x] GitHub asset metadata confirms DMG SHA-256 `4b1d5a3237ef2351e1ed13f167311471be1305192952dfa996eea556f491b19b`; author confirmed local checks. No independent second download was made.
- [ ] Practical macOS/Word/browser coverage beyond the tested environment remains in scope for 0.6.0.

## Build 18 corrective release — 2026-10-12

- [x] [PR #15](https://github.com/tiertoast/HalleyMac/pull/15) merged to `main`, commit `46777b2fe3ba9c2d8d8ac593dff35b6ad5d8c998`: explicit arm64 macOS 12.0 target with Mach-O build and packaging guards.
- [x] App remains version **0.5.1**, with `CFBundleVersion` **18**.
- [x] Build, ad-hoc signature, installation from DMG and Word/Halley workflow verified on Apple Silicon Mac mini running **macOS 27.0.1**, with Mach-O `minos 12.0`.
- [x] [GitHub pre-release v0.5.1-beta.1](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) published with Build 18 DMG and checksum. GitHub DMG SHA-256: `6cfc016db76de293b4a64279a8f74658ace7978f72381869083722e31840d7be`.
- [x] [Bilingual formatted Build 18 release notes](RELEASE_0.5.1_BUILD18.md) prepared for the GitHub Release description.
- [x] Build 18 GitHub Release uses the complete bilingual notes; earlier 0.5.0 and Build 17 Release pages were retired while retaining historical Git tags.

## Before switching visibility

- [x] Unmodified [PolyForm Noncommercial 1.0.0](../LICENSE) official text.
- [x] [NOTICE](../NOTICE) with `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
- [x] Bilingual README, security policy, changelog, roadmap, contribution guidance and build documentation.
- [x] The author confirmed the work is **personal, independent and not commissioned**. Current tracked files were reviewed (original code/artwork, no tracked administrative documents). The author remains responsible for clearing any third-party rights before publication.
- [x] **Manual review of historical files, branches and tags** reported successful by the author on 2026-10-11. Gitleaks also returned “no leaks found”. Neither tool-based nor manual review guarantees zero residual risk.
- [x] Full-history [Gitleaks](https://github.com/gitleaks/gitleaks) scan (`gitleaks git --log-opts="--all" --redact .`): **“no leaks found”**, as reported by the author on 2026-10-11. **Manual review of historical filenames/content is still required**: automated scanning cannot find every sensitive item. Never post secrets in Issues or reports.
- [ ] Review **Settings → Actions → General** and keep workflows set to `workflow_dispatch` only; explicitly review workflow and fork Pull Request permissions.

## Prepare the final Build 17

- [x] [PR #10](https://github.com/tiertoast/HalleyMac/pull/10) merged into `main`. Before tagging, update the local clone using `git switch main && git pull --ff-only origin main`.
- [x] Offline tests, shell checks, local build and Word/Halley regression were completed and confirmed by the author. No GitHub Actions run was triggered.
- [x] Local rebuild using `bash ./build.sh` confirmed on the licensing branch before merge; `LICENSE` and `NOTICE` included in the app.
- [x] DMG regenerated and validated locally on the same code merged into `main`, with both license files included.
- [x] Ad-hoc signing, installation, standard mounted-volume icon, Finder artwork, notifications ON/OFF and authorized Word/Halley workflow verified by the author.
- [x] About HalleyMac copyright, PolyForm name, license button and Light/Dark layout were locally verified by the author.

## GitHub visibility and protections

- [x] **Repository visibility:** Public (verified on GitHub, 2026-10-11).
- [x] Active **`Protect main`** ruleset: PR required, force pushes and deletions blocked, 0 required approvals and no required status checks.
- [ ] Review available security features and, where offered, enable secret scanning, push protection and **Private Vulnerability Reporting**.
- [ ] Check public unauthenticated access to README, [LICENSE](../LICENSE), [NOTICE](../NOTICE) and the unofficial-project disclaimer.

## Tag and GitHub Release

- [x] Annotated **`v0.5.1-beta`** verified on the final Build 17 main commit `fd179c6af726856e45259f1b73d39eb93078e535`.
- [x] Published [GitHub pre-release 0.5.1 Beta — Build 17](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta) with the [release notes](RELEASE_0.5.1.md).
- [x] Both **HalleyMac-0.5.1-beta-arm64.dmg** and **DMG_SHA256SUMS.txt** are uploaded to the pre-release; no real administrative files were attached.
- [x] GitHub reports both downloadable assets and the SHA-256 digest (`eb8df01931e99fe65dc38889d7a2f88c7dc5334ad92623f138329793fcfa4258`); local checksum validated by the author. Required Notice and canonical license URL verified in the Release notes. Direct independent download smoke test not repeated.
- [ ] Keep the old `v0.5.0-beta` tag untouched. If needed, update only the older **release description** to point to current licensing terms.

> A public repository under a noncommercial license is *source-available*, not OSI-defined open source. GitHub forking does not itself grant commercial-use permission.
