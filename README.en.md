# HalleyMac

**Current source on `main`: HalleyMac 0.8.0 · Build 26 · arm64 (private Daily Driver).**
CAdES signing uses pinned Signum 0.7 Beta and OpenSC with one HalleyMac window for certificate selection, secure PIN entry and consent to sign/upload. The developer reports successful Build26 signing and return to Halley Cloud. No new public release is published.

The app targets macOS 12; Signum signing requires macOS 13+. The bundle ID remains separate from 0.7. See [Build26 source build, dependencies, tests and rollback](docs/BUILD_26.md) (Italian). Historical release links below refer to 0.6.1, not Build26.


[Italiano](README.md) · **English**

**Independent macOS companion for editing RTF documents in Halley web environments.**

**Latest release: 0.6.1 Beta · Build 21** — [Download DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) · [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt) · [Release notes](docs/RELEASE_0.6.1.md)

**New in 0.6.1:** stricter upload acknowledgment, **independent document status counters**, reversible archived-copy notices, menus refreshed after cleanup, the **23:50 reminder only for unsent Word edits**, and redesigned Preferences.

**Introduced in 0.6.0:** up to **three concurrent Halley documents** and explicit original-operation recovery after app restart if no POST has yet been attempted. [Previous release: 0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta).

> **Compatibility:** Build 21 is for **Apple Silicon**, with a declared minimum of macOS 12.0; not all versions 12+ have been tested. Ad-hoc signed, **not notarized**. Disconnect-before-Word-close QA passed; denied Keychain and a network drop during an in-flight POST still require separate testing.


HalleyMac connects the `halley://` URL scheme to an editing workflow in **Microsoft Word for macOS**. It opens the document, watches for that document to close, and uploads the saved RTF to the Halley environment, **even if nothing was changed**.

> **Unofficial project.** HalleyMac is independently developed and is neither affiliated with nor officially supported by Halley. It is a **Beta** intended for authorized environments; compatibility with every deployment is not guaranteed. The source is licensed under [PolyForm Noncommercial 1.0.0](LICENSE): public availability does not grant commercial-use rights.

## Current features (0.6.1 Beta)

### Halley and Microsoft Word integration

- Native handling of the browser's `halley://` links.
- Validation of instructions and secure RTF retrieval over HTTPS.
- Automatic opening in Microsoft Word.
- Monitoring of **the specific document** being edited; Word and unrelated documents remain open.
- Automatic upload when that document closes, **including unchanged documents**.
- Up to **three independent concurrent document operations**, each with its own RTF, Word close tracker and upload.
- **Restart recovery:** protected local copies and one-shot explicit upload to the original Halley operation if no previous document POST has been attempted, with identity stored in macOS Keychain.
- Manual upload fallback if Word monitoring cannot complete the workflow. Uncertain uploads are never retried automatically.
- Support for direct `tenant.halleyas.com` subdomains without a fixed list of organizations. Instructions, document downloads and uploads must remain on the **same validated host** and allowed paths.

### Native macOS experience

- Custom **comet app icon**, monochrome menu-bar symbol, and **Ready / Editing / Uploading / Needs attention** states.
- Menu-bar controls for automatic upload, local document access, preferences, and event-based diagnostics.
- Persistent **Automatic (follow macOS) / Light / Dark** appearance setting.
- Dedicated **About** and **Preferences** windows, including credits and project link.
- **Improved accessibility:** VoiceOver labels/help, Tab/Shift-Tab focus order, accessible menu-bar status and improved contrast for selected secondary text.
- Custom **drag-to-Applications DMG** installer with a Retina space-themed Finder background and the standard mounted-volume icon.
- **Native macOS upload acknowledgment notifications**, silent and enabled by default, with an opt-out in Preferences (subject to macOS permission).

### Temporary documents and safeguards

- Configurable retention: **1, 7, or 30 days, or Never** (default: 7 days).
- Persistent session-state metadata and **SHA-256** verification against the uploaded document.
- Automatic/manual cleanup limited to acknowledged, checksum-matched copies. Pending, uncertain, subsequently modified, and unclassified copies are protected.
- Separate **“Delete all…”** operation, requiring two confirmations and moving local copies to the Trash. Blocked while Word is running or a Halley operation is active.
- Event-based diagnostic log intended to help troubleshoot without sharing document contents.

## Requirements

- **Apple Silicon Mac**, running **macOS 12.0 or later**.
- **Microsoft Word for macOS**.
- Authorized access to a compatible Halley tenant over HTTPS.
- Permission to automate Word if requested by macOS.

HalleyMac is a **menu-bar app** and normally has no Dock icon. Up to **three simultaneous edits** are supported; interoperability with all Halley installations, simultaneous cross-tenant operation and digital signatures is **not guaranteed** in this Beta.

## Installation

