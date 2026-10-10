# Beta manual test plan — Mac mini, MacBook and multi-tenant environments

## HalleyMac 0.5.0 Beta — manual verification before merge

The preview is on `feature/0.5-ui`. **Use authorized dummy documents only.**

1. Check the comet Finder icon and transparent monochrome menu bar symbol in light/dark appearance. HalleyMac is an `LSUIElement` agent and normally has no Dock icon.
2. Open **About HalleyMac**: version 0.5.0 Beta, build 11, Andrea Oregioni, @tiertoast and GitHub link.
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
