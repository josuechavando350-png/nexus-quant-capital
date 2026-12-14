"""Append-only, hash-chained audit log (JSON Lines).

Each record commits to the previous one, so editing, reordering or deleting a
past record breaks verification. It proves internal consistency, not that the
file as a whole was never replaced: anchor the head hash somewhere external
(a signed commit, a timestamping service) when that matters.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path

from .model import canonical_json

GENESIS = "0" * 64


class LedgerError(Exception):
    pass


def _hash(seq: int, ts: str, event: str, data, prev: str) -> str:
    payload = canonical_json({"seq": seq, "ts": ts, "event": event, "data": data, "prev": prev})
    return hashlib.sha256(payload.encode()).hexdigest()


def verify(path: str | Path) -> tuple[int, str]:
    """Check the whole chain. Returns (record count, head hash)."""
    prev, count = GENESIS, 0
    p = Path(path)
    if not p.exists():
        return 0, GENESIS
    with p.open(encoding="utf-8") as fh:
        for lineno, line in enumerate(fh, 1):
            if not line.endswith("\n"):
                raise LedgerError(f"line {lineno}: truncated record")
            try:
                rec = json.loads(line)
                seq, ts, event = rec["seq"], rec["ts"], rec["event"]
                data, rprev, rhash = rec["data"], rec["prev"], rec["hash"]
            except (ValueError, KeyError, TypeError):
                raise LedgerError(f"line {lineno}: malformed record") from None
            if seq != count:
                raise LedgerError(f"line {lineno}: sequence gap (expected {count}, got {seq})")
            if rprev != prev:
                raise LedgerError(f"line {lineno}: chain broken")
            if not isinstance(ts, str) or not isinstance(event, str):
                raise LedgerError(f"line {lineno}: malformed record")
            if rhash != _hash(seq, ts, event, data, rprev):
                raise LedgerError(f"line {lineno}: record altered")
            prev, count = rhash, count + 1
    return count, prev


def append(path: str | Path, ts: str, event: str, data) -> str:
    """Verify the chain, append one record durably, and return its hash."""
    count, prev = verify(path)
    digest = _hash(count, ts, event, data, prev)
    line = canonical_json(
        {"seq": count, "ts": ts, "event": event, "data": data, "prev": prev, "hash": digest}
    ) + "\n"
    fd = os.open(path, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o600)
    try:
        os.write(fd, line.encode())
        os.fsync(fd)
    finally:
        os.close(fd)
    return digest
