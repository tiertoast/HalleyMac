# Roadmap di HalleyMac

**Italiano** · [English](ROADMAP.en.md)

La **0.4.6 Beta** è il riferimento funzionale congelato: ogni modifica all'interfaccia deve preservare il protocollo e superare i test di regressione.

## 0.5.0 — Identità grafica e interfaccia macOS
La 0.5.0 verrà realizzata per fasi in `feature/0.5-ui`, senza alterare il protocollo della 0.4.6 Beta.
Il primo step riguarda icone, menu e Informazioni; il secondo la finestra Impostazioni; il terzo la pulizia sicura dei documenti temporanei.
La pulizia usa un registro persistente per sessione e conserva tutte le copie senza conferma di invio. Verifica anche l'impronta SHA-256 del documento spedito e, per prudenza, sospende l'eliminazione quando Word è aperto. Il collaudo manuale rimane necessario.

- [x] Icona originale dell'app e icona monocromatica per la barra dei menu (build CI superata, collaudo manuale pendente).
- [x] Menu più chiaro con stati Pronto / Modifica / Invio / Intervento necessario (da collaudare con Word).
- [x] Finestra Informazioni a due pannelli: crediti a sinistra e cometa approvata nello spazio a destra; animazione Core Animation discreta e rispetto di «Riduci movimento».
- [x] Installer .dmg con immagine spaziale Retina, collegamento Applicazioni, istruzioni di trascinamento e posizioni Finder; validazione CI e prova visiva manuale ancora da completare.
- [x] Preferenza Aspetto: Automatico / Chiaro / Scuro (default Automatico), aggiorna menu e finestre senza riavvio.
- [ ] Terminologia uniforme e accessibilità, test VoiceOver.

### Secondo step — Impostazioni
- [x] Pannello Impostazioni con scelta durata: 1 / 7 / 30 giorni / Mai.
- [x] Apri cartella documenti e preferenze persistenti.
- [x] Pulsante di pulizia con anteprima e conferma.

### Terzo step — Documenti temporanei
- [x] Registro persistente dello stato delle sessioni (pendente / riuscito / incerto).
- [x] Pulizia soltanto delle sessioni con invio confermato, escluse quelle aperte o non classificate.
- [x] Test di recupero dopo riavvio, cancellazioni parziali e file creati da versioni precedenti.
- [x] Nessuna cancellazione automatica dei documenti precedenti alla gestione degli stati.

## 0.5.1 — Notifiche
- [ ] Notifica facoltativa di invio riuscito tramite il sistema macOS.
- [ ] Segnalazioni degli errori utili senza mostrare nomi o contenuti riservati.
- [ ] Mantenere l'invio manuale.

## 0.6.0 — Affidabilità e test su più macchine
- [ ] Test su Mac mini e MacBook con documentazione degli ambienti supportati.
- [ ] Gestire in sicurezza richieste simultanee o sovrapposte (la Beta gestisce un solo invio in sospeso).
- [ ] Recuperare da blocchi di Word, interruzioni di rete, riavvii e risposte incerte, senza invii duplicati.
- [ ] Gestire il ciclo di vita dei documenti temporanei e la conservazione configurabile.
- [ ] Prevedere una configurazione sicura per più ambienti Halley autorizzati, senza ampliare automaticamente le liste consentite.
- [ ] Test CI, istruzioni per sviluppatori, packaging, firma e notarizzazione.

## 0.7.x — Studio di fattibilità della firma digitale
- [ ] Studiare il flusso Windows originale su documenti fittizi autorizzati.
- [ ] Verificare il middleware smart card / Bit4id sulle versioni macOS previste.
- [ ] Definire i formati PDF/CAdES/PAdES e la restituzione sicura a Halley.
- [ ] Non conservare PIN o chiavi private; separare la firma dalla modifica dei documenti.

## 1.0 — Versione stabile interna
- [ ] Completare i test di regressione e le procedure di recupero.
- [ ] Documentare accessibilità, riservatezza, installazione, aggiornamento e ripristino di una versione precedente.
- [ ] Completare la verifica qualitativa per l'impiego interno previsto.

La firma digitale **non è un requisito** per la 1.0: potrà seguire un percorso indipendente se richiederà supporto del fornitore.
