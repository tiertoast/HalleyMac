#!/usr/bin/env python3
"""Compile the Cloud app only; reuse verified Build24 runtime/resources unchanged.

Does not install, launch an app, access a token, or alter LaunchServices.
"""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import plistlib
import subprocess

ROOT = Path(__file__).resolve().parents[1]

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def inventory(app):
    return {str(f.relative_to(app)): sha(f) for f in sorted(app.rglob('*')) if f.is_file()}

def run(args, **kw):
    subprocess.run([str(x) for x in args], check=True, **kw)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--runtime-app', required=True, type=Path)
    parser.add_argument('--runtime-manifest', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    a = parser.parse_args()
    old, app, evidence = a.runtime_app.resolve(), a.output.resolve(), a.evidence.resolve()
    if app.exists() or evidence.exists() or str(app).startswith('/Applications/'):
        raise ValueError('Use new output/evidence directories outside /Applications')
    manifest = json.loads(a.runtime_manifest.read_text())
    if inventory(old) != manifest: raise ValueError('Build24 differs from its validated manifest')
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', old])
    old_info = plistlib.loads((old / 'Contents/Info.plist').read_bytes())
    assert old_info['CFBundleVersion'] == '24'
    previous = json.loads((old / 'Contents/Resources/CAdESBuildProvenance.json').read_text())
    for name, digest in previous['source_sha256'].items():
        if name.startswith('Tools/SignumBridge/') and sha(ROOT / name) != digest:
            raise ValueError('Bridge source changed: ' + name)
    info = plistlib.loads((ROOT / 'Info.plist').read_bytes())
    assert info['CFBundleShortVersionString'] == '0.8.0' and info['CFBundleVersion'] == '25'
    assert info['CFBundleIdentifier'] == 'it.local.halleymac.signum08'
    evidence.mkdir(parents=True)
    run(['/usr/bin/ditto', old, app])
    env = dict(os.environ)
    for key in list(env):
        if key.startswith('HALLEYMAC_') or key.startswith('DYLD_'): env.pop(key)
    env.update(HALLEYMAC_BUILD_APP=str(app), HALLEYMAC_REUSE_RESOURCES='1',
               HALLEYMAC_SIGNUM_LOCAL_TEST='1', HALLEYMAC_CADES_RETURN_EXPERIMENTAL='1')
    run(['bash', ROOT / 'build.sh'], cwd=ROOT, env=env)
    # Only the root executable, plist, provenance and root resource seal change.
    changed = {'Contents/MacOS/HalleyMac', 'Contents/Info.plist',
               'Contents/Resources/CAdESBuildProvenance.json', 'Contents/_CodeSignature/CodeResources'}
    for name, digest in manifest.items():
        if name not in changed and sha(app / name) != digest:
            raise ValueError('Validated Build24 component changed: ' + name)
    info.update(HalleyCAdESReturnExperimental=True, HalleyCloudRequestsEnabled=True)
    info.pop('HalleyHardwareLocalOnly', None)
    (app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    provenance = copy.deepcopy(previous)
    provenance.update(build=25, cloud_requests_enabled=True, hardware_local_only=False,
        experimental_cades_return=True, runtime_reused_from_build=24,
        runtime_manifest_sha256=sha(a.runtime_manifest),
        source_sha256={str(f.relative_to(ROOT)): sha(f) for f in sorted(ROOT.rglob('*'))
            if f.is_file() and '.git' not in f.parts and f.suffix in ['.swift', '.sh', '.py', '.plist']},
        compile_definitions=['HALLEYMAC_SIGNUM_LOCAL_TEST', 'HALLEYMAC_CADES_RETURN_EXPERIMENTAL'])
    (app / 'Contents/Resources/CAdESBuildProvenance.json').write_text(json.dumps(provenance, indent=2) + '\n')
    run(['/usr/bin/codesign', '--force', '--sign', '-', app])
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', app])
    (evidence / 'app-manifest.json').write_text(json.dumps(inventory(app), indent=2) + '\n')
    (evidence / 'reuse-verification.json').write_text(json.dumps({
        'recompiled': ['Contents/MacOS/HalleyMac'],
        'unchanged_from_build24': {name: digest for name, digest in manifest.items() if name not in changed},
        'installed': False, 'app_launched': False, 'real_signatures': 0, 'halley_uploads': 0}, indent=2) + '\n')
    print('Build25 compiled; Build24 helper, worker, dylibs and resources unchanged:', app)

if __name__ == '__main__': main()
