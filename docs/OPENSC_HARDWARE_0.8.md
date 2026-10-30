> Documento storico delle prove Build24. **Non usare il builder/installer local-only su Build26.**
> Il blocco Cloud e il delegate qui descritti sono stati rimossi con Build25.
> Build26 usa il normale entry point Cloud/Word e la finestra unica: [istruzioni correnti](BUILD_26.md).

# HalleyMac 0.8 — Fase 3 OpenSC

Questa fase supera la scelta Bit4id delle Fasi 1–2. Il percorso operativo del
bridge usa **soltanto** `/Library/OpenSC/lib/opensc-pkcs11.so`, tramite un registro
con un unico provider OpenSC e nessun fallback. Il nome Bit4id del dispositivo
DigitalDNA è una descrizione dell'hardware, non una dipendenza dal vecchio middleware.

La build 24 conserva il motore Signum prodotto Beta14, commit
`09316e046a4dd101ce74410a6eeccee6911d4783`, senza modifiche al repository Signum.
Restano worker isolato, timeout, snapshot immutabili, scelta esplicita del
certificato idoneo, vincolo DER e contesto v2, CAdES attached RSA/SHA-256,
signingTime dichiarato e limiti PDF/P7M di 16/20 MiB. Nessun retry automatico.

## Sicurezza del collaudo

Il builder compila con `HALLEYMAC_HARDWARE_LOCAL_ONLY` e NON abilita
`HALLEYMAC_CADES_RETURN_EXPERIMENTAL`. L'entry point seleziona il delegate
`HalleyHardwareLocalApp`: il normale `HalleyAppDelegate` Cloud/Word non è
istanziato. Nessuna sessione di rete, manutenzione, accesso al Keychain o
recupero di documenti pendenti avviene in questo percorso. Un evento halley://
mostra un avviso di blocco senza nemmeno leggere l'URL ricevuto.

Non è un interruttore di preferenze aggirabile a runtime. Per riabilitare il
flusso Cloud occorreranno nuova autorizzazione, modifica e nuova build.
Il percorso Word ordinario rimane nei sorgenti ed è sottoposto alle regressioni
offline, ma **non è operativo nella build dedicata al collaudo hardware**.
Per lavorare col gestionale durante questa fase usare il rollback alla 0.7.

## Installazione e associazione

La destinazione è `/Applications/HalleyMac-0.8-OpenSC.app`, bundle ID distinto
`it.local.halleymac.signum08`. L'installer rifiuta una destinazione esistente,
verifica firma e byte e non scrive in `/Applications/HalleyMac.app`.
Prima del cambio, `Tools/HalleyProtocolSwitch.swift` salva il gestore precedente
e gli hash di tutti i suoi file. Le azioni activate/restore/verify confrontano
l'inventario e verificano il percorso effettivamente risolto da LaunchServices.
Nessun URL viene aperto dallo strumento di cambio associazione.

Nel workspace la procedura pronta di ripristino è `phase3/restore-halley07.sh`.
Ripristina il gestore precedente, verifica `halley:// -> /Applications/HalleyMac.app`
e non modifica o disinstalla alcun bundle. Può richiedere accesso a LaunchServices.
Il ciclo attiva 0.8 → ripristina 0.7 → riattiva 0.8 è stato effettivamente provato.

L'anomalia codesign preesistente della 0.7 installata su WordStatus.scpt rimane
invariata e non viene corretta o nascosta da una rifirma.

## Provider installato e portabilità

Provider verificato arm64, firma valida: OpenSC
`0.27.1-367-gccfa7600f`, rev `ccfa7600f`, con `libopensc.13.dylib`.
Il provider installato dipende anche da `/usr/local/lib/libeac.3.dylib` e da
`/opt/homebrew/opt/openssl@3/lib/libcrypto.3.dylib`. Sono dipendenze del middleware
esterno, non load path dell'app HalleyMac; il bundle Halley mantiene le proprie
librerie native relative e autonome. Non si presenta quindi questa installazione
OpenSC come un runtime distribuibile su un Mac pulito senza tali dipendenze.

L'inventario provider nella provenienza registra hash del modulo e dei relativi
runtime, HEAD e stato dirty del checkout OpenSC preesistente. Questa fase non
ricompila, modifica o reinstalla OpenSC, libeac, OpenSSL di sistema o Signum.

## Diagnostica e hardware

`HalleySignumProbe`, compilato ma non incorporato nel bundle distribuito, legge
tramite il worker soltanto dispositivi, certificati pubblici e stato pubblico
PIN. Non espone input PIN o metodi mutanti; il JSON omette nomi personali e
seriali del token. Le prove di firma usano il bridge installato e un PDF fittizio,
con PIN inserito dall'utente soltanto nel dialogo NSSecureTextField.

Il materiale hardware (P7M e certificato pubblico incluso) resta locale sotto
`phase3/hardware`, in directory 0700; può contenere dati identificativi del
certificato e non entra negli archivi sorgenti o nel bundle app.

Hardware disponibile dichiarato dall'utente: soltanto DigitalDNA. Una CNS
separata non viene dichiarata collaudata. Le prove negative fisiche sono
distinte dai test sintetici offline; nessun esito non eseguito è marcato PASS.
La prova di rimozione viene effettuata prima dell'autenticazione, non nel mezzo
di una firma privata, per evitare un esito hardware ambiguo non necessario.
Un eventuale PIN errato viene provato una sola volta, con controllo dei flag
pubblici prima/dopo e nessun tentativo automatico successivo. I flag non sono
un contatore numerico certificato dei tentativi residui.
