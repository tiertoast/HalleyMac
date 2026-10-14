"""Test sintetici SAZ: nessun documento, account o segreto reale."""
import io
import tempfile
import unittest
import zipfile
from pathlib import Path
import importlib.util

SOURCE = Path(__file__).resolve().parent.parent/'Tools'/'SignatureUploadForensics'/'analyze_saz.py'
spec = importlib.util.spec_from_file_location('halley_saz', SOURCE)
saz = importlib.util.module_from_spec(spec)
spec.loader.exec_module(saz)

class SAZTests(unittest.TestCase):
    def test_form_whitelist(self):
        fields = saz.extract_fields(b'application/x-www-form-urlencoded',
            b'pin=12345678&file-1=EXAMPLE&destinazione-1=/DOC.pdf.p7m&secret=X&nrec=1234')
        self.assertEqual(fields, ['destinazione-1','file-1','nrec'])

    def test_multipart_whitelist_and_safe_output(self):
        body=(b'--XXX\r\nContent-Disposition: form-data; name="file-0"; filename="SECRET.pdf.p7m"\r\n\r\n'
              b'PIN-VALUE-HERE\r\n--XXX\r\nContent-Disposition: form-data; name="destinazione-0"\r\n\r\n'
              b'/PRIVATE/TOKEN\r\n--XXX\r\nContent-Disposition: form-data; name="userPassword"\r\n\r\nsecret\r\n--XXX--\r\n')
        self.assertEqual(saz.extract_fields(b'multipart/form-data; boundary=XXX',body),
                         ['destinazione-0','file-0'])
        with tempfile.TemporaryDirectory() as t:
            f=Path(t)/'capture.saz'
            req=(b'POST https://comuneprivato.halleyas.com/halley/HH0:HHSHBROW.HBL HTTP/1.1\r\n'
                 b'Host: SECRET\r\nContent-Type: multipart/form-data; boundary=XXX\r\nCookie: CREDENTIALS\r\n\r\n'+body)
            with zipfile.ZipFile(f,'w') as z:
                z.writestr('raw/1_c.txt',req)
                z.writestr('raw/1_s.txt',b'HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n\r\nSESSION-TOKEN-HERE')
            rows=saz.scan(str(f))
            self.assertEqual(len(rows),1)
            self.assertEqual(rows[0]['fields'],['destinazione-0','file-0'])
            self.assertEqual(rows[0]['family'],'HHSHBROW_CANDIDATE')
            output=io.StringIO()
            from contextlib import redirect_stdout
            with redirect_stdout(output):
                self.assertEqual(saz.main([str(f)]),0)
            for bad in ('comuneprivato','SECRET','CREDENTIALS','PIN-VALUE','SESSION-TOKEN','PRIVATE','TOKEN','userPassword'):
                self.assertNotIn(bad,output.getvalue())
            self.assertIn('http=200',output.getvalue())

    def test_browser_only_no_false_upload(self):
        with tempfile.TemporaryDirectory() as t:
            f=Path(t)/'browser_only.saz'
            with zipfile.ZipFile(f,'w') as z:
                z.writestr('raw/2_c.txt',b'POST /halley/SESSIONE HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\nhcsrf=TOKEN&pin=secret')
                z.writestr('raw/2_s.txt',b'HTTP/1.1 200 OK\r\n\r\n')
            rows=saz.scan(str(f))
            self.assertEqual(len(rows),1)
            self.assertFalse(rows[0]['interesting'])

if __name__=='__main__':
    unittest.main()
