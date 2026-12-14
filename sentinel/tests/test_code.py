import io
import json
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

from nqc_sentinel import cli, ledger
from nqc_sentinel.code.secrets import fingerprint, load_baseline, scan_text, scan_tree
from nqc_sentinel.code.workflows import scan_workflow
from nqc_sentinel.model import Severity

# Fake credentials are assembled at run time so this file holds no secret-shaped text.
AWS = "AKIA" + "Q7XK2MNP4RST8UVW"
GITHUB = "ghp_" + "a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8"
ETH = "4c0883a69102937d6231471b5dbb6204fe512961708279f2e3e8a5d4b8e3f1a9"
GENERIC = "kT9#mQ2$vL8@xR4!zW6pN3"


def rules(findings):
    return sorted(f.rule for f in findings)


class SecretsTest(unittest.TestCase):
    def test_known_formats(self):
        cases = {
            f"aws_key = '{AWS}'": "SECRET-AWS-KEY",
            f"export GH={GITHUB}": "SECRET-GITHUB-TOKEN",
            "-----BEGIN " + "RSA PRIVATE KEY-----": "SECRET-PRIVATE-KEY",
            "-----BEGIN " + "PRIVATE KEY-----": "SECRET-PRIVATE-KEY",
            f"PRIVATE_KEY=0x{ETH}": "SECRET-ETH-PRIVATE-KEY",
            f'signer_key: "{ETH}"': "SECRET-ETH-PRIVATE-KEY",
            "db = 'postgres://admin:" + "S3cretPass99" + "@db.internal:5432/x'":
                "SECRET-URL-CREDENTIALS",
            f'db_password = "{GENERIC}"': "SECRET-GENERIC",
            '"api_key": "' + GENERIC + '"': "SECRET-GENERIC",
            "key = sk_" + "live_" + "4eC39HqLyjWDarjtT1zdp7dc": "SECRET-STRIPE-KEY",
        }
        for line, rule in cases.items():
            self.assertEqual(rules(scan_text(line, "f.py")), [rule], line)

    def test_secret_is_never_echoed(self):
        for line, secret in ((f"k = '{AWS}'", AWS), (f"private_key = {ETH}", ETH),
                             (f'password = "{GENERIC}"', GENERIC)):
            (found,) = scan_text(line, "cfg/app.env")
            self.assertNotIn(secret, json.dumps(found.to_dict()))
            self.assertEqual(found.location, "cfg/app.env:1")

    def test_non_secrets_are_ignored(self):
        clean = [
            'password = "changeme-changeme-123"', 'api_key = "${API_KEY_FROM_ENV}"',
            'token = "<your-token-goes-here>"', 'password = "aaaaaaaaaaaaaaaaaaaa"',
            "private_key = 0x" + "0" * 64, "PRIVATE_KEY=0x" + "ac09" * 16,
            "tx_hash = 0x" + ETH, "block_hash: " + ETH,
            "url = https://example.com/path?x=1", "password = os.environ['DB_PASSWORD']",
            'token_address = "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2"',
            "see https://user:${PASSWORD}@host/x",
            'token_name = "' + GENERIC + '"', 'secret_file_path: "' + GENERIC + '"',
            '"token_settlement":"ERC20_WETH_AND_MONTHLY_INVOICE"',
            '"token_admission": "closeout/token-admission.jsonl"',
            'D08_TOKEN_SHA = "' + ETH + '"',
            'weth_token = "0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2"',
        ]
        for line in clean:
            self.assertEqual(scan_text(line, "f"), [], line)

    def test_one_finding_per_secret_even_when_rules_overlap(self):
        self.assertEqual(rules(scan_text(f'secret_key = "0x{ETH}"', "f")),
                         ["SECRET-ETH-PRIVATE-KEY"])
        self.assertEqual(rules(scan_text(f'github_token = "{GITHUB}"', "f")),
                         ["SECRET-GITHUB-TOKEN"])

    def test_allow_marker_and_baseline(self):
        line = f"aws = '{AWS}'"
        self.assertEqual(scan_text(line + "  # sentinel:allow fixture", "f"), [])
        fp = fingerprint("SECRET-AWS-KEY", "f", AWS)
        self.assertEqual(scan_text(line, "f", frozenset({fp})), [])
        self.assertEqual(len(scan_text(line, "other", frozenset({fp}))), 1)  # path-bound
        self.assertIn(fp[:16], scan_text(line, "f")[0].evidence)

    def test_tree_walk(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "src").mkdir()
            (root / "src" / "a.py").write_text(f"k='{AWS}'\n")
            (root / ".git").mkdir()
            (root / ".git" / "config").write_text(f"k='{AWS}'\n")
            (root / "node_modules").mkdir()
            (root / "node_modules" / "x.js").write_text(f"k='{AWS}'\n")
            (root / "blob.bin").write_bytes(b"\x00\x01" + AWS.encode())
            (root / "link.py").symlink_to(root / "src" / "a.py")
            (root / "base.txt").write_text("# accepted\n" + "ab" * 32 + "  # fixture\nnot-a-hash\n")
            findings, scanned, skipped = scan_tree(root)
            self.assertEqual([f.location for f in findings], ["src/a.py:1"])
            self.assertEqual((scanned, skipped), (2, 1))
            self.assertEqual(load_baseline(root / "base.txt"), frozenset({"ab" * 32}))


