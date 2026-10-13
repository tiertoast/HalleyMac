# Piano di verifica HalleyMac 0.6.1 — Affidabilità degli invii

**Stato:** prima tranche di sviluppo. La release pubblicata resta [0.6.0 Beta Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta). Nessuna Release 0.6.1 è stata creata.

## Obiettivi di sicurezza

- Solo **HTTP 200 + corpo OK**, dall'endpoint HTTPS del tenant previsto e **senza errori di rete**, autorizza `acknowledged`.
- Timeout, perdita rete, risposte senza ACK, HTTP non 200, redirect o host/percorso inatteso ⇒ **esito incerto**. Conservare RTF e bloccare qualunque retry automatico.
- Operazione protetta nel Portachiavi: lo stato `attempted` è **irreversibile** e impedisce una seconda POST; `host` e `nrec` devono corrispondere alla sessione attiva.
- Il menu non deve proporre «Invia documento salvato a Halley…» quando il Portachiavi indica che la POST è già stata tentata.
- Nessun URL, identificativo nrec, nome dell'atto o testo RTF nei log diagnostici; registrare soltanto categorie di errore.

## Verifiche offline (non collegano Halley)

Dalla cartella del branch `feature/0.6.1-upload-outcomes` su macOS:

```bash
bash ./scripts/test_0.6.1.sh
bash ./build.sh
```

La suite verifica:
- ACK valido, ACK assente/non valido/troppo grande;
- timeout e connessione persa, anche in presenza di un apparente OK;
- HTTP 201, 301, 401, 403, 408, 429, 500, 503;
- URL HTTP non sicuro, host diverso, percorso inatteso, porta o query;
- blocco del riutilizzo dell'operazione `attempted` e identità tenant/nrec diversa;
- regressioni su tre sessioni contemporanee, copie protette e recupero.

**Nota:** questi test sono deterministici e offline, ma non simulano il comportamento di un server Halley reale né il Portachiavi macOS in condizioni di errore. Non considerarli automaticamente come collaudo end-to-end.

## Collaudi su Mac — solo documenti fittizi e ambiente autorizzato

1. **Regressione funzionale:** un documento, poi tre contemporanei con chiusura fuori ordine; nessuna regressione dell'invio confermato, notifica silenziosa solo dopo HTTP 200 + OK.
2. **Rete interrotta durante una POST di prova:** interrompere la connessione solamente su un'operazione **fittizia e sacrificabile**. Non presupporre che la richiesta non abbia raggiunto Halley. Controllare che app e Portachiavi lascino l'esito come incerto, conservino RTF, **non consentano un secondo POST** e invitino a verificare il portale.
3. **Ripresa dopo riavvio con esito incerto:** dopo l'interruzione, riavviare HalleyMac. La copia deve essere disponibile nel menu di recupero, ma **senza «Invio manuale»** per lo stesso nrec già tentato.
4. **Portachiavi non disponibile:** in un ambiente di test separato e senza modificare il Portachiavi di lavoro, simulare accesso negato/bloccato. L'app deve conservare l'RTF e non inviare quando non può verificare lo stato protetto.
5. **Due tenant autorizzati (se disponibili):** non confondere i documenti o l'identificativo di operazione; un host diverso non deve autorizzare il POST. Non pubblicare URL o numeri reali.

Per ogni prova annotare solo build, pass/fail, tipo di errore e presenza della copia locale. **Non** pubblicare screenshot contenenti atti amministrativi, URL del tenant o ID.

## Condizioni per la 0.6.1 Beta

- [x] Policy offline di risposta HTTP + ACK condivisa tra invii automatici e recuperati.
- [x] Suite offline per risposte HTTP, timeout, host e percorso non autorizzati.
- [x] Verifica pre-invio del Portachiavi per sessione e tenant; menu manuale disabilitato quando `attempted`.
- [ ] **Compilazione e test offline sul Mac mini** della revisione 0.6.1.
- [ ] **Prova end-to-end di rete interrotta** su dati fittizi.
- [ ] **Prova Portachiavi negato/bloccato** e crash/riavvio post-`attempted`.
- [ ] Conferma della regressione funzionale su documenti 1/3 e della separazione di due tenant.
- [ ] Build/DMG, checksum, test installazione e successiva approvazione al rilascio.

La 0.6.0 pubblicata **non viene modificata**; nessuna GitHub Action, tag o Release 0.6.1 va creata durante questa prima tranche.
