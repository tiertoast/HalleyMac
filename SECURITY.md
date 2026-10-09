# Sicurezza e riservatezza

**Italiano** · [English](SECURITY.en.md)

HalleyMac è un client sperimentale **non ufficiale**. La prima Beta è stata verificata esclusivamente con un documento di prova autorizzato; non costituisce un'integrazione Halley ufficialmente supportata.

## Segnalazione dei problemi

Per segnalare un difetto indicare soltanto la versione di HalleyMac, le versioni di macOS e Word e i nomi degli eventi diagnostici anonimizzati.

**Non pubblicare mai** cookie di sessione, token, URL `halley://` reali, contenuto dei file di istruzioni, documenti RTF, certificati, chiavi private, PIN, registrazioni HAR/SAZ o catture del traffico. Se una credenziale viene esposta, revocarla o sostituirla.

## Limiti di sicurezza

- Gli host e i percorsi ammessi sono specifici dell'ambiente cloud Halley supportato: non ampliare le liste di autorizzazione senza una revisione della sicurezza.
- I documenti vengono conservati localmente durante la modifica: rispettare le regole dell'ente sulla gestione dei dati.
- L'app non acquisisce intenzionalmente cookie del browser e non salva credenziali.
- L'invio automatico richiede che lo specifico documento Word sia stato aperto e successivamente chiuso; prima dell'invio verifica inoltre la stabilità dell'RTF.
- Una risposta HTTP incerta **non** giustifica ritentativi automatici indiscriminati: verificare prima il documento nel gestionale.
- La firma ad-hoc non equivale alla notarizzazione Apple. Una distribuzione più ampia richiederà ulteriori verifiche.

Le segnalazioni di sicurezza che richiedono materiale riservato devono essere inviate privatamente al responsabile del progetto, non tramite Issues contenenti dati sensibili.
