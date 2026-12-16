#!/usr/bin/env python3
"""Focused upstream synthetic suites; never runs hardware or network tests."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('build08', ROOT / 'scripts/build_signum_0.8.py')
b = importlib.util.module_from_spec(spec); spec.loader.exec_module(b)
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--signum-source', required=True, type=Path)
p.add_argument('--native-prefix', required=True, type=Path)
p.add_argument('--scratch', required=True, type=Path)
p.add_argument('--fixture-helper-app', required=True, type=Path, help='Explicit Beta14 fixture input, not shipped with HalleyMac')
p.add_argument('--arch', choices=['arm64', 'x86_64'], default='arm64', help='x86_64 runs under Rosetta on Apple Silicon')
a = p.parse_args()
prefix, signum, scratch = a.native_prefix.resolve(), a.signum_source.resolve(), a.scratch.resolve()
env = b.build_environment(prefix, signum)
fixtures = scratch / 'upstream-fixtures'
fixtures.mkdir(parents=True, exist_ok=True, mode=0o700)
env['SIGNUM_TEST_FIXTURE_ROOT'] = str(fixtures)
app = a.fixture_helper_app.resolve()
manifest = json.loads((app / 'Contents/Resources/BuildManifest.json').read_text())
if manifest['sourceCommit'] != b.SIGNUM_COMMIT: raise ValueError('Unexpected fixture helper source revision')
helper = app / 'Contents/Helpers/signum-pades-local'
expected = manifest['nestedCodeSHA256']['Contents/Helpers/signum-pades-local']
if b.sha(helper) != expected: raise ValueError('Fixture helper digest differs from Beta manifest')
isolated = scratch / 'upstream-helper-fixture'
if not isolated.exists():
    (isolated / 'Helpers').mkdir(parents=True)
    shutil.copy2(helper, isolated / 'Helpers/signum-pades-local')
    shutil.copytree(app / 'Contents/Frameworks', isolated / 'Frameworks')
for path, digest in manifest['nestedCodeSHA256'].items():
    if path.startswith('Contents/Frameworks/'):
        copied = isolated / path[len('Contents/'):]
        if b.sha(copied) != digest: raise ValueError('Fixture library digest differs: ' + path)
env['SIGNUM_TEST_PADES_HELPER'] = str(isolated / 'Helpers/signum-pades-local')
(scratch / 'upstream-fixture-provenance.json').write_text(json.dumps({'sourceCommit': manifest['sourceCommit'],
    'helperSHA256': expected, 'purpose': 'Test-only S15 matrix; never shipped with HalleyMac'}, indent=2) + '\n')
pattern = 'SignumCoreTests\\.(CAdESTests|CertificateEligibilityTests|PKCS11WorkerTests|PKCS11LifecycleIntegrationTests|SigningJobTests|SigningOperationTests|SignumFileOutputTests|DocumentSnapshotTests|S15SigningTimeTests)/'
subprocess.run(['xcrun', 'swift', 'test', '--disable-sandbox', '--package-path', signum,
    '--scratch-path', scratch, '--arch', a.arch, '-c', 'release',
    '-Xlinker', '-rpath', '-Xlinker', prefix / 'lib', '--filter', pattern],
    env=env, check=True)
