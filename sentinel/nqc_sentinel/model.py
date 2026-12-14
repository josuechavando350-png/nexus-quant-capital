"""Findings, severities and deterministic reports."""
from __future__ import annotations

import enum
import hashlib
import json
from dataclasses import asdict, dataclass, field


class Severity(enum.IntEnum):
    INFO = 0
    LOW = 1
    MEDIUM = 2
    HIGH = 3
    CRITICAL = 4

    @classmethod
    def parse(cls, text: str) -> "Severity":
        try:
            return cls[text.strip().upper()]
        except KeyError:
            raise ValueError(f"unknown severity: {text!r}") from None


# Points removed from a 100-point score per finding.
PENALTY = {
    Severity.INFO: 0,
    Severity.LOW: 3,
    Severity.MEDIUM: 8,
    Severity.HIGH: 20,
    Severity.CRITICAL: 40,
}


@dataclass(frozen=True)
class Finding:
    rule: str          # stable identifier, e.g. "HDR-HSTS-MISSING"
    severity: Severity
    title: str         # what is wrong, in plain Spanish
    evidence: str      # what was observed (never a raw secret)
    remediation: str   # what to do about it
    category: str      # tls | headers | cookies | email | dns | secrets | ci
    location: str = "" # file:line or URL, when applicable

    def to_dict(self) -> dict:
        data = asdict(self)
        data["severity"] = self.severity.name
        return data


def canonical_json(value) -> str:
    """Stable serialization used for digests: sorted keys, no whitespace."""
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


@dataclass
class Report:
    target: str
    kind: str                       # "posture" | "code"
    generated_at: str               # ISO-8601 UTC, supplied by the caller
    findings: list[Finding] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)   # checks skipped or not run

    def sorted_findings(self) -> list[Finding]:
        return sorted(
            self.findings,
            key=lambda f: (-int(f.severity), f.category, f.rule, f.location, f.evidence),
        )

    @property
    def score(self) -> int:
        """100 minus penalties. Repeats of one rule add a quarter each, up to
        double, so thirty copies of a minor issue do not outweigh a serious one."""
        groups: dict[tuple[str, Severity], int] = {}
        for f in self.findings:
            groups[(f.rule, f.severity)] = groups.get((f.rule, f.severity), 0) + 1
        lost = sum(PENALTY[sev] * (4 + min(n - 1, 4)) / 4 for (_, sev), n in groups.items())
        return max(0, round(100 - lost))

    @property
    def grade(self) -> str:
        if any(f.severity is Severity.CRITICAL for f in self.findings):
            return "F"
        score = self.score
        for floor, letter in ((90, "A"), (75, "B"), (60, "C"), (40, "D")):
            if score >= floor:
                return letter
        return "F"

    def counts(self) -> dict[str, int]:
        out = {s.name: 0 for s in reversed(Severity)}
        for f in self.findings:
            out[f.severity.name] += 1
        return out

    def max_severity(self) -> Severity | None:
        return max((f.severity for f in self.findings), default=None)

    def body(self) -> dict:
        return {
            "schema": "nqc-sentinel/report/v1",
            "target": self.target,
            "kind": self.kind,
            "generated_at": self.generated_at,
            "score": self.score,
            "grade": self.grade,
            "counts": self.counts(),
            "findings": [f.to_dict() for f in self.sorted_findings()],
            "notes": list(self.notes),
        }

    def digest(self) -> str:
        return hashlib.sha256(canonical_json(self.body()).encode()).hexdigest()

    def to_json(self) -> str:
        data = self.body()
        data["sha256"] = self.digest()
        return json.dumps(data, sort_keys=True, indent=2, ensure_ascii=False) + "\n"
