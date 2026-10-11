# Sicurezza e riservatezza

**Italiano** · [English](SECURITY.en.md)

HalleyMac è un client **non ufficiale** in fase Beta. La versione 0.5.1 (Build 17) ha superato test offline e prove locali su ambienti autorizzati, ma non costituisce un'integrazione ufficialmente supportata da Halley.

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

## Segnalazioni riservate e pubblicazione del sorgente

Se GitHub **Private Vulnerability Reporting** è attivo, utilizza **Security → Report a vulnerability** per le vulnerabilità. In alternativa, chiedi un canale di contatto privato al manutentore **senza inserire dettagli riservati nella Issue pubblica**. Non pubblicare exploit, credenziali o catture di sessioni reali prima di aver concordato un canale riservato.

La pubblicazione del codice **non** autorizza l'uso di ambienti Halley altrui, l'estrazione di dati o l'uso di componenti proprietari. Le condizioni di riutilizzo del codice originale HalleyMac sono in [LICENSE](LICENSE) e [NOTICE](NOTICE).