PINNED = "actions/checkout@" + "a" * 40

SAFE = f"""name: ci
on:
  pull_request:
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: {PINNED}  # v4
      - uses: ./local/action
      - uses: docker://alpine@sha256:{"b" * 64}
      - name: Title is passed safely
        env:
          TITLE: ${{{{ github.event.pull_request.title }}}}
        run: |
          echo "$TITLE"
          echo "${{{{ github.sha }}}} ${{{{ secrets.TOKEN }}}}"
"""


class WorkflowTest(unittest.TestCase):
    def test_hardened_workflow_is_clean(self):
        self.assertEqual(scan_workflow(SAFE, "ci.yml"), [])

    def test_unpinned_actions(self):
        text = SAFE.replace(PINNED, "actions/checkout@v4") \
                   .replace("./local/action", "evil/thing@main")
        found = scan_workflow(text, "ci.yml")
        self.assertEqual([(f.rule, f.severity, f.location) for f in found], [
            ("CI-UNPINNED-ACTION", Severity.LOW, "ci.yml:10"),
            ("CI-UNPINNED-ACTION", Severity.MEDIUM, "ci.yml:11")])
        commented = SAFE.replace("# v4", "# was: uses: evil/x@v1")
        self.assertEqual(scan_workflow(commented, "ci.yml"), [])

    def test_script_injection_block_and_inline(self):
        block = SAFE.replace('echo "$TITLE"', 'echo "${{ github.event.pull_request.title }}"')
        (found,) = scan_workflow(block, "ci.yml")
        self.assertEqual((found.rule, found.severity, found.location),
                         ("CI-SCRIPT-INJECTION", Severity.HIGH, "ci.yml:17"))
        inline = SAFE + "      - run: git checkout ${{ github.head_ref }}\n"
        self.assertEqual(rules(scan_workflow(inline, "ci.yml")), ["CI-SCRIPT-INJECTION"])
        comment = SAFE + "      - run: echo ${{ github.event.comment.body }}\n"
        self.assertEqual(rules(scan_workflow(comment, "ci.yml")), ["CI-SCRIPT-INJECTION"])

    def test_block_ends_at_next_step(self):
        text = SAFE + "      - name: ${{ github.event.issue.title }}\n        uses: ./x\n"
        self.assertEqual(scan_workflow(text, "ci.yml"), [])  # not shell: no injection

    def test_pull_request_target(self):
        plain = SAFE.replace("  pull_request:", "  pull_request_target:")
        self.assertEqual(rules(scan_workflow(plain, "ci.yml")), ["CI-PR-TARGET"])
        pwn = plain + ("      - uses: " + PINNED + "\n        with:\n"
                       "          ref: ${{ github.event.pull_request.head.sha }}\n")
        found = scan_workflow(pwn, "ci.yml")
        self.assertEqual([(f.rule, f.severity) for f in found],
                         [("CI-PWN-REQUEST", Severity.CRITICAL)])
        listed = SAFE.replace("on:\n  pull_request:", "on: [push, pull_request_target]")
        self.assertEqual(rules(scan_workflow(listed, "ci.yml")), ["CI-PR-TARGET"])

    def test_permissions(self):
        none = SAFE.replace("permissions:\n  contents: read\n", "")
        self.assertEqual(rules(scan_workflow(none, "ci.yml")), ["CI-NO-PERMISSIONS"])
        wide = SAFE.replace("permissions:\n  contents: read", "permissions: write-all")
        self.assertEqual(rules(scan_workflow(wide, "ci.yml")), ["CI-WRITE-ALL"])

    def test_pipe_to_shell(self):
        text = SAFE + "      - run: curl -fsSL https://x.sh/install | sudo bash\n"
        self.assertEqual(rules(scan_workflow(text, "ci.yml")), ["CI-PIPE-TO-SHELL"])
        fine = SAFE + "      - run: curl -fsSL https://x.sh/data | jq .\n"
        self.assertEqual(scan_workflow(fine, "ci.yml"), [])


