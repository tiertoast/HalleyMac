#!/usr/bin/env python3
"""Offline integration regression: synthetic provider only; no app launch/network."""
import argparse
import importlib.util
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('build08', ROOT / 'scripts/build_signum_0.8.py')
build08 = importlib.util.module_from_spec(spec); spec.loader.exec_module(build08)

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--signum-source', type=Path, required=True)
    p.add_argument('--native-prefix', type=Path, required=True)
    p.add_argument('--scratch', type=Path, required=True)
    p.add_argument('--worker', type=Path, required=True)
    p.add_argument('--verifier', type=Path, help='signum-pades-local for co-sign tests (skipped when absent)')
    p.add_argument('--arch', choices=['arm64', 'x86_64'], default='arm64', help='x86_64 runs under Rosetta on Apple Silicon')
    a = p.parse_args()
    prefix, signum, scratch = a.native_prefix.resolve(), a.signum_source.resolve(), a.scratch.resolve()
    env = build08.build_environment(prefix, signum)
    env['SIGNUM_TEST_WORKER'] = str(a.worker.resolve())
    if a.verifier: env['SIGNUM_TEST_VERIFIER'] = str(a.verifier.resolve())
    scratch.mkdir(parents=True, exist_ok=True)
    # Esiti del bridge lato app: suite XCTest dell'app (Package.swift alla radice).
    subprocess.run(['xcrun', 'swift', 'test', '--manifest-cache', 'none', '--package-path', ROOT, '--scratch-path', scratch / 'app-tests',
                    '--filter', 'SignumBridgeStatusTests'], env=env, check=True)
    common = ['--disable-sandbox', '--package-path', ROOT / 'Tools/SignumBridge',
              '--scratch-path', scratch / 'bridge-tests', '--arch', a.arch, '-c', 'release',
              '-Xlinker', '-rpath', '-Xlinker', prefix / 'lib']
    if a.arch == 'x86_64' and os.uname().machine == 'arm64':
        # Il runner di swift test è solo arm64: si compila il bundle Intel e lo si
        # esegue con xctest (universale) sotto Rosetta.
        subprocess.run(['xcrun', 'swift', 'build', '--build-tests', '-Xswiftc', '-enable-testing'] + common, env=env, check=True)
        bundle = next((scratch / 'bridge-tests').rglob('*Tests.xctest'))
        xctest = subprocess.check_output(['xcrun', '--find', 'xctest'], text=True).strip()
        subprocess.run(['/usr/bin/arch', '-x86_64', xctest, bundle], env=env, check=True)
    else:
        subprocess.run(['xcrun', 'swift', 'test'] + common, env=env, check=True)
