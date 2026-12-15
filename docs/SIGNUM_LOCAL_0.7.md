# HalleyMac 0.7.x — Fase 2: Signum locale su Swift (senza upload)

Patch incrementale **da applicare SOPRA** la 0.7 già installata nella working tree (test `SignatureCoreTests.swift` verdi). Base Git: `main` commit `9e74414eb9c7dbf7faf8e6724474ab75ef32102f`, con modifiche locali della Fase 1 non committate.

## Cosa implementa

- `HalleySignumLocalCoordinator.swift`: flusso PDF scaricato dal solo tenant `halleyas.com` tramite downloader HalleyMac esistente, consenso esplicito, salvataggio privato in Application Support, invocazione helper firmatario senza PIN negli argomenti, verifica preliminare e **nessuna POST del .p7m**.
- `Tools/SignumBridge/main.swift`: helper AppKit Swift per macOS 13+; selezione dispositivo e certificato PKCS#11; PIN in `NSSecureTextField` locale; firma **CAdES attached** usando le API del repository Signum originale (`SignumCore`) e verifica del contenitore con `CAdESVerifier` + confronto dei byte originali, prima di scrivere la busta `.p7m`.
- `HalleySignumLocalValidation.swift` + test offline: controllo prudente dei PDF e dello stream del risultato.
- `build.sh`: supporta la flag di sviluppo `HALLEYMAC_SIGNUM_LOCAL_TEST=1`, altrimenti mantiene l'attuale diagnostica senza firma. Target minimo della app **macOS 12 invariato**.
- `scripts/build_signum_bridge_0.7.sh`: compila **separatamente** l'helper per macOS 13+ mediante SwiftPM e il repository Signum locale; copia il binario in `Contents/Helpers`, aggiunge la licenza Apache-2.0 del progetto Signum e firma l'app di sviluppo ad-hoc.

## Istruzioni — sul Mac di sviluppo

Da `HalleyMac-061-release`:

```bash
git apply --check "$HOME/Downloads/halley-signum-local-0.7.1.patch"
git apply "$HOME/Downloads/halley-signum-local-0.7.1.patch"
git diff --check
bash scripts/test_0.6.1.sh
bash scripts/test_signature_0.7.sh
bash scripts/test_signum_local_0.7.sh
HALLEYMAC_SIGNUM_LOCAL_TEST=1 bash build.sh
```

Ora compila l'helper con la sorgente Signum, che deve esistere localmente. Se è nella cartella sorella `../Signum`:

```bash
bash scripts/build_signum_bridge_0.7.sh
```

Se si trova altrove:

```bash
SIGNUM_SOURCE_DIR="$HOME/percorso/del/repository/Signum" bash scripts/build_signum_bridge_0.7.sh
```

**Non spostare, sovrascrivere, copiare o modificare la cartella `artifacts-061/`. Non pubblicare tag, release, né eseguire install.sh.**

## Primo test consigliato — SOLO LOCALE, senza Halley Web

Prepara un PDF **fittizio** di pochi KB in una cartella privata creata manualmente, mai un atto reale. Apri Terminale da `HalleyMac-061-release`:

```bash
mkdir -p "$HOME/Documents/HalleyMac-ProvaSignum"
chmod 700 "$HOME/Documents/HalleyMac-ProvaSignum"
# Metti qui un PDF FINTIZIO chiamato test.pdf, poi:
chmod 600 "$HOME/Documents/HalleyMac-ProvaSignum/test.pdf"
"$PWD/dist/HalleyMac.app/Contents/Helpers/HalleySignumBridge" --sign-cades "$HOME/Documents/HalleyMac-ProvaSignum/test.pdf" "$HOME/Documents/HalleyMac-ProvaSignum/test.pdf.p7m"
```

Compariranno la scelta del certificato e il PIN in una finestra **del processo helper**, non una richiesta del server. Il file `.p7m` verrà scritto soltanto dopo la verifica crittografica locale (nessuna verifica della qualifica o stato di revoca del certificato). Se hai già creato il `.p7m`, eliminalo **solo se sei sicuro che sia la copia di prova** o usa una nuova cartella: il helper rifiuta di sovrascrivere.

Il driver PKCS#11 previsto in questa prima prova è `/Library/bit4id/pkcs11/libbit4xpki.dylib`, uguale al valore predefinito del CLI Signum. Non viene installato dal pacchetto.

## Come effettuare il test Halley web, SOLTANTO DOPO il test locale

La build con `HALLEYMAC_SIGNUM_LOCAL_TEST=1` e helper compilato riconosce `funz=firma` e può scaricare il PDF da Halley test. Il `.p7m` rimane privato sul Mac, in `~/Library/Application Support/HalleyMac/Firme-CAdES/<UUID>/` (fino alla 0.8 `Firme-CAdES-Test`, migrata all'avvio). Le copie inviate con risposta del server sono eliminate con la durata scelta nelle Preferenze; gli invii incerti restano.

**NON viene inviato a Halley**. Il test integrato della firma nel portale potrebbe quindi scadere: questo comportamento è atteso. Non usare atti reali, non installare questa build sulla postazione di produzione. L'esito osservabile è firma locale e verifica, non "atto firmato" nel server.

> Nota sul PIN: nel flusso web integrato Windows, il browser ha già mandato un campo identificato come PIN al gestionale. Questo helper, per contro, richiede il PIN localmente e non lo riutilizza dal web. Nell'integrazione di prova può quindi comparire **una seconda richiesta di PIN**. Non è ancora una soluzione UX finale.

## Limiti noti

1. Conferma dell'upload, mappatura `arg2`-`arg8` e criterio `zipfirma` non ancora validati end-to-end. **Upload disabilitato**.
2. Il codice è stato sottoposto a test Foundation su Swift Linux e verifica sintattica. La compilazione AppKit/SwiftPM e la prova con token richiedono il Mac e non sono state effettuate qui.
3. Il P7M ha verifica crittografica CMS locale; non sono disponibili qualificazione eIDAS, trust list, revoca/OCSP, TSA e LTV.
4. Nella versione di prova i PDF rimangono nella directory privata dopo un annullamento. Nessun cleanup automatico, per non perdere documenti.
5. La diagnostica non registra il PIN, non stampa parametri opachi, non effettua POST della firma.
6. La compatibilità Word è protetta dai test 0.6.1 ma va verificata su macOS prima di qualunque distribuzione.
