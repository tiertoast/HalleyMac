#!/usr/bin/env python3
"""Analizza un SAZ Fiddler in locale: stampa solo metadati consentiti.
Mai stampare URL, header, nomi arbitrari di campi o file, valori, PIN,
cookie, body, certificati o testo di risposta. Nessuna connessione di rete.
"""
from __future__ import annotations
import argparse
import re
import sys
import zipfile
from collections import Counter
from urllib.parse import unquote_to_bytes, urlsplit

MAX_MEMBER = 32 * 1024 * 1024
MAX_SESSIONS = 4000
FIELDS = re.compile(rb"^(?:file-\d{1,3}|destinazione-\d{1,3}|nrec|zipfirma)$", re.I)
NAME = re.compile(rb'(?:^|;)\s*name\s*=\s*(?:"([^"]{1,80})"|([^;\s]{1,80}))', re.I)
BOUNDARY = re.compile(rb'(?:^|;)\s*boundary\s*=\s*(?:"([^"]{1,160})"|([^;\s]{1,160}))', re.I)
HTTP_REQUEST = re.compile(rb'^(GET|POST|PUT|PATCH|CONNECT)\s+(\S{1,4096})\s+HTTP/1\.[01]$', re.I)
HTTP_RESPONSE = re.compile(rb'^HTTP/1\.[01]\s+(\d{3})(?:\s|$)', re.I)

def get_http(data: bytes):
    data = data.lstrip(b'\xef\xbb\xbf')
    header, sep, body = data.partition(b'\r\n\r\n')
    if not sep:
        header, sep, body = data.partition(b'\n\n')
    lines = header.splitlines()
    if not lines:
        return b'', {}, b''
    headers = {}
    for line in lines[1:]:
        key, sep, value = line.partition(b':')
        if sep:
            key = key.strip().lower()
            if key in (b'content-type', b'transfer-encoding'):
                headers[key] = value.strip()
    return lines[0].strip(), headers, body if sep else b''

def allowlist_field(raw: bytes) -> str | None:
    try:
        key = unquote_to_bytes(raw).strip()
        if FIELDS.fullmatch(key):
            return key.decode('ascii').lower()
    except (UnicodeError, ValueError):
        pass
    return None

def extract_fields(ctype: bytes, body: bytes) -> list[str]:
    ct = ctype.lower()
    result = []
    if ct.startswith(b'application/x-www-form-urlencoded'):
        for item in body.split(b'&')[:1000]:
            field = allowlist_field(item.partition(b'=')[0])
            if field is not None:
                result.append(field)
    elif ct.startswith(b'multipart/form-data'):
        m = BOUNDARY.search(ctype)
        if not m:
            return []
        boundary = m.group(1) or m.group(2)
        if not boundary or b'\r' in boundary or b'\n' in boundary:
            return []
        for part in body.split(b'--' + boundary)[1:101]:
            headers = part.split(b'\r\n\r\n', 1)[0]
            if len(headers) > 8192:
                continue
            for line in headers.splitlines():
                if line.lower().startswith(b'content-disposition:'):
                    n = NAME.search(line.partition(b':')[2])
                    if n:
                        field = allowlist_field(n.group(1) or n.group(2))
                        if field is not None:
                            result.append(field)
                    break
    return sorted(set(result))

def family(raw_url: bytes) -> str:
    try:
        path = urlsplit(raw_url.decode('ascii', errors='ignore')).path.upper()
        if path.endswith('/HH0:HHSHBROW.HBL'):
            return 'HHSHBROW_CANDIDATE'
        if 'SESSIPLG' in path:
            return 'SESSIPLG'
        if 'SESSIONE' in path:
            return 'SESSIONE'
        if path.endswith('.HBL'):
            return 'OTHER_HBL'
    except ValueError:
        pass
    return 'OTHER'

def scan(path: str) -> list[dict]:
    results = []
    try:
        with zipfile.ZipFile(path) as z:
            names = set(z.namelist())
            sessions = sorted((n for n in names if re.fullmatch(r'raw/\d+_c\.txt', n, flags=re.I)),
                              key=lambda x: int(re.search(r'(\d+)_c', x, re.I).group(1)))[:MAX_SESSIONS]
            for name in sessions:
                other = re.sub(r'_c\.txt$', '_s.txt', name, flags=re.I)
                if z.getinfo(name).file_size > MAX_MEMBER:
                    continue
                first, hdr, body = get_http(z.read(name))
                m = HTTP_REQUEST.fullmatch(first)
                if not m or m.group(1).upper() not in (b'POST', b'PUT', b'PATCH'):
                    continue
                ctype = hdr.get(b'content-type', b'')
                fields = extract_fields(ctype, body)
                kind = ('multipart' if ctype.lower().startswith(b'multipart/form-data')
                        else 'form' if ctype.lower().startswith(b'application/x-www-form-urlencoded')
                        else 'other')
                status = 'unknown'
                if other in names and z.getinfo(other).file_size <= MAX_MEMBER:
                    line, _, _ = get_http(z.read(other))
                    match = HTTP_RESPONSE.match(line)
                    if match:
                        status = match.group(1).decode('ascii')
                group = family(m.group(2))
                results.append(dict(method=m.group(1).decode('ascii').upper(), kind=kind,
                                    family=group, fields=fields, http=status,
                                    interesting=kind=='multipart' or bool(fields) or group=='HHSHBROW_CANDIDATE'))
    except (OSError, zipfile.BadZipFile, zipfile.LargeZipFile, RuntimeError, KeyError, EOFError):
        raise ValueError('Archivio SAZ non leggibile o incompleto') from None
    return results

def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description='Analisi locale SAZ: solo metadati autorizzati')
    parser.add_argument('saz', help='percorso locale al SAZ; mai condividere archivio originale')
    args = parser.parse_args(argv)
    try:
        rows = scan(args.saz)
    except ValueError:
        print('ERRORE: archivio SAZ non leggibile o incompleto.', file=sys.stderr)
        return 2
    kinds = Counter(r['kind'] for r in rows)
    print('SAZ locale | POST/PUT/PATCH:', len(rows), '| multipart:', kinds['multipart'])
    print('NOTA: il solo HTTP 200 non dimostra l’accettazione della firma.')
    selected = [r for r in rows if r['interesting']]
    for index, row in enumerate(selected, start=1):
        print(f"Candidato {index}: method={row['method']}, kind={row['kind']}, "
              f"endpoint={row['family']}, campi={','.join(row['fields']) or '(nessuno autorizzato)'}, "
              f"http={row['http']}")
    if not any(r['kind']=='multipart' and any(f.startswith('file-') for f in r['fields']) for r in rows):
        print('RISULTATO: nessun multipart con file-N osservato. Copertura plugin non dimostrata.')
    print('Nessun URL, PIN, body, cookie o nome documento stampato; nessuna rete utilizzata.')
    return 0

if __name__ == '__main__':
    sys.exit(main())
