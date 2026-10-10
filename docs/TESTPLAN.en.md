# Beta manual test plan — Mac mini, MacBook and multi-tenant environments

### Build 16 visual polish check

- DMG (600 × 400 pt): centered geometric “HalleyMac” heading, smooth curved arrow without polygon edges, readable Finder labels against subtle light backgrounds.
- About (700 × 420 pt): approved comet extracted to transparency, no visible square icon patch on the continuous cosmic background; static artwork, test in Light/Dark modes.
- Perform an authorized dummy-document Word/Halley smoke test; protocol changes are not intended.

### 0.5.0 visual QA — two-panel About and drag-to-Applications DMG

- **About:** information on the left, original comet within a blue/purple nebula and faint stars on the right; 700 × 420 pt window, no visible square icon frame.
- **Static graphic:** verify the comet is stationary, centered and fully visible at a medium size; no motion or looping animation.
- **Appearance:** Automatic/Light/Dark changes the information panel only; the nebula is always visible and credits remain legible. Version/build come from Info.plist.
- **DMG:** download the «HalleyMac-0.5.0-beta-installer-arm64» Actions artifact, unpack GitHub's ZIP, open the DMG in Finder. Verify a compact ~600 × 400 pt window with blue/purple cosmic background, HalleyMac title, app and Applications icons, a rounded arrow and no bottom caption.
- Drag to Applications, unmount the image and test the registered `halley://` protocol using an authorized dummy document. The app is **ad-hoc signed, not notarized**; Gatekeeper may require explicit approval in Privacy & Security. Never disable Gatekeeper globally.
- CI checks successful compilation and mount integrity, **not** the visual layout shown by Finder on the destination Mac.


### Requested UI revisions in the preview

- Verify the Finder/About app icon matches the **approved blue/purple comet artwork**, now sourced from `Assets/AppIconApproved_1024.webp` (high-quality 1024px master with SHA-256 verification), not the previously procedurally drawn substitute.
- Check that the Retina menu bar symbol matches the supplied reference (round head, two curved tails) and adapts to light/dark appearances.
- Open About, Preferences and the status menu: **white in Light mode**, native dark surfaces in **Dark mode**, matching macOS in **Automatic**.
- With Word closed and no pending Halley operation, go to Preferences → «Elimina tutto…»: two warnings, exact text `ELIMINA`; the whole document directory is **moved to Trash** and recreated.
- Confirm Delete All is blocked while Word is running or Halley has pending work. Canceling must leave files untouched.
- Automatic cleanup and “Clean acknowledged documents” must **still preserve** unverified sessions.

### Appearance verification — Build 13
1. Check **Preferences → Appearance → Automatic (follow macOS)** is the default.
2. Switch to Dark with About and Preferences already open: both windows and the status menu should update without a restart.
3. Force Light while macOS is in Dark mode: all windows should be white and their text readable.
4. Return to Automatic; change macOS appearance while HalleyMac remains open: menus and windows should track the system.
5. Restart the app and verify the saved preference, and that the monochrome menu bar symbol still adapts correctly.
6. Run an authorized Word/Halley smoke test to rule out regressions.

## HalleyMac 0.5.0 Beta — manual verification before merge

The preview is on `feature/0.5-ui`. **Use authorized dummy documents only.**

1. Check the comet Finder icon and transparent monochrome menu bar symbol in light/dark appearance. HalleyMac is an `LSUIElement` agent and normally has no Dock icon.
2. Open **About HalleyMac**: version 0.5.0 Beta, build 12, Andrea Oregioni, @tiertoast and GitHub link.
3. Open **Preferences**: select 1 / 7 / 30 days / Never; confirm persistence after reopening the window and restarting the app.
4. Open the document directory and verify older 0.4.6 copies have not been deleted.
5. Using an authorized draft, test `halley://`, Word open/save/close, automatic upload and the resulting contents in Halley.
6. With Word running, manual cleanup must be blocked.
7. Quit Word and verify that manual cleanup requires confirmation and removes only acknowledged sessions, not legacy copies.
8. Simulate an upload failure with a dummy document: its local RTF must remain and be protected from cleanup.
9. Verify the exit warning with a pending operation.
10. Repeat the basic workflow sequentially in two different Halley environments.

Default automatic retention is seven days. Offline tests verify the age limit and SHA-256 safeguards; waiting seven days is not necessary for initial QA. Never upload RTF files, credentials or network logs to issues.

**Use only dummy/test acts and an account authorized by the administration.** Do not attach document contents or network captures to public issues.

| Scenario | Mac mini | MacBook |
| --- | --- | --- |
| Build/install with `bash ./install.sh` | Not retested from Git | Pending |
| Browser `halley://` launches installed app | Previously passed | Pending |
| Edit, save, close; content persists in Halley | Previously passed | Pending |
| Open and close without edits; web app resumes | Previously passed | Pending |
| Word already open with unrelated documents | Pending | Pending |
| Manual upload after Word monitor failure | Previously passed | Pending |
| Temporary Internet outage at upload | Pending | Pending |
| Word closed without saving edited text | Pending | Pending |
| Repeated requests / concurrent documents | Pending | Pending |
| Restart app while pending operation | Pending | Pending |

For each run, record **macOS version, Word version, HalleyMac commit SHA, browser, anonymized event log, pass/fail**. Confirm document contents through the web application for both modified and unmodified cases. Test recovery only with dummy documents.

**Known current limitation:** simultaneous edit requests require additional design. Do not assume that the 0.4.6 Beta supports multiple pending documents.
