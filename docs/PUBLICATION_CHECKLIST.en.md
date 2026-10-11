# Public repository and 0.5.1 Release — Checklist

[Italiano](PUBLICATION_CHECKLIST.md) · **English**

This checklist covers making HalleyMac publicly visible and shipping **0.5.1 Beta · Build 17** without triggering GitHub Actions.

## Before switching visibility

- [x] Unmodified [PolyForm Noncommercial 1.0.0](../LICENSE) official text.
- [x] [NOTICE](../NOTICE) with `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
- [x] Bilingual README, security policy, changelog, roadmap, contribution guidance and build documentation.
- [ ] Personally confirm rights to publish original code/artwork, and exclude proprietary Halley code, middleware, actual documents and unauthorized third-party materials.
- [ ] **Audit the full Git history**, including branches, tags, deleted files and earlier commits, for secrets, real tenant URLs, organizational data and confidential documents. The current file tree is not sufficient.
- [ ] Run a **full-history** local scan with [Gitleaks](https://github.com/gitleaks/gitleaks). With Homebrew installed: `brew install gitleaks`; from the repository root run `gitleaks git --log-opts="--all" --redact .`. Automated scanning cannot detect every confidential item; manually inspect historical filenames as well. Revoke exposed credentials and repair history **before** publishing; never paste secrets into Issues or reports.
- [ ] Review **Settings → Actions → General** and keep workflows set to `workflow_dispatch` only; explicitly review workflow and fork Pull Request permissions.

## Prepare the final Build 17

- [ ] Merge these documentation updates into `main`, then update the local clone (`git switch main && git pull --ff-only origin main`).
- [ ] Run `bash -n build.sh install.sh scripts/build_dmg.sh` and the offline tests described in [TESTPLAN.en.md](TESTPLAN.en.md).
- [ ] **Rebuild** using `bash ./build.sh`, which now includes `LICENSE` and `NOTICE` in `HalleyMac.app/Contents/Resources`.
- [ ] Regenerate DMG using `bash ./scripts/build_dmg.sh artifacts`. The script verifies the licensing files in the app bundle.
- [ ] Recheck ad-hoc signature, installation, standard mounted-volume icon, Finder design, silent notifications and an authorized dummy Word/Halley workflow.
- [ ] Open **About HalleyMac** and confirm © 2026 Andrea Oregioni and **PolyForm Noncommercial 1.0.0** are displayed; the **Licenza** button opens the official license, and the layout works in Light/Dark modes.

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
