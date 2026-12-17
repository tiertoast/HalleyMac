<div align="center">
  <p><img src="docs/assets/halleymac-readme-icon.svg" alt="HalleyMac — the comet" width="182" height="182"></p>
  <h1>HalleyMac</h1>
  <p><strong>Italy's municipal management software, on the Mac too.</strong></p>
  <p>An unofficial macOS client for <strong>Halley</strong>, the web software of Italian municipalities and local authorities:<br>
  Word document editing and digital signatures, from the menu bar.</p>
  <p>
    <a href="LICENSE"><img alt="License: PolyForm Noncommercial 1.0.0" src="https://img.shields.io/badge/license-PolyForm%20NC%201.0.0-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="docs/BUILD_26.md"><img alt="Built with Swift and AppKit" src="https://img.shields.io/badge/built%20with-Swift%20%2B%20AppKit-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="#requirements"><img alt="macOS 12+, signing macOS 13+" src="https://img.shields.io/badge/platform-macOS%2012%2B-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="#requirements"><img alt="Apple Silicon and Intel" src="https://img.shields.io/badge/architecture-Apple%20Silicon%20%7C%20Intel-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
  </p>
  <p>
    <a href="https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta"><img alt="Release 0.8.2 Beta Build 35" src="https://img.shields.io/badge/release-0.8.2%20Beta%20%7C%20Build%2035-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="docs/SIGNUM_MIGRATION_0.8.md"><img alt="CAdES signing with PKCS#11" src="https://img.shields.io/badge/signing-CAdES%20%C2%B7%20PKCS%2311-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
  </p>
  <p><strong><a href="https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta">Download HalleyMac 0.8.2 Beta — Build 35</a></strong><br>
  <a href="docs/ROADMAP.en.md">Roadmap</a> · <a href="CHANGELOG.en.md">Changelog</a> · <a href="docs/BUILD_26.md">Building</a> · <a href="README.md">Italiano</a></p>
</div>

---

## What it is

**Halley** is a suite of management applications for Italian local government, developed by **Halley Informatica**, a software company based in Matelica (MC), founded in 1979 and active nationwide. Municipalities, unions of municipalities and other local bodies use it in the browser for records (protocollo), acts and resolutions, accounting, local taxes and their other services. Some tasks, such as editing a text in Word or digitally signing a document, go through a local plugin built for Windows.

**HalleyMac** plays that role on macOS. It lives in the menu bar and answers the `halley://` requests Halley sends from the browser. It does two separate things:

- **Editing documents in Word.** When you open a text for editing in Halley, HalleyMac downloads it and opens it in Microsoft Word. When you close the document, it sends the saved file back to Halley.
- **Digital signatures.** When you sign one or more documents in Halley, HalleyMac opens its own window: pick the token certificate, confirm the PIN, and the signed files (`.p7m`, CAdES) go back to Halley.

> Independent project: HalleyMac is neither affiliated with nor supported by Halley Informatica. “Halley” is named only to identify the software HalleyMac works with.

## Current version: 0.8.2 Beta · Build 35

Universal app for Apple Silicon and Intel. New since 0.8.1: one signature at a time without leaving Halley waiting, a «Ricevuto da Halley» receipt in the signatures menu, a new-version notice (can be turned off) and more private diagnostics. [Full changelog](CHANGELOG.en.md).

> **Testing:** Word editing and signing tested by the developer with Halley Cloud on an Apple Silicon Mac mini and on an Intel Mac, with a real token: single signature, long wait before confirming and multi-file signing. Ad-hoc signed, not notarized.

## Features

### Word editing
- Opens the document in Microsoft Word and uploads it automatically on close, even if unchanged.
- Up to **3 documents at once**, each tracked independently.
- Protected local copies: if Word quits badly, the upload fails or HalleyMac restarts, the document stays recoverable and can be sent manually from the menu. An upload with an uncertain outcome is never repeated on its own.
- Silent notification when Halley confirms receipt; 23:50 reminder if a document is still open.