class CliTest(unittest.TestCase):
    def run_cli(self, *argv):
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = cli.main(list(argv))
        return code, out.getvalue(), err.getvalue()

    def test_code_scan_end_to_end(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repo"
            (root / ".github" / "workflows").mkdir(parents=True)
            (root / ".github" / "workflows" / "ci.yml").write_text(SAFE)
            (root / "app.py").write_text(f"k = '{AWS}'\n")
            out_dir, log = Path(tmp) / "out", Path(tmp) / "audit.jsonl"
            code, stdout, _ = self.run_cli("code", str(root), "--json", "--out", str(out_dir),
                                           "--ledger", str(log), "--fail-on", "high")
            self.assertEqual(code, 1)
            data = json.loads(stdout)
            self.assertEqual((data["grade"], data["counts"]["CRITICAL"]), ("F", 1))
            self.assertEqual(json.loads((out_dir / "report.json").read_text()), data)
            self.assertNotIn(AWS, stdout + (out_dir / "report.md").read_text())
            self.assertEqual(ledger.verify(log)[0], 1)
            record = json.loads(log.read_text())
            self.assertEqual(record["data"]["report_sha256"], data["sha256"])
            self.assertEqual(self.run_cli("ledger-verify", str(log))[0], 0)
            log.write_text(log.read_text().replace('"score":60', '"score":100'))
            code, _, err = self.run_cli("ledger-verify", str(log))
            self.assertEqual(code, 1)
            self.assertIn("ALTERADA", err)

    def test_clean_repo_passes_gate(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "a.py").write_text("print('hola')\n")
            code, stdout, _ = self.run_cli("code", tmp, "--fail-on", "low")
            self.assertEqual(code, 0)
            self.assertIn("Sin hallazgos", stdout)

    def test_posture_refuses_out_of_scope_host(self):
        with tempfile.TemporaryDirectory() as tmp:
            scope = Path(tmp) / "scope.json"
            scope.write_text(json.dumps({"authorized": [{
                "domain": "example.com", "authorized_by": "Dueña", "expires": "2099-01-01"}]}))
            code, stdout, err = self.run_cli("posture", "victim.org", "--scope", str(scope))
            self.assertEqual((code, stdout), (2, ""))
            self.assertIn("Fuera de alcance", err)
            code, _, err = self.run_cli("posture", "example.com", "--scope", str(scope) + ".no")
            self.assertEqual(code, 2)


if __name__ == "__main__":
    unittest.main()
