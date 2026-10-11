# Building and distributing HalleyMac

[Italiano](BUILD_WITH_GITHUB_ACTIONS.md) · **English**

## Published release

**HalleyMac 0.5.0 Beta · Build 16** is available from the [official GitHub Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta).

The destination Mac needs **neither Xcode nor GitHub Actions** to install it: download [`HalleyMac-0.5.0-beta-arm64.dmg`](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.0-beta/HalleyMac-0.5.0-beta-arm64.dmg), open it and drag the app to Applications. Release access depends on repository visibility. Once the repository is public, downloads are available without an invitation.

The app is **ad-hoc signed, not Apple-notarized**. macOS may ask for first-run approval in **System Settings → Privacy & Security**. Do not disable Gatekeeper system-wide.

## Recommended: local build

With **Xcode** and an appropriate Swift toolchain:

```bash
bash ./build.sh
# dist/HalleyMac.app
```

To compile and install the app to `/Applications` after quitting any running instance:

```bash
bash ./install.sh
```

To build and verify the custom Finder DMG:

```bash
bash ./scripts/build_dmg.sh artifacts
# artifacts/HalleyMac-0.5.1-beta-arm64.dmg
```

The DMG script requires **Python 3.9 or later**, sets up a temporary virtual environment, and installs its dependencies from PyPI. It selects `dmgbuild 1.6.5` on Python 3.9 and `dmgbuild 1.6.7` on Python 3.10+. Packaging uses `tiffutil`, `dmgbuild`, and `hdiutil`, then mounts and validates the resulting volume.

Offline tests:

```bash
xcrun swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

## GitHub Actions: manual runs only

**Pushes and pull requests do not trigger automatic macOS builds.** This avoids consuming macOS runner minutes on every repository change.

If your GitHub Actions budget permits, two **manual-only** workflows are available:

- **Verify HalleyMac 0.5.1 Beta (manual)**: tests, app compilation, ZIP and DMG. Start through **Actions → Verifica HalleyMac 0.5.1 Beta (manuale) → Run workflow**.
- **Build HalleyMac macOS**: produces a ZIP from a chosen tag. Start via **Actions → Build HalleyMac macOS → Run workflow**, specifying a tag such as `v0.5.0-beta`.

Temporary Actions artifacts can expire. Distribute a verified release through **GitHub Releases** instead: attach the locally produced DMG without running a cloud build.

**Compilation alone does not test the real Word/Halley round trip.** Follow the [regression checklist](TESTPLAN.en.md) before publishing updates.

Build 17 is already merged into `main`; the 0.5.1 Release will follow the publication-readiness checks. Local builds embed [LICENSE](../LICENSE) and [NOTICE](../NOTICE) in the app for DMG recipients.

Do not commit or upload administrative documents, credentials, sensitive network logs, or proprietary third-party software to the repository or artifacts.