### Digital signatures
- **CAdES** (`.p7m`) signatures with a smart card or token through **OpenSC**, using the signing engine of [Signum](https://github.com/tiertoast/Signum).
- One window for certificate, PIN and “Firma e carica” consent; the PIN typed in Halley is reused and never stored.
- **Co-signing** of already signed documents.
- **Signing several files at once** (up to 10): one confirmation, sequential signatures, a single upload to Halley.
- Every signature is verified before upload; a copy stays in the «Firme CAdES recenti» menu.

### App and privacy
- Menu bar comet showing the work state; Light, Dark or Automatic appearance; VoiceOver and keyboard support.
- Requests accepted only from the authority's own domain (`name.halleyas.com`) and only over HTTPS.
- Local copies cleaned up after 1, 7 or 30 days (or never), only for documents Halley confirmed.
- Diagnostic log without addresses, document names or PINs.
- A menu notice when a new version is out on GitHub, checked at most once a day; it can be turned off in Preferences.

## Requirements

- **Apple Silicon or Intel** Mac with macOS 12 or later; **macOS 13 or later** for signing.
- **Microsoft Word for macOS**, for document editing.
- For signing: a smart card or token with its reader and **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** installed in `/Library/OpenSC`, matching the Mac's architecture (the official installer is universal).
- Authorized access to a Halley environment.

## Installation

1. Download the DMG and `DMG_SHA256SUMS.txt` from the [0.8.2 Beta release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta) and check them with `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Close any Halley documents open in Word and quit the previous HalleyMac.
3. Drag **HalleyMac** to **Applications** and launch it. macOS may ask for approval in **System Settings → Privacy & Security** on first launch, as the app is not notarized: do not turn Gatekeeper off.
4. Allow HalleyMac to control Word when macOS asks.
5. To sign, install OpenSC and plug in the token before starting the signature in Halley.

## How to use it

**Editing a document:** start editing the text in Halley. It opens in Word: edit it, **save it with “Save”** (not “Save As”) and close it. HalleyMac sends it back to Halley. If something goes wrong, use «Invia documento salvato a Halley…» in the comet menu.

**Signing:** in Halley select one or more documents, choose `p7m (CAdES)`, type the PIN and confirm. In the HalleyMac window check the certificate and documents and press «Firma e carica».

An `OK` from Halley confirms receipt; for important acts still check the result in Halley, and with an uncertain outcome check **before** trying again.

## Development

`build.sh` alone builds an app without the signing engine: the full build needs Signum at the pinned commit and the native dependencies, via `scripts/build_signum_0.8.py`. Instructions, tests (`scripts/test_all.sh`, arm64 and x86_64) and rollback are in [docs/BUILD_26.md](docs/BUILD_26.md) (Italian). Builds are local only; offline tests also run on GitHub for every pull request (arm64 only).

## License

HalleyMac is **source-available** under **[PolyForm Noncommercial 1.0.0](LICENSE)**, with a [copyright notice](NOTICE); it is not OSI open source. Noncommercial uses allowed by the license are permitted, including use by public bodies. **Commercial use requires written permission** from the rights holder. Third-party names and marks belong to their owners.

## Support and documentation

- Problems and proposals: [GitHub Issues](https://github.com/tiertoast/HalleyMac/issues/new/choose), after checking the [roadmap](docs/ROADMAP.en.md). Vulnerabilities: [private report](SECURITY.en.md).
- [Changelog](CHANGELOG.en.md) · [Roadmap](docs/ROADMAP.en.md) · [Test plan](docs/TESTPLAN.en.md) · [Contributing](CONTRIBUTING.en.md) · [Support](SUPPORT.md) · [Code of conduct](CODE_OF_CONDUCT.md)
- Release notes: [0.8.2](docs/RELEASE_0.8.2.md) · previous: [0.8.1](docs/RELEASE_0.8.1.md) · [0.6.1](docs/RELEASE_0.6.1.md) · [0.6.0](docs/RELEASE_0.6.0.md) · [0.5.2](docs/RELEASE_0.5.2.md) · [0.5.1](docs/RELEASE_0.5.1_BUILD18.md)

**Privacy:** never post credentials, live `halley://` URLs, real documents, HAR/SAZ captures, certificates or proprietary components in issues or the repository.

**Developed by Andrea Oregioni · [@tiertoast](https://github.com/tiertoast)**
