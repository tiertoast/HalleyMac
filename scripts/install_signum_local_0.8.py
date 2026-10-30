#!/usr/bin/env python3
"""Side-by-side install of verified local-only build; never touches HalleyMac.app."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--app', type=Path, required=True)
p.add_argument('--protocol-tool', type=Path, required=True)
p.add_argument('--state', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
source, target = a.app.resolve(), Path('/Applications/HalleyMac-0.8-OpenSC.app')
state = json.loads(a.state.read_text())
assert state['previous'] == '/Applications/HalleyMac.app' and state['target'] == str(target)
assert not target.exists(), 'Never overwrite an installed app'
info = plistlib.loads((source/'Contents/Info.plist').read_bytes())
assert info['CFBundleIdentifier'] == 'it.local.halleymac.signum08'
assert info['HalleyHardwareLocalOnly'] is True and info['HalleyCloudRequestsEnabled'] is False
assert info['HalleyCAdESReturnExperimental'] is False
subprocess.run(['/usr/bin/codesign','--verify','--deep','--strict',source],check=True)
subprocess.run([a.protocol_tool.resolve(),'verify',a.state.resolve(),'previous'],check=True)
subprocess.run(['/usr/bin/ditto',source,target],check=True)
manifest={}
for path in source.rglob('*'):
 if path.is_file():
  relative=str(path.relative_to(source)); digest=hashlib.sha256(path.read_bytes()).hexdigest()
  assert hashlib.sha256((target/relative).read_bytes()).hexdigest()==digest,relative
  manifest[relative]=digest
subprocess.run(['/usr/bin/codesign','--verify','--deep','--strict',target],check=True)
a.evidence.write_text(json.dumps({'source':str(source),'target':str(target),'files':manifest,'previousAppModified':False},indent=2)+'\n')
print('Verified side-by-side installation:',target)
