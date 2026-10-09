# Security and privacy

HalleyMac is an **unofficial experimental client**. The initial Beta was tested on an explicitly authorized draft document, not as a general-purpose supported Halley integration.

## Safe reporting

When reporting a bug, include the HalleyMac version, macOS/Word versions, and sanitized diagnostic event names only. **Never** include session cookies, authorization tokens, live `halley://` URLs, instruction-file contents, real RTF documents, certificates, private keys, PINs, HAR/SAZ exports or system network captures. If a secret is exposed, revoke/rotate it.

## Boundaries

- Current allowed host and destination paths are specific to the supported Halley cloud environment; do not relax them without reviewing the threat model.
- Documents are stored locally while being edited; they must be handled according to organizational policies.
- The app intentionally does not ingest browser cookies or save credentials.
- Automatic upload requires proof that the specific Word document was opened and then closed and checks the local RTF for stability.
- An uncertain HTTP response is **not** a safe reason to retry blindly. Inspect the Halley record first.
- The ad-hoc code signature is not Apple notarization. Distribution and security review are pending.

Please keep security reports private to the project maintainer rather than opening issues containing sensitive evidence.
