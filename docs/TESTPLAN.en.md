# Beta manual test plan — Mac mini, MacBook and multi-tenant environments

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
