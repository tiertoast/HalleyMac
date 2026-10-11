# Security and privacy

HalleyMac is an **unofficial Beta client**. Version 0.5.1 (Build 17) has passed offline tests and local trials in authorized environments, but it is not an officially supported Halley integration.

## Safe reporting

When reporting a bug, include the HalleyMac version, macOS/Word versions, and sanitized diagnostic event names only. **Never** include session cookies, authorization tokens, live `halley://` URLs, instruction-file contents, real RTF documents, certificates, private keys, PINs, HAR/SAZ exports or system network captures. If a secret is exposed, revoke/rotate it.

## Boundaries

- Current allowed host and destination paths are specific to the supported Halley cloud environment; do not relax them without reviewing the threat model.
- Documents are stored locally while being edited; they must be handled according to organizational policies.
- The app intentionally does not ingest browser cookies or save credentials.
- Automatic upload requires proof that the specific Word document was opened and then closed and checks the local RTF for stability.
- An uncertain HTTP response is **not** a safe reason to retry blindly. Inspect the Halley record first.
- The ad-hoc code signature is not Apple notarization. Distribution and security review are pending.

## Private vulnerability reports and source availability

When enabled, use **Security → Report a vulnerability** on GitHub for confidential reports. Otherwise, request a private contact method from the maintainer **without posting sensitive details in a public Issue**. Do not publish exploits, credentials or real session captures before establishing a private reporting channel.

Public source availability does **not** authorize access to other Halley environments, extraction of data, or use of proprietary third-party components. Licensing terms for original HalleyMac code are in [LICENSE](LICENSE) and [NOTICE](NOTICE).
