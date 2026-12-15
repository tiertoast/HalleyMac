#!/usr/bin/env python3
"""Pinned CAdES-only native dependency closure; private prefix, no global install.

Versions/digests match Signum 0.7 Beta Build 14. PoDoFo/FreeType are not
required by the attached CAdES bridge and are deliberately not built or shipped.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tarfile

INPUTS = {
    'openssl': ('openssl-3.5.6.tar.gz', 'openssl-3.5.6',
        'deae7c80cba99c4b4f940ecadb3c3338b13cb77418409238e57d7f31f2a3b736',
        'https://github.com/openssl/openssl/releases/download/openssl-3.5.6/openssl-3.5.6.tar.gz'),
    'libxml2': ('libxml2-2.15.4.tar.xz', 'libxml2-2.15.4',
        '98087fd181d9070724f3fbc65c7377db03038eb92bd882374daff44940138821',
        'https://download.gnome.org/sources/libxml2/2.15/libxml2-2.15.4.tar.xz'),
    'xmlsec': ('xmlsec1-1.3.12.tar.gz', 'xmlsec1-1.3.12',
        '24045199af12d93fe5fdbbbf7e386e823e4842071e9432e2b90ac108b889a923',
        'https://github.com/lsh123/xmlsec/releases/download/1.3.12/xmlsec1-1.3.12.tar.gz'),
}

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def download(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for name, (archive, _, expected, url) in INPUTS.items():
        target = folder / archive
        if not target.exists():
            part = target.with_suffix(target.suffix + '.partial')
            subprocess.run(['/usr/bin/curl', '--fail', '--location', '--proto', '=https',
                            '--connect-timeout', '20', '--max-time', '180', '-o', str(part), url], check=True)
            if digest(part) != expected: raise ValueError('Source digest mismatch: ' + name)
            part.rename(target)
        if digest(target) != expected: raise ValueError('Source digest mismatch: ' + name)
    print('PASS: three native source archives match the Signum Beta digests', flush=True)

OPENSSL_TARGETS = {'arm64': 'darwin64-arm64-cc', 'x86_64': 'darwin64-x86_64-cc'}
AUTOTOOLS_HOSTS = {'arm64': 'aarch64-apple-darwin', 'x86_64': 'x86_64-apple-darwin'}

def build(archives, output, arch='arm64'):
    for archive, _, expected, _ in INPUTS.values():
        if digest(archives / archive) != expected: raise ValueError('Unexpected native source')
    output.mkdir(parents=True, exist_ok=False)
    sources = output / 'sources'; sources.mkdir()
    for archive, _, _, _ in INPUTS.values():
        with tarfile.open(archives / archive) as tar:
            for entry in tar.getmembers():
                dest = (sources / entry.name).resolve()
                if sources not in dest.parents or entry.isdev(): raise ValueError('Unsafe source path')
                if entry.issym() or entry.islnk():
                    link = (dest.parent / entry.linkname).resolve() if entry.issym() else (sources / entry.linkname).resolve()
                    if sources not in link.parents: raise ValueError('Unsafe source link')
            tar.extractall(sources)
    prefix = output / 'prefix'
    sdk = subprocess.check_output(['xcrun', '--sdk', 'macosx', '--show-sdk-path'], text=True).strip()
    env = {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': os.environ['HOME'], 'SDKROOT': sdk,
           'MACOSX_DEPLOYMENT_TARGET': '13.0', 'PKG_CONFIG_LIBDIR': '/nonexistent', 'LC_ALL': 'C'}
    def run(args, cwd, custom=None):
        subprocess.run([str(x) for x in args], cwd=cwd, env=custom or env, check=True)
    ssl = output / 'openssl-build'; ssl.mkdir()
    run(['/usr/bin/perl', '../sources/openssl-3.5.6/Configure', OPENSSL_TARGETS[arch],
         '--prefix=/signum-native', '--openssldir=/etc/ssl', 'shared', 'no-tests', 'no-module',
         'no-engine', '-mmacosx-version-min=13.0'], ssl)
    run(['/usr/bin/make', '-j6'], ssl)
    stage = output / 'openssl-install'
    run(['/usr/bin/make', 'install_sw', 'DESTDIR=' + str(stage)], ssl)
    (stage / 'signum-native').rename(prefix)
    for pc in (prefix / 'lib/pkgconfig').glob('*.pc'):
        pc.write_text(pc.read_text().replace('/signum-native', str(prefix)))
    for lib in ['libcrypto.3.dylib', 'libssl.3.dylib']:
        args = ['/usr/bin/install_name_tool', '-id', '@rpath/' + lib]
        if lib.startswith('libssl'):
            args += ['-change', '/signum-native/lib/libcrypto.3.dylib', '@rpath/libcrypto.3.dylib']
        run(args + [prefix / 'lib' / lib], output)
    env.update(PKG_CONFIG_PATH=str(prefix / 'lib/pkgconfig'), PKG_CONFIG_LIBDIR=str(prefix / 'lib/pkgconfig'),
               PKG_CONFIG='/opt/homebrew/bin/pkg-config')
    # Su un Mac Apple Silicon la parte Intel si compila in cross (gira poi sotto Rosetta per i test).
    xmlenv = dict(env, CFLAGS='-O2 -arch ' + arch + ' -mmacosx-version-min=13.0 -ffile-prefix-map=' + str(output) + '=.',
                  LDFLAGS='-arch ' + arch)
    host = ['--host=' + AUTOTOOLS_HOSTS[arch], '--build=' + AUTOTOOLS_HOSTS[os.uname().machine]]
    for name, options in [
        ('libxml2', ['--without-python', '--without-lzma', '--without-zlib', '--sysconfdir=/etc']),
        ('xmlsec', ['--with-openssl=' + str(prefix), '--with-libxml=' + str(prefix),
                    '--without-libxslt', '--without-gnutls', '--without-nss', '--disable-crypto-dl'])]:
        folder = sources / INPUTS[name][1]
        run(['./configure', '--prefix=' + str(prefix)] + host + options, folder, xmlenv)
        run(['/usr/bin/make', '-j6'], folder, xmlenv)
        run(['/usr/bin/make', 'install'], folder, xmlenv)
    notices = prefix / 'share/halley-signum-notices'; notices.mkdir(parents=True)
    for name, path in [('OpenSSL.txt', 'openssl-3.5.6/LICENSE.txt'),
                       ('libxml2.txt', 'libxml2-2.15.4/Copyright'), ('xmlsec.txt', 'xmlsec1-1.3.12/Copyright')]:
        (notices / name).write_bytes((sources / path).read_bytes())
    for lib in (prefix / 'lib').glob('*.dylib'):
        if not lib.is_symlink():
            built = subprocess.check_output(['/usr/bin/lipo', '-archs', str(lib)], text=True).strip()
            if built != arch: raise ValueError(f'{lib.name}: built {built}, expected {arch}')
    manifest = {'architecture': arch, 'deploymentTarget': '13.0',
                'sources': {name: {'archive': v[0], 'version': v[1], 'sha256': v[2], 'url': v[3]} for name, v in INPUTS.items()},
                'files': {str(p.relative_to(prefix)): digest(p) for p in sorted(prefix.rglob('*')) if p.is_file()}}
    (prefix / 'halley-native-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print('Native prefix ready: ' + str(prefix), flush=True)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['download', 'build'])
    parser.add_argument('--archives', required=True, type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--arch', choices=sorted(OPENSSL_TARGETS), default='arm64')
    args = parser.parse_args()
    if args.action == 'download': download(args.archives.resolve())
    else:
        if args.output is None: parser.error('--output required for build')
        build(args.archives.resolve(), args.output.resolve(), args.arch)
