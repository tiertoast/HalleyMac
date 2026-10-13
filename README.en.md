# HalleyMac

[Italiano](README.md) · **English**

**Independent macOS companion for editing RTF documents in Halley web environments.**

**Latest release: 0.6.0 Beta · Build 20** — [Download DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg) · [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) · [Release notes](docs/RELEASE_0.6.0.md)

**Upcoming release candidate: 0.6.1 Beta · Build 21** — [What's new and known limitations](docs/RELEASE_0.6.1.md). Improves uncertain-upload safeguards, phase-specific document counts, reversible archived-copy notices, the conditional 23:50 Word reminder and native Preferences. **The 0.6.1 DMG is not yet published.**

**What's new in 0.6.0:** up to **three concurrent Halley documents**, separate uploads, and explicit original-operation recovery following an app restart. Minimal session metadata is kept in macOS Keychain; uncertain uploads are never retried automatically. [Previous release: 0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta).

> **Compatibility:** Build 20 has been tested on an Apple Silicon Mac mini. The declared minimum is macOS 12.0, but not all macOS 12+ versions are verified. Ad-hoc signed and not Apple-notarized.


HalleyMac connects the `halley://` URL scheme to an editing workflow in **Microsoft Word for macOS**. It opens the document, watches for that document to close, and uploads the saved RTF to the Halley environment, **even if nothing was changed**.

> **Unofficial project.** HalleyMac is independently developed and is neither affiliated with nor officially supported by Halley. It is a **Beta** intended for authorized environments; compatibility with every deployment is not guaranteed. The source is licensed under [PolyForm Noncommercial 1.0.0](LICENSE): public availability does not grant commercial-use rights.

## Current features (0.6.0 Beta)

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

1. Open the [0.6.0 Beta — Build 20 release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) and download **`HalleyMac-0.6.0-beta-build20-arm64.dmg`** and **`DMG_SHA256SUMS.txt`**. From the same directory, verify using `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Quit any existing HalleyMac instance.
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
# Output: artifacts/HalleyMac-0.6.0-beta-build20-arm64.dmg
```

Run offline protocol and document-store tests:

```bash
xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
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
