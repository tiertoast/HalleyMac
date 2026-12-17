# Contributing to HalleyMac

[Italiano](CONTRIBUTING.md) · **English**

Thanks for your interest. HalleyMac is an independent **source-available** project provided under the [PolyForm Noncommercial License 1.0.0](LICENSE). It is not an official Halley product.

## Issues and suggestions

Reproducible reports, suggestions and documentation improvements are welcome. Use only fictional or anonymized data. **Never post** actual administrative documents, live `halley://` URLs, credentials, tokens, session captures, sensitive network logs or proprietary material belonging to others. For security concerns, follow [SECURITY.en.md](SECURITY.en.md).

## Code and artwork contributions

**Open an Issue before sending a code or artwork Pull Request** and discuss the proposal with the maintainer. Copyright is not automatically assigned or transferred. Contributors must have sufficient rights to share their contributions and disclose their origin and applicable licenses.

To avoid conflicts with potential separately authorized commercial uses, **inclusion of third-party code requires explicit agreement about contribution terms**. Submitting a Pull Request does not automatically allow the maintainer to license another contributor's work commercially. Ownership of the original project does not override other contributors' rights.

## Development standards

- Preserve host/path validation, uncertain-upload warnings and local-document safeguards.
- Do not include proprietary Halley components or third-party middleware without permission.
- Offline tests run automatically on every pull request (GitHub Actions, arm64 only); the Intel suite, the signed build and real Word/Halley checks are run locally.
- Verify application behavior on authorized test environments before merging.
