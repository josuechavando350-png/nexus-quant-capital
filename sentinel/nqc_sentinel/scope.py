"""Authorization scope: no network check runs against a host that is not listed.

Scope file (JSON):
    {"authorized": [{"domain": "example.com", "include_subdomains": true,
                     "authorized_by": "Nombre, cargo", "expires": "2027-06-30"}]}
"""
from __future__ import annotations

import datetime as dt
import ipaddress
import json
from dataclasses import dataclass
from pathlib import Path


class ScopeError(Exception):
    """The requested target is not authorized."""


def normalize_host(host: str) -> str:
    host = host.strip().rstrip(".").lower()
    if not host or len(host) > 253:
        raise ScopeError("invalid host name")
    if any(c in host for c in "/:@?# \t\r\n\\"):
        raise ScopeError(f"target must be a bare host name, got {host!r}")
    try:
        host = host.encode("idna").decode("ascii")
    except UnicodeError:
        raise ScopeError(f"invalid host name: {host!r}") from None
    try:
        ipaddress.ip_address(host)
    except ValueError:
        pass
    else:
        raise ScopeError("IP literals are not accepted; authorize a domain name")
    labels = host.split(".")
    if len(labels) < 2 or any(
        not label or len(label) > 63 or label.startswith("-") or label.endswith("-")
        or not all(c.isalnum() or c == "-" for c in label)
        for label in labels
    ):
        raise ScopeError(f"invalid host name: {host!r}")
    return host


@dataclass(frozen=True)
class Entry:
    domain: str
    include_subdomains: bool
    authorized_by: str
    expires: dt.date

    def covers(self, host: str) -> bool:
        if host == self.domain:
            return True
        return self.include_subdomains and host.endswith("." + self.domain)


class Scope:
    def __init__(self, entries: list[Entry]):
        self.entries = entries

    @classmethod
    def from_dict(cls, data: dict) -> "Scope":
        if not isinstance(data, dict) or not isinstance(data.get("authorized"), list):
            raise ScopeError('scope must be an object with an "authorized" list')
        entries = []
        for raw in data["authorized"]:
            if not isinstance(raw, dict):
                raise ScopeError("each scope entry must be an object")
            who = raw.get("authorized_by")
            if not isinstance(who, str) or not who.strip():
                raise ScopeError("each scope entry needs a non-empty authorized_by")
            sub = raw.get("include_subdomains", False)
            if not isinstance(sub, bool):
                raise ScopeError("include_subdomains must be true or false")
            try:
                expires = dt.date.fromisoformat(raw.get("expires", ""))
            except (TypeError, ValueError):
                raise ScopeError("each scope entry needs expires as YYYY-MM-DD") from None
            if not isinstance(raw.get("domain"), str):
                raise ScopeError("each scope entry needs a domain")
            entries.append(Entry(normalize_host(raw["domain"]), sub, who.strip(), expires))
        return cls(entries)

    @classmethod
    def load(cls, path: str | Path) -> "Scope":
        try:
            data = json.loads(Path(path).read_text(encoding="utf-8"))
        except (OSError, ValueError) as exc:
            raise ScopeError(f"cannot read scope file: {exc}") from None
        return cls.from_dict(data)

    def authorize(self, host: str, today: dt.date) -> Entry:
        """Return the entry that authorizes host, or raise ScopeError."""
        host = normalize_host(host)
        expired = False
        for entry in self.entries:
            if entry.covers(host):
                if today <= entry.expires:
                    return entry
                expired = True
        if expired:
            raise ScopeError(f"authorization for {host} has expired")
        raise ScopeError(f"{host} is not in the authorized scope")
