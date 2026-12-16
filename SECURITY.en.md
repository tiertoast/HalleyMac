# Security and privacy

HalleyMac is an **unofficial Beta client**. 0.8.1 (Build 34) integrates Signum/OpenSC CAdES signing and return to Halley, tested by the developer on Apple Silicon; signing with a real token on Intel is not yet tested. It is not an integration supported by Halley Informatica.

## Safe reporting

When reporting a bug, include the HalleyMac version, macOS/Word versions, and sanitized diagnostic event names only. **Never** include session cookies, authorization tokens, live `halley://` URLs, instruction-file contents, real RTF documents, certificates, private keys, PINs, HAR/SAZ exports or system network captures. If a secret is exposed, revoke/rotate it.

The PIN comes from Halley (the one typed in the web app) or from the native window, stays in memory only and reaches the bridge over an anonymous pipe, without intentional storage in files, logs, URLs or Keychain; it is cleared when signing ends, multi-file signing included. Preserve the isolated PKCS#11 worker, CMS verification and anti-resend safeguards. Wiping every Swift in-memory PIN copy cannot be guaranteed; OpenSC is not bundled and must be installed separately, matching the Mac's architecture. [Details](docs/SIGNUM_MIGRATION_0.8.md) (Italian).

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
