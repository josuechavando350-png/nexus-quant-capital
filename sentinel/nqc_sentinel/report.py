"""Human-readable report (Markdown, Spanish)."""
from __future__ import annotations

from .model import Report, Severity

_LABEL = {
    Severity.CRITICAL: "Crítico",
    Severity.HIGH: "Alto",
    Severity.MEDIUM: "Medio",
    Severity.LOW: "Bajo",
    Severity.INFO: "Informativo",
}
_KIND = {"posture": "Postura de seguridad externa", "code": "Higiene de código y CI"}


def _cell(text: str) -> str:
    return text.replace("|", "\\|").replace("\n", " ")


def to_markdown(report: Report) -> str:
    counts = report.counts()
    lines = [
        f"# NQC Sentinel · {_KIND.get(report.kind, report.kind)}",
        "",
        f"**Objetivo:** `{report.target}`  ",
        f"**Fecha (UTC):** {report.generated_at}  ",
        f"**Calificación:** {report.grade} · {report.score}/100",
        "",
        "| Severidad | Hallazgos |",
        "| --- | --- |",
    ]
    lines += [f"| {_LABEL[s]} | {counts[s.name]} |" for s in reversed(Severity)]
    lines.append("")
    findings = report.sorted_findings()
    if not findings:
        lines += ["Sin hallazgos en las revisiones ejecutadas.", ""]
    for severity in reversed(Severity):
        group = [f for f in findings if f.severity is severity]
        if not group:
            continue
        lines += [f"## {_LABEL[severity]}", ""]
        for f in group:
            lines.append(f"### {f.title}")
            lines.append("")
            if f.location:
                lines.append(f"- **Dónde:** `{_cell(f.location)}`")
            lines.append(f"- **Evidencia:** {_cell(f.evidence)}")
            lines.append(f"- **Qué hacer:** {f.remediation}")
            lines.append(f"- **Regla:** `{f.rule}`")
            lines.append("")
    if report.notes:
        lines += ["## Notas y revisiones no ejecutadas", ""]
        lines += [f"- {note}" for note in report.notes]
        lines.append("")
    lines += [
        "---",
        "",
        "Este reporte cubre únicamente las revisiones listadas, hechas desde fuera y sin "
        "intentar explotar nada. Una buena calificación no garantiza que el sistema sea "
        "invulnerable.",
        "",
        f"Huella del reporte (SHA-256): `{report.digest()}`",
        "",
    ]
    return "\n".join(lines)
