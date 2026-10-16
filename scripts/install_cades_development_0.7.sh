#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Non usare install.sh: ricompilerebbe la build ordinaria senza il flag CAdES.
if pgrep -x HalleyMac >/dev/null 2>&1; then
  echo 'ERRORE: chiudere HalleyMac prima della sostituzione.' >&2
  exit 1
fi
APP="$PWD/dist/HalleyMac.app"
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :HalleyCAdESReturnExperimental' "$APP/Contents/Info.plist")" != 'true' \
      || ! -x "$APP/Contents/Helpers/HalleySignumBridge" ]]; then
  echo 'ERRORE: build sperimentale completa assente; eseguire scripts/build_cades_development_0.7.sh.' >&2
  exit 1
fi
codesign --verify --deep --strict "$APP"
python3 - <<'PY'
from pathlib import Path
import datetime,subprocess,tempfile,zipfile,shutil,os
root=Path.cwd(); source=root/'dist/HalleyMac.app'; target=Path('/Applications/HalleyMac.app')
backup=root/'private/installation-backup'; backup.mkdir(parents=True,exist_ok=True)
backup.chmod(0o700)
if target.exists():
    archive=backup/('HalleyMac-before-CAdES-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S')+'.zip')
    subprocess.run(['/usr/bin/ditto','-c','-k','--sequesterRsrc','--keepParent',str(target),str(archive)],check=True)
    archive.chmod(0o600)
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None or 'HalleyMac.app/Contents/MacOS/HalleyMac' not in z.namelist():
            raise RuntimeError('Archivio di rollback non valido')
    print('Rollback:',archive)
stage=Path(tempfile.mkdtemp(prefix='.HalleyMac-cades-',dir='/Applications'))
new=stage/'HalleyMac.app'; old=stage/'previous.app'
installed=False
try:
    subprocess.run(['/usr/bin/ditto',str(source),str(new)],check=True)
    subprocess.run(['/usr/bin/codesign','--verify','--deep','--strict',str(new)],check=True)
    if target.exists(): os.rename(target,old)
    try:
        os.rename(new,target)
        installed=True
    except BaseException:
        if old.exists(): os.rename(old,target)
        raise
finally:
    # La versione precedente è conservata nell'archivio verificato, fuori da LaunchServices.
    if installed or not old.exists(): shutil.rmtree(stage)
    else: print('Recupero manuale preservato in:',stage)
PY
LSREGISTER='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
"$LSREGISTER" -u "$APP" || true
"$LSREGISTER" -f /Applications/HalleyMac.app
xcrun swift Tools/ConfigureHalleyProtocol.swift --set-default
codesign --verify --deep --strict /Applications/HalleyMac.app
echo 'OK: installazione sperimentale completata; applicazione non avviata, nessun URL Halley aperto.'
