import datetime as dt
import socket
import unittest
from unittest import mock

from nqc_sentinel import dnsq
from nqc_sentinel.model import Severity
from nqc_sentinel.posture import collect
from nqc_sentinel.posture.email import analyze_caa, analyze_dmarc, analyze_spf
from nqc_sentinel.posture.headers import analyze_cookies, analyze_headers, parse_csp
from nqc_sentinel.posture.tls import TlsInfo, analyze_tls
from nqc_sentinel.scope import Scope, ScopeError

NOW = dt.datetime(2026, 12, 14, tzinfo=dt.timezone.utc)

HARDENED = {
    "strict-transport-security": ["max-age=31536000; includeSubDomains; preload"],
    "content-security-policy": ["default-src 'self'; script-src 'self' 'nonce-abc'; "
                                "frame-ancestors 'none'"],
    "x-content-type-options": ["nosniff"],
    "referrer-policy": ["strict-origin-when-cross-origin"],
    "permissions-policy": ["camera=()"],
    "server": ["cloudflare"],
    "set-cookie": ["__Host-session=abc; Path=/; Secure; HttpOnly; SameSite=Lax"],
}


def rules(findings):
    return sorted(f.rule for f in findings)


def with_header(**changes):
    headers = {k: list(v) for k, v in HARDENED.items()}
    for key, value in changes.items():
        key = key.replace("_", "-")
        if value is None:
            headers.pop(key, None)
        else:
            headers[key] = [value]
    return headers


class HeadersTest(unittest.TestCase):
    def test_hardened_site_is_clean(self):
        self.assertEqual(analyze_headers(HARDENED), [])

    def test_bare_site(self):
        self.assertEqual(rules(analyze_headers({})), [
            "HDR-CLICKJACKING", "HDR-CSP-MISSING", "HDR-HSTS-MISSING", "HDR-NOSNIFF-MISSING",
            "HDR-PERMISSIONS-POLICY", "HDR-REFERRER-POLICY"])

    def test_hsts_variants(self):
        short = analyze_headers(with_header(strict_transport_security="max-age=3600"))
        self.assertEqual(rules(short), ["HDR-HSTS-NO-SUBDOMAINS", "HDR-HSTS-SHORT"])
        junk = analyze_headers(with_header(strict_transport_security="includeSubDomains"))
        self.assertEqual(rules(junk), ["HDR-HSTS-SHORT"])

    def test_csp_weaknesses(self):
        cases = {
            "script-src 'self' 'unsafe-inline'; frame-ancestors 'self'": ["HDR-CSP-UNSAFE-INLINE"],
            "script-src 'unsafe-inline' 'nonce-x'; frame-ancestors 'self'": [],
            "default-src *; frame-ancestors 'self'": ["HDR-CSP-WILDCARD"],
            "script-src 'self' 'unsafe-eval'; frame-ancestors 'self'": ["HDR-CSP-UNSAFE-EVAL"],
            "img-src *; frame-ancestors 'self'": ["HDR-CSP-NO-SCRIPT-SRC"],
            "script-src 'self'": ["HDR-CLICKJACKING"],
            "script-src 'self'; frame-ancestors *": ["HDR-CLICKJACKING"],
            "script-src https: 'strict-dynamic' 'nonce-x'; frame-ancestors 'none'": [],
        }
        for csp, expected in cases.items():
            self.assertEqual(rules(analyze_headers(with_header(content_security_policy=csp))),
                             expected, csp)

    def test_x_frame_options_covers_framing(self):
        headers = with_header(content_security_policy="script-src 'self'", x_frame_options="DENY")
        self.assertEqual(analyze_headers(headers), [])
        headers = with_header(content_security_policy="script-src 'self'",
                              x_frame_options="ALLOW-FROM https://x")
        self.assertEqual(rules(analyze_headers(headers)), ["HDR-CLICKJACKING"])

    def test_csp_first_directive_wins(self):
        self.assertEqual(parse_csp("script-src 'self'; script-src *")["script-src"], ["'self'"])

    def test_version_disclosure_and_cors(self):
        found = analyze_headers(with_header(server="nginx/1.18.0", x_powered_by="PHP/7.4.3",
                                            access_control_allow_origin="*",
                                            access_control_allow_credentials="true"))
        self.assertEqual(rules(found), ["HDR-CORS-CREDENTIALS", "HDR-VERSION-DISCLOSURE",
                                        "HDR-VERSION-DISCLOSURE"])
        open_cors = analyze_headers(with_header(access_control_allow_origin="*"))
        self.assertEqual(open_cors, [])  # public, credential-less CORS is fine

    def test_cookies(self):
        found = analyze_cookies(["sessionid=1; Path=/", "theme=dark; Secure; HttpOnly; SameSite=Lax",
                                 "lang=es", "XSRF-TOKEN=x; Secure; SameSite=Strict"])
        self.assertEqual([(f.severity, f.evidence) for f in found], [
            (Severity.MEDIUM, "Cookie `sessionid` sin Secure, HttpOnly, SameSite"),
            (Severity.LOW, "Cookie `lang` sin Secure, HttpOnly, SameSite")])
        self.assertNotIn("=1", found[0].evidence)  # cookie values are never echoed


