# Contributi a HalleyMac

**Italiano** · [English](CONTRIBUTING.en.md)

Grazie per l'interesse. HalleyMac è un progetto indipendente **source-available**, distribuito sotto la [PolyForm Noncommercial License 1.0.0](LICENSE). Non è un progetto ufficiale Halley.

## Segnalazioni e suggerimenti

Sono benvenute proposte, segnalazioni riproducibili e miglioramenti alla documentazione. Utilizzare esclusivamente dati fittizi o anonimizzati: **non pubblicare** documenti amministrativi reali, URL `halley://` attivi, credenziali, token, catture di sessione, log di rete o parti proprietarie di altri prodotti. Per problemi di sicurezza, seguire [SECURITY.md](SECURITY.md).

## Contributi di codice

Prima di inviare Pull Request con codice o artwork, **aprire una Issue per discuterne con il manutentore**. Al momento non viene richiesto né si presume il trasferimento automatico dei diritti d'autore. Chi propone un contributo deve avere diritto a condividerlo e specificarne la provenienza e le eventuali licenze applicabili.

Per evitare conflitti sulla possibilità di concedere in futuro autorizzazioni commerciali separate, **l'inclusione di codice di terzi richiede un accordo esplicito sulle condizioni del contributo**. Una Pull Request non autorizza automaticamente il manutentore a concedere licenze commerciali sul materiale di terzi. Il mantenimento dei diritti sull'opera originale non pregiudica quelli degli altri autori.

## Regole di sviluppo

- Preservare la convalida di host e percorsi, gli avvisi in caso di upload incerto e i meccanismi di protezione delle copie locali.
- Non utilizzare componenti proprietari Halley o middleware di terzi senza autorizzazione.
- I test offline girano in automatico su ogni Pull Request (GitHub Actions, solo arm64); la suite Intel, la build firmata e i collaudi Word/Halley si eseguono in locale.
- Prima di un merge, verificare il comportamento dell'app su ambienti di prova autorizzati.
