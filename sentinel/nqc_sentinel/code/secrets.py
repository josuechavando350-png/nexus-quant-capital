"""Secret scanner for source trees. Evidence is always redacted."""
from __future__ import annotations

import hashlib
import math
import os
import re
from pathlib import Path

from ..model import Finding, Severity

SKIP_DIRS = {".git", "target", "node_modules", "__pycache__", ".venv", "venv", "dist", "out"}
MAX_FILE = 1_000_000
ALLOW_MARKER = "sentinel:allow"

_FIX_ROTATE = ("Revocar y rotar la credencial ahora (borrarla del archivo no basta: sigue en "
               "el historial de git) y cargarla desde variables de entorno o un gestor de "
               "secretos.")

# (rule, severity, title, regex); group 1 when present is the secret itself.
_RULES = [
    ("SECRET-PRIVATE-KEY", Severity.CRITICAL, "Llave privada dentro del repositorio",
     re.compile(r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP |ENCRYPTED )?PRIVATE KEY(?: BLOCK)?-----")),
    ("SECRET-AWS-KEY", Severity.CRITICAL, "Llave de acceso de AWS",
     re.compile(r"\b((?:AKIA|ASIA)[0-9A-Z]{16})\b")),
    ("SECRET-GITHUB-TOKEN", Severity.CRITICAL, "Token de GitHub",
     re.compile(r"\b((?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{60,}))\b")),
    ("SECRET-SLACK-TOKEN", Severity.HIGH, "Token de Slack",
     re.compile(r"\b(xox[abprs]-[A-Za-z0-9-]{20,})\b")),
    ("SECRET-STRIPE-KEY", Severity.CRITICAL, "Llave secreta de Stripe en modo real",
     re.compile(r"\b((?:sk|rk)_live_[A-Za-z0-9]{20,})\b")),
    ("SECRET-GOOGLE-API-KEY", Severity.HIGH, "Llave de API de Google",
     re.compile(r"\b(AIza[0-9A-Za-z_-]{35})\b")),
    ("SECRET-ANTHROPIC-OPENAI-KEY", Severity.CRITICAL, "Llave de API de un proveedor de IA",
     re.compile(r"\b(sk-(?:ant-|proj-)?[A-Za-z0-9_-]{32,})\b")),
    ("SECRET-ETH-PRIVATE-KEY", Severity.CRITICAL, "Llave privada de una wallet",
     re.compile(r"(?i)(?:priv(?:ate)?[_-]?key|secret[_-]?key|signer[_-]?key|mnemonic)\w*"
                r"[\"']?\s*[:=]\s*[\"']?(?:0x)?([0-9a-f]{64})\b")),
    ("SECRET-URL-CREDENTIALS", Severity.HIGH, "Usuario y contraseña dentro de una URL",
     re.compile(r"\b[a-z][a-z0-9+.-]*://[^\s/:@\"']+:([^\s/@\"'${}<>]{6,})@[\w.-]+")),
    ("SECRET-GENERIC", Severity.MEDIUM, "Posible credencial escrita en el código",
     re.compile(r"(?i)\b[\w.-]*(?:passw(?:or)?d|secret|token|api[_-]?key|access[_-]?key)[\w-]*"
                r"[\"']?\s*[:=]\s*[\"']([^\"'\s]{16,})[\"']")),
]

# Names like token_address or secret_path describe public data, not credentials.
_PUBLIC_NAME = re.compile(
    r"(?i)(?:address|addr|url|uri|path|file|name|symbol|type|decimals|endpoint|id|sha\d*|hash|digest|checksum)"
    r"[\"']?\s*[:=]")
# EVM addresses, CONSTANT_NAMES and relative file paths are not credentials.
_PUBLIC_VALUE = re.compile(r"0x[0-9a-fA-F]{40}|[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+|"
                           r"(?:[\w.-]+/)+[\w.-]+\.\w{1,6}")

_PLACEHOLDER = re.compile(
    r"(?i)example|changeme|placeholder|your[_-]|dummy|redacted|xxxx|<[^>]+>|\$\{|\{\{|^[*.x_-]+$")


def entropy(text: str) -> float:
    if not text:
        return 0.0
    counts = {c: text.count(c) for c in set(text)}
    return -sum(n / len(text) * math.log2(n / len(text)) for n in counts.values())


def redact(secret: str) -> str:
    return f"{secret[:4]}… ({len(secret)} caracteres)"


def fingerprint(rule: str, relpath: str, secret: str) -> str:
    """Stable id for a finding that does not reveal the secret."""
    return hashlib.sha256(f"{rule}\0{relpath}\0{secret}".encode()).hexdigest()


def scan_text(text: str, relpath: str, baseline: frozenset[str] = frozenset()) -> list[Finding]:
    findings = []
    for lineno, line in enumerate(text.splitlines(), 1):
        if ALLOW_MARKER in line or len(line) > 5000:
            continue
        spans: list[tuple[int, int]] = []  # already reported on this line
        for rule, severity, title, pattern in _RULES:  # ordered: most specific first
            for match in pattern.finditer(line):
                group = 1 if pattern.groups else 0
                secret, (start, end) = match.group(group), match.span(group)
                if rule != "SECRET-PRIVATE-KEY" and _PLACEHOLDER.search(secret):
                    continue
                if rule == "SECRET-GENERIC" and (
                        entropy(secret) < 3.5 or _PUBLIC_VALUE.fullmatch(secret)
                        or _PUBLIC_NAME.search(line[match.start():start])):
                    continue
                if rule == "SECRET-ETH-PRIVATE-KEY" and len(set(secret.lower())) < 6:
                    continue  # all zeros, 0x1111…, test vectors
                if any(start < e and s < end for s, e in spans):
                    continue
                spans.append((start, end))
                fp = fingerprint(rule, relpath, secret)
                if fp in baseline:
                    continue
                evidence = ("Encabezado de llave privada" if rule == "SECRET-PRIVATE-KEY"
                            else redact(secret)) + f" · huella {fp[:16]}"
                findings.append(Finding(rule, severity, title, evidence, _FIX_ROTATE,
                                        "secrets", f"{relpath}:{lineno}"))
    return findings


def iter_files(root: Path):
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for name in sorted(filenames):
            path = Path(dirpath) / name
            if path.is_symlink() or not path.is_file():
                continue
            yield path


def load_baseline(path: str | Path | None) -> frozenset[str]:
    """One accepted fingerprint (64 hex) per line; '#' starts a comment."""
    if path is None:
        return frozenset()
    out = set()
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        token = line.split("#", 1)[0].strip().lower()
        if re.fullmatch(r"[0-9a-f]{64}", token):
            out.add(token)
    return frozenset(out)


def scan_tree(root: str | Path, baseline: frozenset[str] = frozenset()):
    """Returns (findings, files scanned, files skipped)."""
    root = Path(root)
    findings, scanned, skipped = [], 0, 0
    for path in iter_files(root):
        try:
            if path.stat().st_size > MAX_FILE:
                skipped += 1
                continue
            data = path.read_bytes()
        except OSError:
            skipped += 1
            continue
        if b"\x00" in data[:8192]:
            skipped += 1
            continue
        scanned += 1
        findings += scan_text(data.decode("utf-8", "replace"),
                              path.relative_to(root).as_posix(), baseline)
    return findings, scanned, skipped