class TlsTest(unittest.TestCase):
    def info(self, days=90, **kw):
        return TlsInfo(True, version="TLSv1.3", not_after=NOW + dt.timedelta(days=days), **kw)

    def test_healthy(self):
        self.assertEqual(analyze_tls(self.info(legacy_accepted=[]), NOW), [])
        self.assertEqual(analyze_tls(self.info(legacy_accepted=None), NOW), [])

    def test_invalid_certificate_is_critical(self):
        found = analyze_tls(TlsInfo(False, error="certificate has expired"), NOW)
        self.assertEqual([(f.rule, f.severity) for f in found],
                         [("TLS-CERT-INVALID", Severity.CRITICAL)])

    def test_expiry_thresholds(self):
        for days, expected in ((5, Severity.HIGH), (13, Severity.HIGH), (14, Severity.MEDIUM),
                               (29, Severity.MEDIUM), (30, None)):
            found = analyze_tls(self.info(days), NOW)
            self.assertEqual(found[0].severity if found else None, expected, days)

    def test_old_protocols(self):
        self.assertEqual(rules(analyze_tls(self.info(legacy_accepted=["TLS 1.0"]), NOW)),
                         ["TLS-LEGACY-ENABLED"])
        old = TlsInfo(True, version="TLSv1.1", not_after=NOW + dt.timedelta(days=90))
        self.assertEqual(rules(analyze_tls(old, NOW)), ["TLS-OLD-NEGOTIATED"])


class EmailTest(unittest.TestCase):
    def test_spf(self):
        cases = {
            (): ["MAIL-SPF-MISSING"],
            ("google-site-verification=abc",): ["MAIL-SPF-MISSING"],
            ("v=spf1 -all", "v=spf1 include:x.com -all"): ["MAIL-SPF-MULTIPLE"],
            ("v=spf1 include:_spf.google.com -all",): [],
            ("V=SPF1 -ALL",): [],
            ("v=spf1 +all",): ["MAIL-SPF-PASS-ALL"],
            ("v=spf1 all",): ["MAIL-SPF-PASS-ALL"],
            ("v=spf1 include:x.com ?all",): ["MAIL-SPF-NEUTRAL"],
            ("v=spf1 include:x.com",): ["MAIL-SPF-NEUTRAL"],
            ("v=spf1 redirect=_spf.x.com",): [],
            ("v=spf1 mx ~all",): ["MAIL-SPF-SOFTFAIL"],
            ("v=spf10 -all",): ["MAIL-SPF-MISSING"],
            ("v=spf1 " + " ".join(f"include:s{i}.x.com" for i in range(11)) + " -all",):
                ["MAIL-SPF-LOOKUPS"],
            ("v=spf1 ip4:1.2.3.4 ip4:5.6.7.8 a mx:m.x.com a/24 -all",): [],
        }
        for records, expected in cases.items():
            self.assertEqual(rules(analyze_spf(list(records))), expected, records)
        self.assertIs(analyze_spf(["v=spf1 +all"])[0].severity, Severity.CRITICAL)

    def test_dmarc(self):
        cases = {
            (): ["MAIL-DMARC-MISSING"],
            ("v=DMARC1; p=reject; rua=mailto:d@x.com",): [],
            ("v=DMARC1;p=reject;rua=mailto:d@x.com", "v=DMARC1; p=none"): ["MAIL-DMARC-MULTIPLE"],
            ("v=DMARC1; p=none; rua=mailto:d@x.com",): ["MAIL-DMARC-NONE"],
            ("v=DMARC1; p=quarantine; pct=50",):
                ["MAIL-DMARC-NO-REPORTS", "MAIL-DMARC-PCT", "MAIL-DMARC-QUARANTINE"],
            ("v=DMARC1; rua=mailto:d@x.com",): ["MAIL-DMARC-INVALID"],
            ("v=DMARC1; p=rejectt; rua=mailto:d@x.com",): ["MAIL-DMARC-INVALID"],
            ("v=DMARC1; P=REJECT; RUA=mailto:d@x.com",): [],
        }
        for records, expected in cases.items():
            self.assertEqual(rules(analyze_dmarc(list(records))), expected, records)

    def test_caa(self):
        self.assertEqual(analyze_caa([(0, "issue", "letsencrypt.org")]), [])
        self.assertEqual(rules(analyze_caa([])), ["DNS-CAA-MISSING"])
        self.assertEqual(rules(analyze_caa([(0, "iodef", "mailto:x@x.com")])), ["DNS-CAA-MISSING"])


