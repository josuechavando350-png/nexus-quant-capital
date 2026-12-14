"""Real sockets against servers on localhost: exercises the collectors' I/O paths."""
import http.server
import shutil
import ssl
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

from nqc_sentinel.posture import collect


class Handler(http.server.BaseHTTPRequestHandler):
    redirect = False

    def do_GET(self):
        if self.redirect:
            self.send_response(301)
            self.send_header("Location", "https://test.example/")
        else:
            self.send_response(200)
            self.send_header("Strict-Transport-Security", "max-age=31536000")
            self.send_header("Set-Cookie", "a=1")
            self.send_header("Set-Cookie", "b=2")
        self.send_header("Content-Length", "2")
        self.end_headers()
        self.wfile.write(b"ok")

    def log_message(self, *args):
        pass


def serve(handler, context=None):
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    if context:
        server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


@unittest.skipUnless(shutil.which("openssl"), "openssl CLI not available")
class LocalTlsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cert, key = Path(cls.tmp.name) / "c.pem", Path(cls.tmp.name) / "k.pem"
        subprocess.run(
            ["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "30",
             "-keyout", str(key), "-out", str(cert), "-subj", "/CN=test.example",
             "-addext", "subjectAltName=DNS:test.example"],
            check=True, capture_output=True)
        cls.cert = str(cert)
        server_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server_ctx.load_cert_chain(cls.cert, str(key))
        cls.server = serve(Handler, server_ctx)
        cls.port = cls.server.server_address[1]

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.tmp.cleanup()

    def test_untrusted_certificate_is_reported_not_bypassed(self):
        info, status, headers, body = collect.fetch_https("test.example", "127.0.0.1", "/",
                                                          5, port=self.port)
        self.assertFalse(info.verified)
        self.assertTrue(info.error)
        self.assertEqual((status, headers, body), (None, {}, b""))

    def test_wrong_host_name_fails_verification(self):
        trusted = ssl.create_default_context(cafile=self.cert)
        info, *_ = collect.fetch_https("other.example", "127.0.0.1", "/", 5,
                                       port=self.port, context=trusted)
        self.assertFalse(info.verified)

    def test_trusted_handshake_collects_tls_and_headers(self):
        trusted = ssl.create_default_context(cafile=self.cert)
        info, status, headers, body = collect.fetch_https("test.example", "127.0.0.1", "/",
                                                          5, port=self.port, context=trusted)
        self.assertTrue(info.verified)
        self.assertIn(info.version, ("TLSv1.2", "TLSv1.3"))
        self.assertTrue(info.cipher)
        days = (info.not_after - collect.dt.datetime.now(collect.dt.timezone.utc)).days
        self.assertIn(days, (29, 30))
        self.assertEqual((status, body), (200, b"ok"))
        self.assertEqual(headers["set-cookie"], ["a=1", "b=2"])
        self.assertEqual(headers["strict-transport-security"], ["max-age=31536000"])

    def test_closed_port_raises_collect_error(self):
        closed = serve(Handler)
        port = closed.server_address[1]
        closed.shutdown()
        closed.server_close()
        with self.assertRaises(collect.CollectError):
            collect.fetch_https("test.example", "127.0.0.1", "/", 2, port=port)
        self.assertIsNone(collect.check_http_redirect("test.example", "127.0.0.1", 2, port=port))


class LocalHttpTest(unittest.TestCase):
    def check(self, redirect):
        handler = type("H", (Handler,), {"redirect": redirect})
        server = serve(handler)
        try:
            return collect.check_http_redirect("test.example", "127.0.0.1", 5,
                                               port=server.server_address[1])
        finally:
            server.shutdown()
            server.server_close()

    def test_redirect_to_https_is_fine(self):
        self.assertIsNone(self.check(True))

    def test_plain_http_content_is_flagged(self):
        finding = self.check(False)
        self.assertEqual(finding.rule, "HTTP-NO-REDIRECT")
        self.assertIn("200", finding.evidence)


if __name__ == "__main__":
    unittest.main()
