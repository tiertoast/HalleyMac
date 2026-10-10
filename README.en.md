# HalleyMac

**Unofficial macOS companion for Halley web applications** — experimental, private-source Beta.

> **Current baseline: 0.4.6 Beta.** The application was successfully tested with authorized draft documents in two different Halley environments. This is an independent project and is not an official Halley product. It is not ready for general distribution.

> **Development preview: 0.5.0 Beta** is available in [feature/0.5-ui](https://github.com/tiertoast/HalleyMac/pull/8). Version 0.4.6 is still the last release validated with Word and Halley. The preview adds comet branding, native menus, About, Preferences, and protected local-document cleanup. Manual 0.5 testing is still pending.

## What it does

- Receives the `halley://` custom URL used by the Halley web application.
- Validates the instruction file and retrieves the RTF document over HTTPS.
- Opens the document in Microsoft Word for macOS.
- Detects the closure of that **specific document**, even with no changes, then uploads the local RTF.
- Keeps a manual upload option if the Word monitor cannot finish the workflow.

**Scope:** HalleyMac recognizes direct subdomains matching `tenant.halleyas.com` without a fixed list of municipalities. Instruction downloads and uploads remain bound to the same host and validated document paths. Compatibility with every Halley deployment is not guaranteed.

## Requirements

- macOS and Microsoft Word for Mac; the exact compatible macOS/Word matrix is still being tested.
- Xcode with a matching Swift toolchain and macOS SDK.
- Access to the authorized Halley environment.
- macOS permission to automate Word when prompted.

## Build and install

Clone or download this repository, close any running HalleyMac instance, and run in the project directory:

```bash
bash ./install.sh
```

This builds from source and installs `/Applications/HalleyMac.app`, registering the `halley://` URL handler. It may request administrator credentials. Do not disable Gatekeeper globally. The build uses an ad-hoc signature and is **not notarized** by Apple.

To build only:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer bash ./build.sh
```

## Development tests (offline)

```bash
swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

To check the Word monitor on a Mac, without contacting Halley:

```bash
./test-word-monitor.sh
```

## Operational notes

- Save changes **to the original RTF**, not via “Save As”, before closing the document. Closing without modifications also uploads the original RTF.
- An HTTP `OK` is a server receipt; verify persisted document contents in the web interface if an operation is important.
- If an upload has an uncertain result, check Halley before retrying to avoid duplicate submissions.
- Local temporary RTF documents may contain confidential material. Handle and delete them according to your organization's policies.
- Diagnostics use a fixed event vocabulary; do not attach HAR/SAZ recordings or source documents to issues.

## Repository / roadmap

- [Roadmap](docs/ROADMAP.md)
- [Mac mini / MacBook test checklist](docs/TESTPLAN.md)
- [Security and reporting guidance](SECURITY.md)
- [Changelog](CHANGELOG.md)

No license is currently granted for redistribution. Do not copy or publish third-party Halley/Bit4id binaries, installers, logs, certificates, or administrative documents in this repository.
