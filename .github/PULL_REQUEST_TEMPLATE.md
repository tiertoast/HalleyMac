## Scope / Obiettivo

Describe what changed and why. / Descrivi cosa cambia e perché.

## Local validation / Verifiche locali

- [ ] Offline Build26 regression: `bash scripts/test_daily_build26.sh /tmp/halley-build26-tests`
- [ ] `bash -n build.sh install.sh scripts/build_dmg.sh`
- [ ] Complete Build26 source packaging per [`docs/BUILD_26.md`](../docs/BUILD_26.md) if signing or packaging changed (`build.sh` alone is insufficient)
- [ ] Word/Halley test using an **authorized dummy document** if upload/monitoring changed.
- [ ] DMG build and Finder check if packaging changed.
- [ ] Docs/roadmap updated if behavior or milestones changed.

## Security, rights, and licensing / Sicurezza, diritti e licenza

- [ ] No live Halley URLs, administrative data, credentials, session logs or proprietary third-party code/assets.
- [ ] The patch preserves host/path checks, uncertain-upload handling and local copy safeguards.
- [ ] I have rights to contribute the included changes. Any external dependencies/assets are identified; see [CONTRIBUTING.md](../CONTRIBUTING.md).
- [ ] I understand that the code is **source-available under PolyForm Noncommercial 1.0.0**, not OSI-defined open source. New third-party contributions require an explicit agreement before inclusion.

**CI:** Local tests only; GitHub Actions workflows have been removed by project policy.
