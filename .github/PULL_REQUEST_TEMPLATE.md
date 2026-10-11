## Scope / Obiettivo

Describe what changed and why. / Descrivi cosa cambia e perché.

## Local validation / Verifiche locali

- [ ] Offline Swift tests: `xcrun swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests && /tmp/halley-core-tests`
- [ ] `bash -n build.sh install.sh scripts/build_dmg.sh`
- [ ] Local macOS build: `bash ./build.sh`
- [ ] Word/Halley test using an **authorized dummy document** if upload/monitoring changed.
- [ ] DMG build and Finder check if packaging changed.
- [ ] Docs/roadmap updated if behavior or milestones changed.

## Security, rights, and licensing / Sicurezza, diritti e licenza

- [ ] No live Halley URLs, administrative data, credentials, session logs or proprietary third-party code/assets.
- [ ] The patch preserves host/path checks, uncertain-upload handling and local copy safeguards.
- [ ] I have rights to contribute the included changes. Any external dependencies/assets are identified; see [CONTRIBUTING.md](../CONTRIBUTING.md).
- [ ] I understand that the code is **source-available under PolyForm Noncommercial 1.0.0**, not OSI-defined open source. New third-party contributions require an explicit agreement before inclusion.

**CI:** GitHub Actions are **manual-only**; do not trigger them without an explicit decision to spend runner time.
