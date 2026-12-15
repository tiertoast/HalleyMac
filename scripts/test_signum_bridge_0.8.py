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
    a = p.parse_args()
    prefix, signum, scratch = a.native_prefix.resolve(), a.signum_source.resolve(), a.scratch.resolve()
    env = build08.build_environment(prefix, signum)
    env['SIGNUM_TEST_WORKER'] = str(a.worker.resolve())
    if a.verifier: env['SIGNUM_TEST_VERIFIER'] = str(a.verifier.resolve())
    scratch.mkdir(parents=True, exist_ok=True)
    subprocess.run(['xcrun', 'swiftc', ROOT / 'HalleySignumBridgeStatus.swift', ROOT / 'Tests/SignumBridgeStatusTests.swift',
                    '-o', scratch / 'status-tests'], env=env, check=True)
    subprocess.run([scratch / 'status-tests'], env=env, check=True)
    subprocess.run(['xcrun', 'swift', 'test', '--disable-sandbox', '--package-path', ROOT / 'Tools/SignumBridge',
                    '--scratch-path', scratch / 'bridge-tests', '--arch', 'arm64', '-c', 'release',
                    '-Xlinker', '-rpath', '-Xlinker', prefix / 'lib'], env=env, check=True)
