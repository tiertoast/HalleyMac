#!/usr/bin/env python3
"""Package an existing, manifest-verified app; never rebuild or re-sign it."""
import argparse
import hashlib
import json
from pathlib import Path
import stat
import subprocess
import zipfile


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def manifest(app):
    entries = {}
    for path in sorted(app.rglob('*')):
        if path.is_symlink():
            raise ValueError('Symlinks are not supported in the preserved app')
        if path.is_file():
            entries[str(path.relative_to(app))] = digest(path)
    return entries


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', type=Path, required=True)
    parser.add_argument('--manifest', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True,
                        help='New output ZIP; existing files are refused')
    args = parser.parse_args()
    app = args.app.resolve()
    expected = json.loads(args.manifest.read_text())
    if app.name != 'HalleyMac.app' or manifest(app) != expected:
        raise ValueError('App does not match the preserved milestone manifest')
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    # ZIP_STORED avoids compression-version differences. Fixed timestamps,
    # sorted paths and fixed permissions make repackaging byte-reproducible.
    with zipfile.ZipFile(args.output, 'x', compression=zipfile.ZIP_STORED) as archive:
        for relative in sorted(expected):
            source = app / relative
            executable = relative in ('Contents/MacOS/HalleyMac',
                                      'Contents/Helpers/HalleySignumBridge')
            entry = zipfile.ZipInfo('HalleyMac.app/' + relative, (2026, 10, 16, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = (stat.S_IFREG | (0o755 if executable else 0o644)) << 16
            archive.writestr(entry, source.read_bytes())
    with zipfile.ZipFile(args.output) as archive:
        assert archive.testzip() is None
        actual = {n.removeprefix('HalleyMac.app/'): hashlib.sha256(archive.read(n)).hexdigest()
                  for n in archive.namelist()}
        if actual != expected:
            raise ValueError('Archive verification failed')
    print(digest(args.output), args.output.name)


if __name__ == '__main__':
    main()
