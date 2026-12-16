#!/usr/bin/env python3
"""Static Mach-O audit and relocated non-signing process smoke checks."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('build08', ROOT / 'scripts/build_signum_0.8.py')
b = importlib.util.module_from_spec(spec); spec.loader.exec_module(b)

def audit(app):
    binaries = [app / 'Contents/MacOS/HalleyMac'] + sorted((app / 'Contents/Helpers').iterdir()) + sorted((app / 'Contents/Frameworks').iterdir())
    results = {}
    for path in binaries:
        if b.archs(path) != sorted(b.ARCHS): raise ValueError('Not universal (' + ' '.join(b.ARCHS) + '): ' + str(path))
        relative = str(path.relative_to(app))
        refs = b.dependencies(path)
        for ref in refs:
            if b.system(ref): continue
            # The first dylib entry is its own install ID.
            if path.parent.name == 'Frameworks' and ref == '@rpath/' + path.name: continue
            if not ref.startswith('@loader_path/'): raise ValueError('External dependency: ' + ref)
            resolved = (path.parent / ref[len('@loader_path/'):]).resolve()
            if not resolved.is_relative_to(app) or not resolved.is_file(): raise ValueError('Broken bundled reference: ' + ref)
        # Nessun percorso personale della macchina di build, in nessun punto del binario.
        if b'/Users/' in path.read_bytes(): raise ValueError('Home path inside binary: ' + relative)
        expected = '12.0' if relative == 'Contents/MacOS/HalleyMac' else '13.0'
        for arch in b.ARCHS:
            # otool's first line is the inspected file's absolute name, not a load command.
            load = '\n'.join(b.read(['/usr/bin/otool', '-arch', arch, '-l', path]).splitlines()[1:])
            for marker in ['/Users/', '/opt/homebrew/', '/signum-native/', '/private/tmp/']:
                if marker in load: raise ValueError('Build path in load commands: ' + marker)
            minos = next(line.strip().split()[1] for line in load.splitlines() if line.strip().startswith('minos '))
            if minos != expected: raise ValueError(f'Unexpected deployment target: {relative} ({arch}) = {minos}')
        results[relative] = {'architectures': b.ARCHS, 'minimumOS': expected, 'dependencies': refs, 'sha256': b.sha(path)}
    subprocess.run(['/usr/bin/codesign', '--verify', '--deep', '--strict', app], check=True)
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    source = plistlib.loads((ROOT / 'Info.plist').read_bytes())
    assert info['CFBundleShortVersionString'] == source['CFBundleShortVersionString']
    assert info['CFBundleVersion'] == source['CFBundleVersion']
    assert info['CFBundleIdentifier'] == 'io.github.tiertoast.halleymac'
    assert info['CFBundleURLTypes'][0]['CFBundleURLSchemes'] == ['halley']
    return results

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--app', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True, help='New audit directory')
    a = p.parse_args(); app = a.app.resolve(); out = a.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    original = audit(app)
    relocated = out / 'relocated' / 'HalleyMac-0.8.bundle'
    relocated.parent.mkdir()
    subprocess.run(['/usr/bin/ditto', app, relocated], check=True)
    assert audit(relocated) == original
    env = {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': os.environ['HOME'],
           'TMPDIR': os.environ.get('TMPDIR', '/tmp/'), 'LC_ALL': 'C'}
    smoke = {}
    # Ogni architettura: su Apple Silicon la parte Intel gira sotto Rosetta (arch -x86_64).
    for arch in b.ARCHS:
        for helper, args, payload, code in [('HalleySignumBridge', [], b'', 1), ('SignumPKCS11Worker', [], b'{}', 2)]:
            result = subprocess.run(['/usr/bin/arch', '-' + arch, relocated / 'Contents/Helpers' / helper] + args,
                                    input=payload, env=env, capture_output=True, timeout=30)
            assert result.returncode == code, (helper, arch, result.returncode, result.stderr[-300:])
            assert not result.stdout and not result.stderr, 'Unexpected helper output'
            smoke[f'{helper} ({arch})'] = {'exit_code': code, 'empty_stdout_stderr': True, 'provider_loaded': False}
        # Motore di verifica per la cofirma: deve caricarsi dal bundle rilocato.
        # Senza argomenti rifiuta l'invocazione (exit 2) senza caricare provider.
        verifier = subprocess.run(['/usr/bin/arch', '-' + arch, relocated / 'Contents/Helpers/signum-pades-local'],
                                  input=b'', env=env, capture_output=True, timeout=30)
        assert verifier.returncode == 2, ('signum-pades-local', arch, verifier.returncode, verifier.stderr[-300:])
        smoke[f'signum-pades-local ({arch})'] = {'exit_code': 2, 'loaded_from_bundle': True, 'provider_loaded': False}
    # Existing tool defaults to a read-only LaunchServices query. Never pass --set-default.
    protocol = subprocess.run(['xcrun', 'swift', ROOT / 'Tools/ConfigureHalleyProtocol.swift'], capture_output=True, text=True)
    if protocol.returncode != 0: raise RuntimeError('Existing halley:// association check failed: ' + protocol.stderr)
    report = {'binaries': original, 'relocated_smoke': smoke, 'code_signature': 'ad-hoc verified deep/strict',
              'protocol_query': protocol.stdout.strip(), 'app_launched': False, 'real_signatures': 0, 'halley_requests': 0}
    (out / 'bundle-audit.json').write_text(json.dumps(report, indent=2) + '\n')
    print('PASS: universal arm64+x86_64 (x86_64 via Rosetta), deployment targets, portable dependency closure, code signature, relocated helpers and unchanged halley:// association')
