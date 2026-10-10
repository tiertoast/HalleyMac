# Changelog

## [0.5.0-beta] — Development preview (not released)

- Original blue/purple comet icon and monochrome menu bar symbol.
- Redesigned two-panel About with approved comet artwork, expanded blue/purple space backdrop, subtle animation and Reduce Motion support.
- Styled drag-to-Applications DMG (Retina cosmic Finder background) alongside the ZIP distribution.
- Persistent Automatic / Light / Dark appearance preference for menus, About and Preferences.
- Retention settings (1/7/30 days or never) and confirmed-only manual cleanup.
- Persistent session metadata and SHA-256 comparison against the uploaded document.
- Preserve unknown, pending, uncertain, legacy and post-upload modified copies.
- Automated build and offline tests; manual Word/Halley regression testing still required.

## [0.4.6-beta] — 2026-10-09

- Support direct `*.halleyas.com` tenants without maintaining a municipality list.
- Keep requests and uploads bound to the same originating host and document environment.
- Microsoft Word AppleScript compilation no longer requires Word on CI runners.
- Verified manual edit/save/close/upload on two distinct authorized tenants using one Mac and browser sequentially.
- The independent client remains unofficial and in Beta; parallel document operations still need testing.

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
