#!/usr/bin/env python3
"""Verify preserved 0.7 ZIP; optionally stage and verify it, never install it."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--preservation', type=Path, required=True)
p.add_argument('--artifact', choices=['installed', 'e2e-dist'], default='installed')
p.add_argument('--stage', type=Path, help='Must not exist; never /Applications')
a = p.parse_args()
root = a.preservation.resolve(); state = json.loads((root / 'original-state.json').read_text())
info = next(x for x in state['apps'].values() if x['archive'] == 'HalleyMac-0.7-' + a.artifact + '.zip')
archive = root / info['archive']
assert hashlib.sha256(archive.read_bytes()).hexdigest() == info['archive_sha256'], 'Archive hash differs'
with zipfile.ZipFile(archive) as z:
    for name, entry in info['files'].items():
        if 'sha256' in entry: assert hashlib.sha256(z.read('HalleyMac.app/' + name)).hexdigest() == entry['sha256'], name
if a.stage:
    stage = a.stage.resolve()
    if stage.exists() or str(stage).startswith('/Applications'): raise ValueError('Use a new private staging directory')
    stage.mkdir(parents=True, mode=0o700)
    subprocess.run(['/usr/bin/ditto', '-x', '-k', archive, stage], check=True)
    app = stage / 'HalleyMac.app'
    for name, entry in info['files'].items():
        file = app / name
        if 'sha256' in entry:
            assert hashlib.sha256(file.read_bytes()).hexdigest() == entry['sha256'], name
            assert oct(file.stat().st_mode & 0o777) == entry['mode'], name
        else: assert os.readlink(file) == entry['link']
    signatures = json.loads((root / 'signature-state.json').read_text())
    original = '/Applications/HalleyMac.app' if a.artifact == 'installed' else '/Users/andrea/Developer/HalleyMac-0.7-e2e/dist/HalleyMac.app'
    signature = subprocess.run(['/usr/bin/codesign', '--verify', '--deep', '--strict', app], capture_output=True, text=True)
    assert signature.returncode == signatures[original]['exit_code'], 'Code signature differs from preserved baseline'
    app.rename(stage / 'HalleyMac-0.7-verified.bundle')
    evidence = {'artifact': a.artifact, 'bytes_match': True, 'permissions_match': True,
                'signature_matches_baseline': True, 'signature_valid': signature.returncode == 0,
                'signature_stderr': signature.stderr.strip(), 'installed': False}
    (stage / 'rollback-verification.json').write_text(json.dumps(evidence, indent=2) + '\n')
    print('PASS: extracted bytes and modes match; signature baseline ' + ('VALID' if signature.returncode == 0 else 'INVALID, pre-existing WordStatus.scpt difference'))
print('PASS: rollback archive verified; no installation performed')
