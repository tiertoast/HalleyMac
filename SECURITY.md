# Sicurezza e riservatezza

**Italiano** · [English](SECURITY.en.md)

HalleyMac è un client **non ufficiale** in fase Beta. La Build 26 (0.8.0) integra firma CAdES Signum/OpenSC e restituzione al gestionale, con collaudo reale riferito dallo sviluppatore. Non è un'integrazione ufficialmente supportata da Halley né una release pubblica validata su altre postazioni.

## Segnalazione dei problemi

Per segnalare un difetto indicare soltanto la versione di HalleyMac, le versioni di macOS e Word e i nomi degli eventi diagnostici anonimizzati.

**Non pubblicare mai** cookie di sessione, token, URL `halley://` reali, contenuto dei file di istruzioni, documenti RTF, certificati, chiavi private, PIN, registrazioni HAR/SAZ o catture del traffico. Se una credenziale viene esposta, revocarla o sostituirla.

Build 26 inserisce il PIN nella finestra nativa e lo trasferisce al bridge tramite pipe anonima, senza salvataggio intenzionale in file, log, URL o Portachiavi. Non riutilizza il PIN di Halley Web. Worker PKCS#11 isolato, verifica CMS e anti-reinvio devono restare attivi. Non è possibile garantire l'azzeramento di ogni copia del PIN in memoria Swift; l'OpenSC installato è specifico della postazione testata. [Dettagli](docs/SIGNUM_MIGRATION_0.8.md).

## Limiti di sicurezza

- Gli host e i percorsi ammessi sono specifici dell'ambiente cloud Halley supportato: non ampliare le liste di autorizzazione senza una revisione della sicurezza.
- I documenti vengono conservati localmente durante la modifica: rispettare le regole dell'ente sulla gestione dei dati.
- L'app non acquisisce intenzionalmente cookie del browser e non salva credenziali.
- L'invio automatico richiede che lo specifico documento Word sia stato aperto e successivamente chiuso; prima dell'invio verifica inoltre la stabilità dell'RTF.
- Una risposta HTTP incerta **non** giustifica ritentativi automatici indiscriminati: verificare prima il documento nel gestionale.
- La firma ad-hoc non equivale alla notarizzazione Apple. Una distribuzione più ampia richiederà ulteriori verifiche.

## Segnalazioni riservate e pubblicazione del sorgente

Se GitHub **Private Vulnerability Reporting** è attivo, utilizza **Security → Report a vulnerability** per le vulnerabilità. In alternativa, chiedi un canale di contatto privato al manutentore **senza inserire dettagli riservati nella Issue pubblica**. Non pubblicare exploit, credenziali o catture di sessioni reali prima di aver concordato un canale riservato.

La pubblicazione del codice **non** autorizza l'uso di ambienti Halley altrui, l'estrazione di dati o l'uso di componenti proprietari. Le condizioni di riutilizzo del codice originale HalleyMac sono in [LICENSE](LICENSE) e [NOTICE](NOTICE).
