import datetime as dt
import json
import tempfile
import unittest
from pathlib import Path

from nqc_sentinel import ledger
from nqc_sentinel.model import Finding, Report, Severity
from nqc_sentinel.report import to_markdown
from nqc_sentinel.scope import Scope, ScopeError, normalize_host

TODAY = dt.date(2026, 12, 14)


def finding(sev, rule="R"):
    return Finding(rule, sev, "t", "e", "r", "tls")


def scope(**over):
    entry = {"domain": "example.com", "include_subdomains": True,
             "authorized_by": "Dueña", "expires": "2027-01-01"}
    entry.update(over)
    return Scope.from_dict({"authorized": [entry]})


class ModelTest(unittest.TestCase):
    def test_score_and_grade(self):
        r = Report("x", "posture", "2026-12-14T00:00:00Z")
        self.assertEqual((r.score, r.grade), (100, "A"))
        r.findings += [finding(Severity.HIGH, "A"), finding(Severity.MEDIUM, "B")]
        self.assertEqual((r.score, r.grade), (72, "C"))

    def test_repeats_of_one_rule_have_diminishing_weight(self):
        r = Report("x", "code", "t", [finding(Severity.LOW)] * 31)
        self.assertEqual((r.score, r.grade), (94, "A"))  # 3 + 4 * 0.75, capped
        r = Report("x", "code", "t", [finding(Severity.HIGH)] * 2)
        self.assertEqual(r.score, 75)

    def test_critical_forces_f_and_score_floors_at_zero(self):
        r = Report("x", "posture", "t", [finding(Severity.CRITICAL)])
        self.assertEqual((r.score, r.grade), (60, "F"))
        r.findings += [finding(Severity.CRITICAL, f"R{i}") for i in range(5)]
        self.assertEqual(r.score, 0)

    def test_digest_ignores_finding_order_and_detects_change(self):
        a = [finding(Severity.LOW, "A"), finding(Severity.HIGH, "B")]
        r1 = Report("x", "code", "t", list(a))
        r2 = Report("x", "code", "t", list(reversed(a)))
        self.assertEqual(r1.digest(), r2.digest())
        r2.findings.append(finding(Severity.INFO, "C"))
        self.assertNotEqual(r1.digest(), r2.digest())
        self.assertEqual(json.loads(r1.to_json())["sha256"], r1.digest())

    def test_markdown_has_no_numbered_sections_and_escapes_tables(self):
        r = Report("x", "posture", "t", [Finding("R", Severity.HIGH, "T", "a|b", "fix", "tls", "f:1")])
        md = to_markdown(r)
        self.assertIn("## Alto", md)
        self.assertIn("a\\|b", md)
        self.assertIn(r.digest(), md)

    def test_severity_parse(self):
        self.assertIs(Severity.parse(" high "), Severity.HIGH)
        with self.assertRaises(ValueError):
            Severity.parse("urgent")


class ScopeTest(unittest.TestCase):
    def test_exact_and_subdomain(self):
        s = scope()
        self.assertEqual(s.authorize("Example.COM.", TODAY).domain, "example.com")
        s.authorize("a.b.example.com", TODAY)

    def test_suffix_lookalikes_are_rejected(self):
        s = scope()
        for host in ("evilexample.com", "example.com.evil.net", "example.org"):
            with self.assertRaises(ScopeError, msg=host):
                s.authorize(host, TODAY)

    def test_subdomains_need_opt_in(self):
        with self.assertRaises(ScopeError):
            scope(include_subdomains=False).authorize("www.example.com", TODAY)

    def test_expiry(self):
        s = scope(expires="2026-12-14")
        s.authorize("example.com", TODAY)
        with self.assertRaisesRegex(ScopeError, "expired"):
            s.authorize("example.com", TODAY + dt.timedelta(days=1))

    def test_rejects_ips_urls_and_junk(self):
        for host in ("127.0.0.1", "::1", "http://example.com", "example.com/x",
                     "user@example.com", "example.com:22", "localhost", "", "a..b.com",
                     "-a.example.com", "exa mple.com", "a\nexample.com"):
            with self.assertRaises(ScopeError, msg=repr(host)):
                normalize_host(host)

    def test_entries_must_be_complete(self):
        for bad in ({"authorized_by": ""}, {"expires": "pronto"}, {"domain": None},
                    {"include_subdomains": "yes"}):
            with self.assertRaises(ScopeError, msg=bad):
                scope(**bad)
        with self.assertRaises(ScopeError):
            Scope.from_dict({"authorized": "example.com"})


class LedgerTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.path = Path(self.dir.name) / "audit.jsonl"
        for i in range(3):
            ledger.append(self.path, f"2026-12-14T00:00:0{i}Z", "audit", {"n": i})

    def lines(self):
        return self.path.read_text().splitlines(keepends=True)

    def test_chain_verifies(self):
        count, head = ledger.verify(self.path)
        self.assertEqual(count, 3)
        self.assertEqual(head, json.loads(self.lines()[-1])["hash"])
        self.assertEqual(ledger.verify(Path(self.dir.name) / "none"), (0, ledger.GENESIS))

    def test_edit_is_detected(self):
        lines = self.lines()
        lines[1] = lines[1].replace('"n":1', '"n":9')
        self.path.write_text("".join(lines))
        with self.assertRaisesRegex(ledger.LedgerError, "altered"):
            ledger.verify(self.path)

    def test_deletion_and_reorder_are_detected(self):
        lines = self.lines()
        self.path.write_text(lines[0] + lines[2])
        with self.assertRaises(ledger.LedgerError):
            ledger.verify(self.path)
        self.path.write_text(lines[1] + lines[0] + lines[2])
        with self.assertRaises(ledger.LedgerError):
            ledger.verify(self.path)

    def test_truncated_tail_is_detected_and_blocks_append(self):
        self.path.write_text("".join(self.lines())[:-10])
        with self.assertRaises(ledger.LedgerError):
            ledger.append(self.path, "t", "audit", {})


if __name__ == "__main__":
    unittest.main()
