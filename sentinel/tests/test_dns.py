import struct
import unittest

from nqc_sentinel import dnsq
from nqc_sentinel.dnsq import CAA, MX, TXT, DnsError, build_query, encode_name, parse_response

TXID = 0x1234


def response(name, rtype, rdatas, flags=0x8180, txid=TXID, qname=None):
    msg = struct.pack("!HHHHHH", txid, flags, 1, len(rdatas), 0, 0)
    msg += encode_name(qname or name) + struct.pack("!HH", rtype, 1)
    for rdata in rdatas:
        msg += b"\xc0\x0c" + struct.pack("!HHIH", rtype, 1, 300, len(rdata)) + rdata
    return msg


def txt(*chunks):
    return b"".join(bytes([len(c)]) + c for c in chunks)


class DnsTest(unittest.TestCase):
    def test_query_layout(self):
        q = build_query("Example.com.", TXT, TXID)
        self.assertEqual(q[:2], b"\x12\x34")
        self.assertEqual(q[12:], b"\x07Example\x03com\x00\x00\x10\x00\x01")

    def test_txt_joins_chunks(self):
        msg = response("example.com", TXT, [txt(b"v=spf1 ", b"-all"), txt(b"other")])
        self.assertEqual(parse_response(msg, "example.com", TXT, TXID), ["v=spf1 -all", "other"])

    def test_mx_with_compressed_host(self):
        rdata = struct.pack("!H", 10) + b"\x04mail\xc0\x0c"
        msg = response("example.com", MX, [rdata])
        self.assertEqual(parse_response(msg, "example.com", MX, TXID), [(10, "mail.example.com")])

    def test_caa(self):
        msg = response("example.com", CAA, [b"\x00\x05issueletsencrypt.org"])
        self.assertEqual(parse_response(msg, "example.com", CAA, TXID),
                         [(0, "issue", "letsencrypt.org")])

    def test_nxdomain_and_nodata_are_empty(self):
        self.assertEqual(parse_response(response("a.example.com", TXT, [], flags=0x8183),
                                        "a.example.com", TXT, TXID), [])
        self.assertEqual(parse_response(response("example.com", TXT, []),
                                        "example.com", TXT, TXID), [])

    def test_other_record_types_are_skipped(self):
        msg = struct.pack("!HHHHHH", TXID, 0x8180, 1, 1, 0, 0)
        msg += encode_name("example.com") + struct.pack("!HH", TXT, 1)
        msg += b"\xc0\x0c" + struct.pack("!HHIH", 5, 1, 300, 2) + b"\xc0\x0c"  # CNAME
        self.assertEqual(parse_response(msg, "example.com", TXT, TXID), [])

    def test_spoofed_or_mismatched_replies_are_rejected(self):
        good = response("example.com", TXT, [txt(b"x")])
        with self.assertRaisesRegex(DnsError, "transaction"):
            parse_response(good, "example.com", TXT, TXID + 1)
        with self.assertRaisesRegex(DnsError, "question"):
            parse_response(response("example.com", TXT, [], qname="evil.com"),
                           "example.com", TXT, TXID)
        with self.assertRaisesRegex(DnsError, "not a response"):
            parse_response(response("example.com", TXT, [], flags=0x0100), "example.com", TXT, TXID)
        with self.assertRaisesRegex(DnsError, "rcode 2"):
            parse_response(response("example.com", TXT, [], flags=0x8182), "example.com", TXT, TXID)

    def test_compression_loop_terminates(self):
        msg = struct.pack("!HHHHHH", TXID, 0x8180, 1, 0, 0, 0) + b"\xc0\x0c"
        with self.assertRaisesRegex(DnsError, "loop"):
            parse_response(msg, "example.com", TXT, TXID)

    def test_every_truncation_fails_cleanly(self):
        rdata = struct.pack("!H", 10) + b"\x04mail\xc0\x0c"
        for good, rtype in ((response("example.com", TXT, [txt(b"hello world")]), TXT),
                            (response("example.com", MX, [rdata]), MX),
                            (response("example.com", CAA, [b"\x00\x05issuex.org"]), CAA)):
            for cut in range(len(good)):
                with self.assertRaises(DnsError, msg=f"type {rtype} cut at {cut}"):
                    parse_response(good[:cut], "example.com", rtype, TXID)

    def test_garbage_never_raises_anything_but_dns_error(self):
        import random
        rng = random.Random(7)
        base = bytearray(response("example.com", MX, [struct.pack("!H", 1) + b"\x01a\xc0\x0c"]))
        for _ in range(3000):
            data = bytearray(base)
            for _ in range(rng.randint(1, 4)):
                data[rng.randrange(len(data))] = rng.randrange(256)
            try:
                parse_response(bytes(data), "example.com", MX, TXID)
            except DnsError:
                pass

    def test_bad_names(self):
        for name in ("a..com", "x" * 64 + ".com"):
            with self.assertRaises(DnsError):
                encode_name(name)

    def test_truncated_flag_is_reported(self):
        with self.assertRaisesRegex(DnsError, "^truncated$"):
            parse_response(response("example.com", TXT, [], flags=0x8380), "example.com", TXT, TXID)

    def test_unreachable_resolver_is_a_dns_error(self):
        with self.assertRaises(DnsError):
            dnsq.query("example.com", TXT, resolver="not an address", timeout=0.2)


if __name__ == "__main__":
    unittest.main()