def addrinfo(*addresses):
    return [(socket.AF_INET, socket.SOCK_STREAM, 6, "", (a, 0)) for a in addresses]


SCOPE = Scope.from_dict({"authorized": [{"domain": "example.com", "include_subdomains": True,
                                         "authorized_by": "Dueña", "expires": "2027-01-01"}]})


class CollectTest(unittest.TestCase):
    def test_private_and_mixed_addresses_are_refused(self):
        for answer in (["10.0.0.5"], ["127.0.0.1"], ["169.254.169.254"], ["192.168.1.1"],
                       ["93.184.216.34", "10.0.0.5"], ["::1"], ["fe80::1%eth0"], ["100.64.0.1"]):
            with mock.patch("socket.getaddrinfo", return_value=addrinfo(*answer)):
                with self.assertRaises(collect.CollectError, msg=answer):
                    collect.resolve_public("example.com")
        with mock.patch("socket.getaddrinfo", return_value=addrinfo("93.184.216.34")):
            self.assertEqual(collect.resolve_public("example.com"), ["93.184.216.34"])

    def test_out_of_scope_host_touches_no_network(self):
        with mock.patch("socket.getaddrinfo") as resolve, \
                mock.patch("socket.create_connection") as connect, \
                mock.patch("socket.socket") as sock:
            with self.assertRaises(ScopeError):
                collect.audit("victim.org", SCOPE, NOW)
        for spy in (resolve, connect, sock):
            spy.assert_not_called()

    def patched_audit(self, host, tls, headers, dns):
        def fake_fetch(h, address, path, timeout):
            if path == "/":
                return tls, 200 if tls.verified else None, headers, b""
            return tls, 200, {}, b"Contact: mailto:sec@example.com\n"

        def fake_dns(name, rtype, resolver, timeout):
            value = dns.get((name, rtype), [])
            if isinstance(value, Exception):
                raise value
            return value

        with mock.patch.object(collect, "resolve_public", return_value=["93.184.216.34"]), \
                mock.patch.object(collect, "fetch_https", side_effect=fake_fetch), \
                mock.patch.object(collect, "probe_legacy_tls", return_value=[]), \
                mock.patch.object(collect, "check_http_redirect", return_value=None), \
                mock.patch.object(dnsq, "query", side_effect=fake_dns) as query:
            report = collect.audit(host, SCOPE, NOW)
        return report, [call.args[:2] for call in query.call_args_list]

    def test_clean_audit_scores_100(self):
        good = TlsInfo(True, version="TLSv1.3", not_after=NOW + dt.timedelta(days=80))
        report, queries = self.patched_audit("www.example.com", good, HARDENED, {
            ("example.com", dnsq.TXT): ["v=spf1 -all"],
            ("_dmarc.example.com", dnsq.TXT): ["v=DMARC1; p=reject; rua=mailto:a@example.com"],
            ("example.com", dnsq.CAA): [(0, "issue", "letsencrypt.org")],
        })
        self.assertEqual((report.findings, report.score, report.grade), ([], 100, "A"))
        # www: mail checked on the parent; CAA climbs from the host to the parent.
        self.assertEqual(queries, [("example.com", dnsq.TXT), ("_dmarc.example.com", dnsq.TXT),
                                   ("www.example.com", dnsq.CAA), ("example.com", dnsq.CAA)])

    def test_invalid_certificate_skips_header_checks_and_dns_failure_is_noted(self):
        bad = TlsInfo(False, error="self-signed certificate")
        report, _ = self.patched_audit("example.com", bad, {}, {
            ("example.com", dnsq.TXT): dnsq.DnsError("timeout"),
            ("_dmarc.example.com", dnsq.TXT): [],
            ("example.com", dnsq.CAA): [(0, "issue", "x")],
        })
        self.assertEqual(rules(report.findings), ["MAIL-DMARC-MISSING", "TLS-CERT-INVALID"])
        self.assertEqual(report.grade, "F")
        self.assertTrue(any("SPF" in n for n in report.notes))
        self.assertTrue(any("Cabeceras no revisadas" in n for n in report.notes))

    def test_unreachable_site_still_gets_dns_checks(self):
        with mock.patch.object(collect, "resolve_public",
                               side_effect=collect.CollectError("sin DNS")), \
                mock.patch.object(dnsq, "query", return_value=[]):
            report = collect.audit("example.com", SCOPE, NOW)
        self.assertEqual(rules(report.findings),
                         ["DNS-CAA-MISSING", "MAIL-DMARC-MISSING", "MAIL-SPF-MISSING"])
        self.assertTrue(any("Revisión web omitida" in n for n in report.notes))


if __name__ == "__main__":
    unittest.main()
