# Signum/OpenSC — contratto Build 26

HalleyMac 0.8.0 Build26 usa Signum 0.7 Beta, revisione prodotto
`09316e046a4dd101ce74410a6eeccee6911d4783`, senza modificare Signum standalone.
Provider unico: `/Library/OpenSC/lib/opensc-pkcs11.so`; nessun fallback Bit4id.

## Percorso operativo

HalleyMac presenta una sola finestra con documento, destinazione convalidata,
certificati idonei/token, PIN protetto, Annulla e Firma e carica. Quest'ultimo
raccoglie un solo consenso a firma e upload. Il bridge operativo è headless
(`--session-cades`): offre etichette pubbliche in JSON versionato/limitato e
riceve selezione/PIN una sola volta via pipe anonima. Nessun PIN in argv,
ambiente, log, file o Portachiavi. Stringhe/copied buffer Swift non consentono
di garantire l'azzeramento di ogni copia in RAM.

Il contratto standalone `--sign-cades <PDF> <PDF.pdf.p7m>` resta disponibile;
la GUI legacy non viene usata dal coordinatore Cloud. La finestra operativa
appartiene a HalleyMac, con icona ufficiale invariata e nessun secondo Dock app.

Il bridge conserva snapshot immutabile, scelta esplicita del certificato,
policy locale di idoneità, vincolo DER e contesto provider v2. Formato CAdES
attached RSA PKCS#1 v1.5/SHA256, `includeSigningTime=true` (data dichiarata,
non marca temporale). Nome originale `.pdf.p7m`, nessuna sovrascrittura,
limiti PDF16 MiB/P7M20 MiB. Verifica CMS/contenuto prima della pubblicazione
e controllo finale prima dell'exit0; l'upload conserva il vincolo hash/stato.
Non vengono aggiunti controlli CA, revoca o qualificazione eIDAS.

Il worker Signum resta un processo separato supervisionato: discovery30s,
richiesta privata120s, verifica CMS supervisionata30s. Exit0 successo,
1 errore, 2 annullamento, 3 esito incerto; segnali/codici ignoti sono incerti.
Nessun retry. Consenso singolo e stato UI impediscono doppi clic e upload
senza firma riuscita. Il tentativo di invio è persistito prima della POST;
esiti incerti restano bloccanti. La sola notifica finale viene richiesta
dopo conferma del trasporto e persistenza, rispettando i permessi macOS.

## API e runtime

Le dichiarazioni Swift usate (`DocumentSnapshot`, `MiddlewareDiscovery`,
`DeviceCertificateRoute`, `SigningJob`, `SigningOperation`,
`IsolatedPKCS11Client`, `CAdESVerifier`) sono pubbliche ma descritte da Signum
come API interne dell'app, **non SDK stabile**. La revisione è fissata: ogni
aggiornamento richiede regressioni. Il protocollo del worker non è replicato
nell'adattatore Halley. Lo snapshot richiede il clone CoW previsto da Signum;
nessun fallback insicuro introdotto.

Worker, cinque dylib e licenze sono nel bundle con riferimenti relativi.
OpenSC e le sue dipendenze sono esterni e vanno predisposti separatamente.
App target macOS12; firma/runtime target macOS13; arm64. Vedi [Build26](BUILD_26.md).
