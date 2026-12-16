#!/usr/bin/env python3
"""Build only into a new external directory. Never installs or launches HalleyMac."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SIGNUM_COMMIT = '09316e046a4dd101ce74410a6eeccee6911d4783'
HALLEY_BASE = 'd3b12ac856ed32735ffe062a8973b4cb9510ca02'
# App universale: Apple Silicon e Intel. Il prefisso nativo e l'helper di verifica
# devono contenere entrambe (merge_universal_prefix_0.8.py, build_pades_native_0.8.sh).
ARCHS = ['arm64', 'x86_64']

def run(args, **kwargs):
    return subprocess.run([str(x) for x in args], check=True, **kwargs)

def read(args, **kwargs):
    return subprocess.check_output([str(x) for x in args], text=True, **kwargs).strip()

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def build_environment(prefix, signum):
    env = dict(os.environ)
    for key in list(env):
        if key.startswith('DYLD_') or key in ['CFLAGS', 'CXXFLAGS', 'CPPFLAGS', 'LDFLAGS', 'CPATH', 'LIBRARY_PATH']: env.pop(key)
    env.update(SIGNUM_SOURCE_DIR=str(signum), PKG_CONFIG_PATH=str(prefix / 'lib/pkgconfig'),
               PKG_CONFIG_LIBDIR=str(prefix / 'lib/pkgconfig'), MACOSX_DEPLOYMENT_TARGET='13.0')
    return env

def swift_args(package, scratch, prefix):
    return ['xcrun', 'swift', 'build', '--disable-sandbox', '--package-path', package, '--scratch-path', scratch,
            *[x for arch in ARCHS for x in ('--arch', arch)], '-c', 'release', '-Xlinker', '-headerpad_max_install_names',
            '-Xlinker', '-rpath', '-Xlinker', prefix / 'lib']

def archs(path):
    return sorted(read(['/usr/bin/lipo', '-archs', path]).split())

def dependencies(path):
    # Binari universali: otool elenca le dipendenze di ogni architettura, con una
    # riga d'intestazione per ciascuna. Unione ordinata, senza intestazioni.
    refs = []
    for line in read(['/usr/bin/otool', '-L', path]).splitlines():
        if not line.startswith(('\t', ' ')): continue
        ref = line.strip().split(' (compatibility')[0]
        if ref not in refs: refs.append(ref)
    return refs

def system(ref):
    return ref.startswith(('/usr/lib/', '/System/Library/', '@rpath/libswift'))

def bundle_native(app, prefix, extra_prefixes=()):
    prefixes = [prefix] + [p for p in extra_prefixes if p != prefix]
    binaries = list((app / 'Contents/Helpers').iterdir())
    frameworks = app / 'Contents/Frameworks'; frameworks.mkdir()
    origins = {path: path for path in binaries}
    pending = list(binaries)
    while pending:
        origin = pending.pop()
        for ref in dependencies(origin):
            if system(ref): continue
            if ref.startswith('@rpath/'):
                candidates = [p / 'lib' / Path(ref).name for p in prefixes]
                source = next((c for c in candidates if c.is_file()), candidates[0])
            elif ref.startswith('@loader_path/'): source = origin.parent / ref[len('@loader_path/'):]
            else: source = Path(ref)
            source = source.resolve()
            if not any(source.is_relative_to(p) for p in prefixes) or not source.is_file():
                raise ValueError('Nonportable native reference: ' + ref)
            # Nome del riferimento (install name), non del file risolto: per
            # libpodofo.4.dylib -> libpodofo.1.1.2.dylib il loader cerca il primo.
            dest = frameworks / Path(ref).name
            if dest in origins:
                # Lo stesso dylib (es. libcrypto) puo' arrivare da due prefissi:
                # ammesso soltanto se i byte coincidono.
                if origins[dest] != source and sha(origins[dest]) != sha(source): raise ValueError('Ambiguous dylib basename')
            else:
                shutil.copy2(source, dest); origins[dest] = source; pending.append(source)
    for dest in origins:
        args = ['/usr/bin/install_name_tool']
        if dest.parent == frameworks: args += ['-id', '@rpath/' + dest.name]
        for ref in dependencies(dest):
            if system(ref): continue
            # otool also lists the library's own install ID; it is set above.
            if Path(ref).name == dest.name and dest.parent == frameworks: continue
            relative = '@loader_path/' + ('' if dest.parent == frameworks else '../Frameworks/') + Path(ref).name
            args += ['-change', ref, relative]
        lines = read(['/usr/bin/otool', '-l', dest]).splitlines()
        rpaths = list(dict.fromkeys(lines[i + 2].strip().split()[1] for i, line in enumerate(lines) if line.strip() == 'cmd LC_RPATH'))
        for path in rpaths:
            if path != '/usr/lib/swift': args += ['-delete_rpath', path]
        if len(args) > 1: run(args + [dest])
    def label(source):
        for p in prefixes:
            if source.is_relative_to(p): return str(source.relative_to(p))
        return 'compiled Swift product'
    return {str(path.relative_to(app)): label(source) for path, source in origins.items()}

def main():
    info = plistlib.loads((ROOT / 'Info.plist').read_bytes())
    if not info['CFBundleShortVersionString'].startswith('0.8.') or not info['CFBundleVersion'].isdigit() \
            or int(info['CFBundleVersion']) < 26:
        raise ValueError('This source packager targets 0.8.x from Build26 onwards')
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--signum-source', required=True, type=Path)
    p.add_argument('--native-prefix', required=True, type=Path)
    p.add_argument('--output', required=True, type=Path)
    p.add_argument('--scratch', required=True, type=Path)
    p.add_argument('--provider-evidence', type=Path, help='Read-only installed OpenSC inventory')
    p.add_argument('--reuse-scratch', action='store_true', help='Reuse compiler cache only; app output must still be new')
    # Cofirma dei .p7m: Signum verifica le firme esistenti con il motore nativo
    # signum-pades-local (PoDoFo/OpenSSL), costruito da Signum al commit fissato
    # con FreeType e PoDoFo dai sorgenti fissati in Resources/ThirdPartySources
    # (ricetta di scripts/build-beta-native.py). Senza, la cofirma fallisce in modo chiuso.
    p.add_argument('--verification-helper', required=True, type=Path, help='signum-pades-local built from the pinned Signum')
    p.add_argument('--verification-prefix', required=True, type=Path, help='Native prefix of the verification helper (PoDoFo, FreeType, OpenSSL)')
    a = p.parse_args()
    signum, prefix, app, scratch = [x.resolve() for x in [a.signum_source, a.native_prefix, a.output, a.scratch]]
    if app.exists() or (scratch.exists() and not a.reuse_scratch): raise ValueError('Output must be new; scratch requires explicit reuse')
    if str(app).startswith('/Applications/') or app == ROOT / 'dist/HalleyMac.app': raise ValueError('Refusing existing/deployment app locations')
    if read(['git', '-C', signum, 'rev-parse', 'HEAD']) != SIGNUM_COMMIT: raise ValueError('Unpinned Signum checkout')
    if read(['git', '-C', signum, 'status', '--porcelain']): raise ValueError('Dirty Signum checkout')
    run(['git', '-C', ROOT, 'merge-base', '--is-ancestor', HALLEY_BASE, 'HEAD'])
    native = json.loads((prefix / 'halley-native-manifest.json').read_text())
    for name, digest in native['files'].items():
        if sha(prefix / name) != digest: raise ValueError('Native input changed: ' + name)
    scratch.mkdir(parents=True, exist_ok=a.reuse_scratch)
    env = build_environment(prefix, signum)
    run(swift_args(signum, scratch / 'signum', prefix) + ['--product', 'SignumPKCS11Worker'], env=env)
    run(swift_args(ROOT / 'Tools/SignumBridge', scratch / 'bridge', prefix) + ['--product', 'HalleySignumBridge'], env=env)
    for key in list(env):
        if key.startswith('HALLEYMAC_'): env.pop(key)
    env.update(HALLEYMAC_BUILD_APP=str(app))
    run(['bash', ROOT / 'build.sh'], env=env, cwd=ROOT)
    helpers = app / 'Contents/Helpers'; helpers.mkdir()
    for name, directory in [('HalleySignumBridge', 'bridge'), ('SignumPKCS11Worker', 'signum')]:
        package = ROOT / 'Tools/SignumBridge' if directory == 'bridge' else signum
        bins = Path(read(swift_args(package, scratch / directory, prefix) + ['--show-bin-path'], env=env))
        path = bins / name
        shutil.copy2(path, helpers / name)
    verifier, verifier_prefix = a.verification_helper.resolve(), a.verification_prefix.resolve()
    if not verifier.is_file() or archs(verifier) != sorted(ARCHS):
        raise ValueError('Verification helper missing or not universal (' + ' '.join(ARCHS) + ')')
    shutil.copy2(verifier, helpers / 'signum-pades-local')
    closure = bundle_native(app, prefix, [verifier_prefix])
    resources = app / 'Contents/Resources'
    shutil.copy2(signum / 'LICENSE', resources / 'Signum-LICENSE-Apache-2.0.txt')
    shutil.copytree(prefix / 'share/halley-signum-notices', resources / 'SignumNativeNotices')
    for binary in [app / 'Contents/MacOS/HalleyMac'] + sorted(helpers.iterdir()) + sorted((app / 'Contents/Frameworks').iterdir()):
        if archs(binary) != sorted(ARCHS): raise ValueError('Not universal: ' + str(binary.relative_to(app)))
    provenance = {'halley_base_commit': HALLEY_BASE, 'signum_commit': SIGNUM_COMMIT, 'architecture': 'universal', 'architectures': ARCHS,
        'includeSigningTime': True, 'provider': '/Library/OpenSC/lib/opensc-pkcs11.so', 'cloud_requests_enabled': True, 'hardware_local_only': False, 'build': int(plistlib.loads((ROOT / 'Info.plist').read_bytes())['CFBundleVersion']),
        'halley_commit': read(['git', '-C', ROOT, 'rev-parse', 'HEAD']),
        'experimental_cades_return': True, 'halley_source_dirty': True, 'workerAPI': 'public Swift declarations, internal/unstable Signum app API; pinned exact revision',
        'native': native['sources'], 'native_closure': closure,
        'verification_helper_sha256': sha(verifier), 'cades_cosign': True,
        'toolchain': read(['xcrun', 'swift', '--version']), 'xcode': read(['xcodebuild', '-version']),
        'source_sha256': {str(f.relative_to(ROOT)): sha(f) for f in sorted(ROOT.rglob('*')) if f.is_file()
            and '.git' not in f.parts and f.suffix in ['.swift', '.sh', '.py', '.plist']},
        'signum_source_sha256': {str(f.relative_to(signum)): sha(f) for f in sorted((signum / 'Sources').rglob('*')) if f.is_file()},
        'signum_package_sha256': sha(signum / 'Package.swift'), 'native_manifest_sha256': sha(prefix / 'halley-native-manifest.json')}
    provider = Path('/Library/OpenSC/lib/opensc-pkcs11.so')
    if not provider.is_file(): raise ValueError('Installed OpenSC provider missing')
    provenance['provider_sha256'] = sha(provider)
    provenance['provider_version'] = read(['/Library/OpenSC/bin/opensc-tool', '--version'])
    provenance['provider_load_dependencies'] = dependencies(provider)
    if a.provider_evidence:
        evidence = json.loads(a.provider_evidence.read_text())
        if evidence['files'][str(provider)]['sha256'] != sha(provider): raise ValueError('Provider changed after inventory')
        provenance['provider_evidence'] = evidence
    (resources / 'CAdESBuildProvenance.json').write_text(json.dumps(provenance, indent=2) + '\n')
    # Niente percorsi della macchina di build (es. /Users/<nome>/...) nei binari:
    # le informazioni di debug degli helper li contengono. strip -S toglie solo
    # quelle, i simboli necessari al collegamento restano.
    for binary in [app / 'Contents/MacOS/HalleyMac'] + sorted(helpers.iterdir()) + sorted((app / 'Contents/Frameworks').iterdir()):
        run(['/usr/bin/xcrun', 'strip', '-S', binary])
    for binary in sorted((app / 'Contents/Frameworks').iterdir()) + sorted(helpers.iterdir()):
        run(['/usr/bin/codesign', '--force', '--sign', '-', binary])
    run(['/usr/bin/codesign', '--force', '--sign', '-', app])
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', app])
    manifest = {str(f.relative_to(app)): sha(f) for f in sorted(app.rglob('*')) if f.is_file()}
    (scratch / 'app-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print('Built isolated experimental app: ' + str(app))

if __name__ == '__main__': main()