1. Open the [0.6.1 Beta — Build 21 release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta) and download **`HalleyMac-0.6.1-beta-build21-arm64.dmg`** and **`DMG_SHA256SUMS.txt`**. From the same directory, verify using `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Finish and close any active Word/Halley operations, then quit HalleyMac.
3. Open the DMG and drag **HalleyMac** to **Applications**. Replace the previous version if macOS asks.
4. Launch HalleyMac from Applications and allow Word automation when prompted.
5. Use the **comet in the menu bar** for Preferences, About, and the diagnostic log.

**Code signing and Gatekeeper:** the app is **ad-hoc signed, not Apple-notarized**. macOS may require explicit approval under **System Settings → Privacy & Security** on first launch. Do not disable Gatekeeper system-wide.

## How it works

1. Start editing a document in an authorized Halley web environment.
2. The browser hands the `halley://` URL to HalleyMac.
3. HalleyMac validates the request, downloads the RTF, and opens it in Word.
4. Edit and **save the original RTF** (do not use “Save As”), then close that document in Word.
5. HalleyMac detects closure and uploads the saved RTF. If needed, use the menu's **manual upload** command.

An HTTP `OK` confirms server receipt; for important operations, verify the document contents in the Halley web interface. If the result is uncertain, check Halley **before** retrying to avoid duplicates.

## Local development

Building from source requires **Xcode** with an appropriate Swift toolchain and macOS SDK. From the repository root:

```bash
bash ./build.sh
# Output: dist/HalleyMac.app
```

To compile and install to `/Applications`:

```bash
bash ./install.sh
```

To build the DMG locally after compiling (requires Python **3.9+** and PyPI access for isolated dependencies):

```bash
bash ./scripts/build_dmg.sh artifacts
# Output: artifacts/HalleyMac-0.6.1-beta-build21-arm64.dmg
```

Run offline protocol and document-store tests:

```bash
bash ./scripts/test_0.6.1.sh
```

**GitHub Actions runs only when started manually:** pushes and pull requests do not trigger macOS builds. Local builds and packaging consume no GitHub Actions minutes.

## License and copyright

HalleyMac is **source-available**, not OSI-defined open source. The source code and original project artwork are made available under the **[PolyForm Noncommercial License 1.0.0](LICENSE)**, with a [required copyright notice](NOTICE). The license permits specified noncommercial uses, including use by government institutions, and permits modifications and distribution subject to its terms.

**Commercial use is not licensed by default.** A software vendor intending to incorporate, commercialize, or commercially distribute the code needs separate written permission from the copyright holder. Making this repository visible or offering a free DMG grants no additional rights. Contributions by third parties may have their own copyright holders.

HalleyMac is not affiliated with, endorsed by, or supported by Halley. Third-party names and trademarks belong to their owners. This license grants no rights to proprietary third-party software.

## Support and development

To report a problem or propose an improvement, use [GitHub Issues](https://github.com/tiertoast/HalleyMac/issues/new/choose). Review the [open tasks](https://github.com/tiertoast/HalleyMac/issues) and [roadmap](docs/ROADMAP.en.md) before filing a new request. **Never publish credentials, live Halley URLs or actual documents.** Report security concerns through the [private reporting guidance](SECURITY.en.md).

Pull Requests follow the [contribution policy](CONTRIBUTING.en.md); the project is *source-available* under a noncommercial license, not OSI-defined open source.

## Documentation

- [Build 21 release notes](docs/RELEASE_0.6.1.md)
- [Build 20 release notes](docs/RELEASE_0.6.0.md)
- [Build 19 release notes](docs/RELEASE_0.5.2.md)
- [Build 18 release notes](docs/RELEASE_0.5.1_BUILD18.md)
- [Changelog](CHANGELOG.en.md) · [Italiano](CHANGELOG.md)
- [Roadmap](docs/ROADMAP.en.md) · [Italiano](docs/ROADMAP.md)
- [Verification and regression checklist](docs/TESTPLAN.en.md) · [Italiano](docs/TESTPLAN.md)
- [Optional GitHub Actions builds](docs/BUILD_WITH_GITHUB_ACTIONS.en.md) · [Italiano](docs/BUILD_WITH_GITHUB_ACTIONS.md)
- [Security and vulnerability reporting](SECURITY.en.md) · [Italiano](SECURITY.md)
- [PolyForm Noncommercial 1.0.0 License](LICENSE) · [Copyright and notices](NOTICE)
- [Contributing](CONTRIBUTING.en.md) · [Italiano](CONTRIBUTING.md)
- [Publication checklist](docs/PUBLICATION_CHECKLIST.en.md) · [Italiano](docs/PUBLICATION_CHECKLIST.md)
- [Support](SUPPORT.md) · [Community conduct](CODE_OF_CONDUCT.md)

**Privacy:** temporary documents may contain sensitive administrative or personal information. Use authorized accounts and documents only. Do not upload credentials, RTF files, HAR/SAZ captures, certificates, or proprietary Halley/Bit4id components to the repository or issue reports.

**Developed by Andrea Oregioni · [@tiertoast](https://github.com/tiertoast)**
