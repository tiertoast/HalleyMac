#!/usr/bin/env python3
"""Unisce due prefissi nativi (arm64 + x86_64) in un prefisso universale.

I prefissi vengono da prepare_signum_native_0.8.py (--arch arm64 / --arch x86_64)
oppure, per la verifica del cofirmatario, da build_pades_native_0.8.sh. Nessuna
rete e nessuna installazione globale: si scrive solo in una nuova cartella.

- Mach-O (dylib, librerie statiche, eseguibili): lipo -create.
- Collegamenti simbolici: devono coincidere.
- File di testo con il percorso del prefisso (.pc, .la, *-config, cmake):
  il percorso viene riscritto; dopo, i contenuti devono coincidere.
- Header diversi per architettura: unificati con #if defined(__arm64__).
- Qualsiasi altra differenza blocca l'unione.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

MACHO = {b'\xcf\xfa\xed\xfe', b'\xca\xfe\xba\xbe', b'!<ar'}
PATH_TEXT = ('.pc', '.la', '.cmake', '.sh')

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def is_macho(path):
    with path.open('rb') as f:
        return f.read(4) in MACHO

def archs(path):
    return subprocess.check_output(['/usr/bin/lipo', '-archs', str(path)], text=True).split()

def entries(prefix):
    return {str(p.relative_to(prefix)) for p in prefix.rglob('*') if p.is_file() or p.is_symlink()}

def merge(arm, intel, out):
    if out.exists(): raise ValueError('Output must be new: ' + str(out))
    manifests = [json.loads((p / 'halley-native-manifest.json').read_text()) for p in (arm, intel)]
    if [m.get('architecture') for m in manifests] != ['arm64', 'x86_64']:
        raise ValueError('Expected an arm64 and an x86_64 prefix')
    if manifests[0].get('sources') != manifests[1].get('sources'):
        raise ValueError('The two prefixes were built from different sources')
    for prefix, manifest in zip((arm, intel), manifests):
        for name, expected in manifest['files'].items():
            if digest(prefix / name) != expected: raise ValueError('Prefix changed after its build: ' + name)
    names = entries(arm) - {'halley-native-manifest.json'}
    other = entries(intel) - {'halley-native-manifest.json'}
    if names != other:
        raise ValueError('Different file sets: only arm64 ' + str(sorted(names - other)[:5]) +
                         ', only x86_64 ' + str(sorted(other - names)[:5]))
    out.mkdir(parents=True)
    report = {'lipo': 0, 'identical': 0, 'rewritten_paths': 0, 'arch_headers': []}
    for name in sorted(names):
        a, b, dest = arm / name, intel / name, out / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        if a.is_symlink() or b.is_symlink():
            if not (a.is_symlink() and b.is_symlink()) or a.readlink() != b.readlink():
                raise ValueError('Symlink mismatch: ' + name)
            dest.symlink_to(a.readlink()); continue
        if is_macho(a):
            if archs(a) != ['arm64'] or archs(b) != ['x86_64']: raise ValueError('Unexpected slice in ' + name)
            subprocess.run(['/usr/bin/lipo', '-create', str(a), str(b), '-output', str(dest)], check=True)
            shutil.copymode(a, dest); report['lipo'] += 1; continue
        da, db = a.read_bytes(), b.read_bytes()
        if da == db:
            shutil.copy2(a, dest); report['identical'] += 1; continue
        ta = da.replace(str(arm).encode(), str(out).encode())
        tb = db.replace(str(intel).encode(), str(out).encode())
        if ta == tb and (name.endswith(PATH_TEXT) or '/bin/' in '/' + name):
            dest.write_bytes(ta); shutil.copymode(a, dest); report['rewritten_paths'] += 1; continue
        if name.startswith('include/') and name.endswith('.h'):
            dest.write_bytes(b'/* Header unificato arm64/x86_64 da merge_universal_prefix_0.8.py */\n'
                             b'#if defined(__arm64__) || defined(__aarch64__)\n' + da +
                             b'\n#elif defined(__x86_64__)\n' + db +
                             b'\n#else\n#error "Architettura non supportata"\n#endif\n')
            report['arch_headers'].append(name); continue
        raise ValueError('Files differ between architectures: ' + name)
    # libxml2/xmlsec registrano percorsi assoluti del prefisso in cui sono stati
    # compilati, diversi per ciascuna architettura: diventano @rpath/<nome>,
    # come OpenSSL. Il packager risolve @rpath nel prefisso universale.
    report['install_names'] = 0
    for path in sorted(out.rglob('*')):
        if path.is_symlink() or not path.is_file() or not is_macho(path) or path.suffix == '.a': continue
        lines = subprocess.check_output(['/usr/bin/otool', '-L', str(path)], text=True).splitlines()
        refs = {l.strip().split(' (compatibility')[0] for l in lines if l.startswith(('\t', ' '))}
        args = []
        for ref in sorted(refs):
            if ref.startswith((str(arm) + '/', str(intel) + '/')):
                args += ['-change', ref, '@rpath/' + Path(ref).name]
                if path.suffix == '.dylib' and Path(ref).name == path.name and '-id' not in args:
                    args += ['-id', '@rpath/' + path.name]
        if args:
            subprocess.run(['/usr/bin/install_name_tool'] + args + [str(path)], check=True,
                           stderr=subprocess.DEVNULL)
            report['install_names'] += 1
        leftover = subprocess.check_output(['/usr/bin/otool', '-L', str(path)], text=True)
        if str(arm) in leftover or str(intel) in leftover: raise ValueError('Absolute prefix path left in ' + str(path))
    manifest = {'architecture': 'universal', 'slices': ['arm64', 'x86_64'],
                'deploymentTarget': manifests[0]['deploymentTarget'], 'sources': manifests[0]['sources'],
                'slice_manifests_sha256': {'arm64': digest(arm / 'halley-native-manifest.json'),
                                           'x86_64': digest(intel / 'halley-native-manifest.json')},
                'merge': report,
                'files': {str(p.relative_to(out)): digest(p) for p in sorted(out.rglob('*'))
                          if p.is_file() and not p.is_symlink()}}
    (out / 'halley-native-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    return report

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--arm64', required=True, type=Path)
    p.add_argument('--x86_64', required=True, type=Path)
    p.add_argument('--output', required=True, type=Path)
    a = p.parse_args()
    r = merge(a.arm64.resolve(), a.x86_64.resolve(), a.output.resolve())
    print(f"Universal prefix ready: {a.output} ({r['lipo']} Mach-O, {r['identical']} identical, "
          f"{r['rewritten_paths']} path rewrites, {len(r['arch_headers'])} per-arch headers)")
