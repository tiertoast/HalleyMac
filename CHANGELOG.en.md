## [0.4.6-beta] — 2026-10-09

- Support direct `*.halleyas.com` tenants without maintaining a municipality list.
- Keep requests and uploads bound to the same originating host and document environment.
- Microsoft Word AppleScript compilation no longer requires Word on CI runners.
- Verified manual edit/save/close/upload on two distinct authorized tenants using one Mac and browser sequentially.
- The independent client remains unofficial and in Beta; parallel document operations still need testing.

# Changelog

## [0.4.5-beta] — 2026-10-09

First verified functional Beta baseline for a single authorized Halley deployment.

- Added native handler for `halley://` on macOS.
- Added validation and retrieval of the temporary instruction file and RTF document.
- Recreated the initial server acknowledgment protocol.
- Added Word integration, document-close monitoring and automatic RTF upload.
- Automatic completion works when the document is saved with changes or closed unchanged.
- Kept manual upload fallback and sanitized event-based diagnostics.
- Removed the debug “Open in Word” confirmation; Word opens directly.

**Validation:** the user confirmed the edited and unchanged-document workflows on a Mac mini. Compatibility across machines/Word versions and error recovery remain Beta testing work.
