# Build HalleyMac using GitHub Actions

## HalleyMac 0.5.0 Beta — DMG preview

The development workflow [Verify HalleyMac 0.5 Beta](../.github/workflows/verify-0.5.yml) runs on Apple Silicon macOS and publishes **two artifacts**: `HalleyMac-0.5.0-beta-preview-arm64` (ZIP) and `HalleyMac-0.5.0-beta-installer-arm64` (styled DMG). Open the latest successful workflow run, download the **DMG artifact**, extract the GitHub artifact ZIP, then double-click the `.dmg` file. Drag HalleyMac to the **Applications** alias inside the Finder window.

The DMG uses a Retina space-themed background and is generated through `dmgbuild` and `hdiutil`. CI mounts the output to check the app, Applications symlink, background resources and Finder metadata, but the actual Finder presentation still needs visual verification on a Mac. The app is ad-hoc signed and not Apple-notarized. Do not disable Gatekeeper globally.

[Italiano](BUILD_WITH_GITHUB_ACTIONS.md) · **English**

You do **not** need Xcode on the destination Mac when you download a GitHub Actions build.

1. Open **Actions → Build HalleyMac macOS** in the private repository.
2. Select **Run workflow**, keep branch **main**, and set `version` to `v0.4.6-beta`.
3. Start the workflow and wait for a successful run.
4. Open the completed run and download `HalleyMac-v0.4.6-beta-macOS-arm64` under **Artifacts**.
5. Extract the GitHub artifact archive, then extract `HalleyMac-v0.4.6-beta-macOS-arm64.zip`.
6. Quit any running HalleyMac instances and copy `HalleyMac.app` to `/Applications`.
7. Launch it from Applications and allow Microsoft Word automation if macOS asks.

The workflow compiles on an Apple Silicon macOS runner. The app is ad-hoc signed and **not** notarized by Apple. Gatekeeper may require an explicit approval in **System Settings → Privacy & Security**. Do not disable system-wide security protections.

The selected tag determines the source code used for the build; the workflow itself is stored on `main`. Keep a tag for each verified stable version.

Do not add administrative documents, credentials, or network captures to the repository. The workflow publishes the built app and its SHA-256 checksum only. Artifacts expire after 30 days.

**Note:** CI compilation does not test the actual Microsoft Word and Halley integration. Run the manual checks in [TESTPLAN.en.md](TESTPLAN.en.md) before relying on an update.
