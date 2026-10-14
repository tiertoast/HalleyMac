# HalleyMac 0.7.x — Preparazione invio CAdES (offline)

**Stato:** sperimentale, nessun upload CAdES reale abilitato. La build normale mantiene il bridge Word 0.6.1.

## Verificato

- La firma locale Halley Web → HalleyMac → SignumCore → DigitalDNA produce un `.p7m` validato localmente.
- Nel binario Windows sono presenti `/HH0:HHSHBROW.HBL`, `nrec`, `AddFileReference(file-%d)`, `AddParam(destinazione-%d)`, un ramo condizionale `zipfirma`, e controllo HTTP 200. **Non** si conoscono ancora mapping della firma singola e ACK applicativo.
- L'upload CAdES **non** è stato osservato end-to-end tramite proxy.

## Incremento introdotto

- `HalleyCAdESUploadState.swift`: stato di invio immutabile sui passaggi critici, formato Codable validato. `signedLocally → attempted → httpAcceptedUnverified/uncertain`; un timeout non abilita il retry e HTTP 200 non equivale a ricevuta del gestionale.
- `HalleyCAdESUploadKeychain.swift`: archivia host, nrec, UUID, dimensione e SHA-256 del `.p7m` verificato in un servizio Portachiavi **separato da Word**. Nessun percorso locale/documento/credenziale memorizzato lì. Salvataggio con `SecItemAdd`, solo nuovo UUID; aggiornamenti futuri `attempted` richiedono `SecItemUpdate` e readback. Fail closed.
- `HalleyCAdESUploadSimulator.swift`: verifica anche lo SHA-256 del documento contro il valore registrato, poi genera un multipart soltanto in memoria con valori **sintetici, forniti esplicitamente** e simula successo HTTP, errore e timeout. Non crea `URLSession` né esegue POST, e non altera la registrazione Keychain.
- In build di firma locale, dopo il successo Signum, HalleyMac prova a registrare la correlazione protetta. Se fallisce, la copia firmata rimane presente e un avviso blocca la futura operazione.
- `scripts/test_cades_upload_offline_0.7.sh` esegue i test indipendenti dalla rete.
- `HalleyCAdESReceiptPolicy.swift`: controlla host/path, HTTPS, stato HTTP, errori e dimensione risposta; perfino `200 + OK` rimane **non verificato** per CAdES. Nessuna rete.
- Collaudo utente del 14/10/2026: firma integrata Halley conclusa, stato protetto nel Portachiavi salvato; il portale attende e va in timeout perché l'upload è intenzionalmente disabilitato.

## Compilazione e test sul Mac

```bash
git pull --ff-only origin experimental/cades-signum-0.7
bash scripts/test_cades_upload_offline_0.7.sh
bash scripts/test_cades_receipt_offline_0.7.sh
bash scripts/test_local_signature_input_0.7.sh
bash scripts/test_signature_0.7.sh
bash scripts/test_signum_local_0.7.sh
bash scripts/test_0.6.1.sh
HALLEYMAC_SIGNUM_LOCAL_TEST=1 bash build.sh
SIGNUM_SOURCE_DIR="$HOME/Signum" bash scripts/build_signum_bridge_0.7.sh
codesign --verify --deep --strict dist/HalleyMac.app
```

Non usare atti reali, non pubblicare tag/release e non installare su postazioni di produzione.

## Punti ancora aperti prima della prima POST nell'ambiente Test firma integrata

1. Indice e valore **reali** di `file-%d`, `destinazione-%d` e del possibile `zipfirma`; non usare i dati fittizi del simulatore per l'invio.
2. Definizione di un ACK applicativo indipendente da HTTP 200.
3. Conservazione della copia originale con checksum prima e dopo l'upload; rifiuto di file modificati o non verificati.
4. Recupero visibile all'utente dopo crash e impossibilità di reinvio senza nuova verifica del gestionale.
5. Isolamento assoluto del PIN e degli altri valori opachi della richiesta Halley: non includerli in log o report.

**Nessuna funzione in questo incremento invia il documento firmato a Halley.**
