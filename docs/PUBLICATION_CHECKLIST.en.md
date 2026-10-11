# Public repository and 0.5.1 Release — Checklist

[Italiano](PUBLICATION_CHECKLIST.md) · **English**

This checklist covers making HalleyMac publicly visible and shipping **0.5.1 Beta · Build 17** without triggering GitHub Actions.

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

- [ ] **Settings → General → Danger Zone → Change repository visibility → Public**, only after finishing the audit.
- [ ] In **Settings → Rules → Rulesets**, apply a `main` ruleset: require PRs, block force pushes/deletions, no required approvals for a single maintainer, and no required checks without CI.
- [ ] Review available security features and, where offered, enable secret scanning, push protection and **Private Vulnerability Reporting**.
- [ ] Check public unauthenticated access to README, [LICENSE](../LICENSE), [NOTICE](../NOTICE) and the unofficial-project disclaimer.

## Tag and GitHub Release

- [ ] Create annotated **`v0.5.1-beta`** on `main` **after** merging the licensing files.
- [ ] Publish a GitHub **Pre-release** titled **HalleyMac 0.5.1 Beta — Build 17**, using the [draft release notes](RELEASE_0.5.1.md).
- [ ] Upload the **new DMG built with the license files** and `DMG_SHA256SUMS.txt`. Never upload real administrative documents, configuration or logs.
- [ ] Verify downloads, SHA-256 hash, source access, `Required Notice` and canonical license URL.
- [ ] Keep the old `v0.5.0-beta` tag untouched. If needed, update only the older **release description** to point to current licensing terms.

> A public repository under a noncommercial license is *source-available*, not OSI-defined open source. GitHub forking does not itself grant commercial-use permission.
