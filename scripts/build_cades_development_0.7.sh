#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
SIGNUM_SOURCE_DIR="${SIGNUM_SOURCE_DIR:-$PWD/../Signum}"
export SIGNUM_SOURCE_DIR
if [[ ! -f "$SIGNUM_SOURCE_DIR/Package.swift" || ! -f "$SIGNUM_SOURCE_DIR/LICENSE" ]]; then
  echo "ERRORE: sorgenti/licenza Signum mancanti in $SIGNUM_SOURCE_DIR" >&2
  exit 1
fi
if [[ ! -f /Library/bit4id/pkcs11/libbit4xpki.dylib ]]; then
  echo "ERRORE: middleware richiesto assente: /Library/bit4id/pkcs11/libbit4xpki.dylib" >&2
  exit 1
fi
HALLEYMAC_CADES_RETURN_EXPERIMENTAL=1 bash build.sh
bash scripts/build_signum_bridge_0.7.sh
# Provenienza dei sorgenti effettivi (include le modifiche locali non committate).
python3 - <<'PY'
from pathlib import Path
import hashlib,json,os,subprocess,datetime,plistlib
root=Path.cwd(); signum=Path(os.environ['SIGNUM_SOURCE_DIR']).resolve()
def revision(path):
    return subprocess.check_output(['git','rev-parse','HEAD'],cwd=path,text=True).strip()
paths=sorted(set(root.glob('*.swift')) | set((root/'Tools/SignumBridge').glob('*.swift')) |
             {root/'build.sh',root/'Info.plist',root/'scripts/build_signum_bridge_0.7.sh'})
stamp={'created_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),
       'halley_base_commit':revision(root),'signum_commit':revision(signum),
       'experimental_cades_return':True,'architecture':'arm64',
       'source_sha256':{str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths},
       'signum_source_sha256':{str(p.relative_to(signum)):hashlib.sha256(p.read_bytes()).hexdigest()
           for p in sorted((signum/'Sources').rglob('*')) if p.is_file()}}
app=root/'dist/HalleyMac.app/Contents'
(app/'Resources/CAdESBuildProvenance.json').write_text(json.dumps(stamp,indent=2)+'\n')
plist=app/'Info.plist'
with plist.open('rb') as f: info=plistlib.load(f)
info['HalleyCAdESReturnExperimental']=True
with plist.open('wb') as f: plistlib.dump(info,f)
PY
codesign --force --deep --sign - dist/HalleyMac.app
codesign --verify --deep --strict dist/HalleyMac.app
file dist/HalleyMac.app/Contents/MacOS/HalleyMac dist/HalleyMac.app/Contents/Helpers/HalleySignumBridge
echo 'OK: build CAdES sperimentale completa; nessuna firma di documenti o richiesta Halley.'
