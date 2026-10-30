#!/usr/bin/env python3
"""Build26: app-owned signing UI; reuse Build25 worker/native runtime/resources.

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
import shutil
import importlib.util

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
    parser.add_argument('--signum-source', required=True, type=Path)
    parser.add_argument('--native-prefix', required=True, type=Path)
    parser.add_argument('--scratch', required=True, type=Path)
    a = parser.parse_args()
    old, app, evidence = a.runtime_app.resolve(), a.output.resolve(), a.evidence.resolve()
    if app.exists() or evidence.exists() or str(app).startswith('/Applications/'):
        raise ValueError('Use new output/evidence directories outside /Applications')
    manifest = json.loads(a.runtime_manifest.read_text())
    if inventory(old) != manifest: raise ValueError('Build25 differs from its validated manifest')
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', old])
    old_info = plistlib.loads((old / 'Contents/Info.plist').read_bytes())
    assert old_info['CFBundleVersion'] == '25'
    previous = json.loads((old / 'Contents/Resources/CAdESBuildProvenance.json').read_text())
    # The signing adapter stays byte-for-byte source-identical; only GUI/IPC changes.
    assert sha(ROOT / 'Tools/SignumBridge/Core/BridgeSigning.swift') == previous['source_sha256']['Tools/SignumBridge/Core/BridgeSigning.swift']
    spec = importlib.util.spec_from_file_location('runtime_build', ROOT / 'scripts/build_signum_0.8.py')
    runtime = importlib.util.module_from_spec(spec); spec.loader.exec_module(runtime)
    signum, prefix = a.signum_source.resolve(), a.native_prefix.resolve()
    assert runtime.read(['git', '-C', signum, 'rev-parse', 'HEAD']) == runtime.SIGNUM_COMMIT
    assert not runtime.read(['git', '-C', signum, 'status', '--porcelain'])
    native = json.loads((prefix / 'halley-native-manifest.json').read_text())
    for name, digest in native['files'].items(): assert sha(prefix / name) == digest
    bridge_env = runtime.build_environment(prefix, signum)
    bridge_args = runtime.swift_args(ROOT / 'Tools/SignumBridge', a.scratch.resolve(), prefix)
    run(bridge_args + ['--product', 'HalleySignumBridge'], env=bridge_env)
    bins = Path(runtime.read(bridge_args + ['--show-bin-path'], env=bridge_env))
    info = plistlib.loads((ROOT / 'Info.plist').read_bytes())
    assert info['CFBundleShortVersionString'] == '0.8.0' and info['CFBundleVersion'] == '26'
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
               'Contents/Resources/CAdESBuildProvenance.json', 'Contents/_CodeSignature/CodeResources',
               'Contents/Helpers/HalleySignumBridge'}
    for name, digest in manifest.items():
        if name not in changed and sha(app / name) != digest:
            raise ValueError('Validated Build25 component changed: ' + name)
    bridge = app / 'Contents/Helpers/HalleySignumBridge'
    shutil.copy2(bins / 'HalleySignumBridge', bridge)
    # Reuse native closure. Rewrite only the rebuilt helper's load commands.
    args = ['/usr/bin/install_name_tool']
    for ref in runtime.dependencies(bridge):
        if not runtime.system(ref):
            assert (app / 'Contents/Frameworks' / Path(ref).name).is_file()
            args += ['-change', ref, '@loader_path/../Frameworks/' + Path(ref).name]
    lines = runtime.read(['/usr/bin/otool', '-l', bridge]).splitlines()
    for i, line in enumerate(lines):
        if line.strip() == 'cmd LC_RPATH':
            path = lines[i+2].strip().split()[1]
            if path != '/usr/lib/swift': args += ['-delete_rpath', path]
    run(args + [bridge]); run(['/usr/bin/codesign', '--force', '--sign', '-', bridge])
    info.update(HalleyCAdESReturnExperimental=True, HalleyCloudRequestsEnabled=True)
    info.pop('HalleyHardwareLocalOnly', None)
    (app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    provenance = copy.deepcopy(previous)
    provenance.update(build=26, cloud_requests_enabled=True, hardware_local_only=False,
        experimental_cades_return=True, runtime_reused_from_build=25,
        runtime_manifest_sha256=sha(a.runtime_manifest),
        source_sha256={str(f.relative_to(ROOT)): sha(f) for f in sorted(ROOT.rglob('*'))
            if f.is_file() and '.git' not in f.parts and f.suffix in ['.swift', '.sh', '.py', '.plist']},
        compile_definitions=['HALLEYMAC_SIGNUM_LOCAL_TEST', 'HALLEYMAC_CADES_RETURN_EXPERIMENTAL'])
    (app / 'Contents/Resources/CAdESBuildProvenance.json').write_text(json.dumps(provenance, indent=2) + '\n')
    run(['/usr/bin/codesign', '--force', '--sign', '-', app])
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', app])
    (evidence / 'app-manifest.json').write_text(json.dumps(inventory(app), indent=2) + '\n')
    (evidence / 'reuse-verification.json').write_text(json.dumps({
        'recompiled': ['Contents/MacOS/HalleyMac', 'Contents/Helpers/HalleySignumBridge'],
        'unchanged_from_build25': {name: digest for name, digest in manifest.items() if name not in changed},
        'installed': False, 'app_launched': False, 'real_signatures': 0, 'halley_uploads': 0}, indent=2) + '\n')
    print('Build26 compiled; Build25 worker, dylibs and resources unchanged:', app)

if __name__ == '__main__': main()
