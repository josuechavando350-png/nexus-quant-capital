"""Email anti-spoofing (SPF, DMARC) and CAA analysis. Pure functions."""
from __future__ import annotations

import re

from ..model import Finding, Severity


def spf_records(txt: list[str]) -> list[str]:
    return [t for t in txt if re.match(r"v=spf1(\s|$)", t.strip(), re.I)]


def dmarc_records(txt: list[str]) -> list[str]:
    return [t for t in txt if re.match(r"v=DMARC1\s*(;|$)", t.strip(), re.I)]


def analyze_spf(txt: list[str]) -> list[Finding]:
    records = spf_records(txt)
    if not records:
        return [Finding("MAIL-SPF-MISSING", Severity.HIGH,
                        "Cualquiera puede enviar correos a nombre de este dominio (sin SPF)",
                        "No hay registro TXT v=spf1",
                        "Publicar un registro SPF con los servidores que sí envían correo y "
                        "terminarlo en `-all`. Si el dominio no envía correo: `v=spf1 -all`.",
                        "email")]
    if len(records) > 1:
        return [Finding("MAIL-SPF-MULTIPLE", Severity.HIGH,
                        "Hay varios registros SPF; los receptores los invalidan todos",
                        f"{len(records)} registros v=spf1",
                        "Unificarlos en un solo registro SPF.", "email")]
    terms = records[0].split()[1:]
    lowered = [t.lower() for t in terms]
    out = []
    all_term = next((t for t in lowered if t.lstrip("+-~?") == "all"), None)
    has_redirect = any(t.startswith("redirect=") for t in lowered)
    if all_term in ("all", "+all"):
        out.append(Finding("MAIL-SPF-PASS-ALL", Severity.CRITICAL,
                           "El SPF autoriza a todo internet a enviar correo por este dominio",
                           f"SPF: {records[0][:120]}",
                           "Cambiar `+all` por `-all`.", "email"))
    elif all_term == "?all" or (all_term is None and not has_redirect):
        out.append(Finding("MAIL-SPF-NEUTRAL", Severity.MEDIUM,
                           "El SPF no rechaza a los remitentes no autorizados",
                           f"SPF: {records[0][:120]}",
                           "Terminar el registro en `-all`.", "email"))
    elif all_term == "~all":
        out.append(Finding("MAIL-SPF-SOFTFAIL", Severity.LOW,
                           "El SPF solo marca como sospechosos a los remitentes no autorizados",
                           "SPF termina en ~all",
                           "Pasar a `-all` cuando DMARC confirme que todo el correo legítimo "
                           "pasa.", "email"))
    lookups = 0
    for term in lowered:
        bare = term.lstrip("+-~?")
        if bare.startswith(("include:", "exists:", "redirect=")) or \
                re.match(r"(a|mx|ptr)([:/]|$)", bare):
            lookups += 1
    if lookups > 10:
        out.append(Finding("MAIL-SPF-LOOKUPS", Severity.MEDIUM,
                           "El SPF excede el límite de 10 consultas DNS y puede fallar",
                           f"{lookups} mecanismos con consulta DNS en el registro principal",
                           "Reducir los include o aplanar el registro.", "email"))
    return out


def _tags(record: str) -> dict[str, str]:
    tags = {}
    for part in record.split(";"):
        if "=" in part:
            key, value = part.split("=", 1)
            tags.setdefault(key.strip().lower(), value.strip())
    return tags


def analyze_dmarc(txt: list[str]) -> list[Finding]:
    """txt: the TXT records found at _dmarc.<domain>."""
    fix = ("Publicar en `_dmarc` un registro `v=DMARC1; p=reject; rua=mailto:...`, "
           "avanzando none → quarantine → reject mientras se revisan los reportes.")
    records = dmarc_records(txt)
    if not records:
        return [Finding("MAIL-DMARC-MISSING", Severity.HIGH,
                        "Sin DMARC: los correos falsificados con este dominio no se bloquean",
                        "No hay registro TXT v=DMARC1 en _dmarc", fix, "email")]
    if len(records) > 1:
        return [Finding("MAIL-DMARC-MULTIPLE", Severity.HIGH,
                        "Hay varios registros DMARC; los receptores los ignoran",
                        f"{len(records)} registros v=DMARC1", "Dejar un solo registro DMARC.",
                        "email")]
    tags = _tags(records[0])
    policy = tags.get("p", "").lower()
    out = []
    if policy == "none":
        out.append(Finding("MAIL-DMARC-NONE", Severity.MEDIUM,
                           "DMARC solo observa: no bloquea correos falsificados",
                           "p=none", fix, "email"))
    elif policy == "quarantine":
        out.append(Finding("MAIL-DMARC-QUARANTINE", Severity.LOW,
                           "DMARC manda los correos falsificados a spam en vez de rechazarlos",
                           "p=quarantine", fix, "email"))
    elif policy != "reject":
        out.append(Finding("MAIL-DMARC-INVALID", Severity.HIGH,
                           "El registro DMARC no tiene una política válida",
                           f"p={policy or 'ausente'}", fix, "email"))
    pct = tags.get("pct", "100")
    if policy in ("quarantine", "reject") and pct.isdigit() and int(pct) < 100:
        out.append(Finding("MAIL-DMARC-PCT", Severity.LOW,
                           "DMARC se aplica solo a una parte del correo",
                           f"pct={pct}", "Subir a pct=100.", "email"))
    if "rua" not in tags:
        out.append(Finding("MAIL-DMARC-NO-REPORTS", Severity.LOW,
                           "DMARC sin dirección de reportes: no hay visibilidad de los abusos",
                           "Sin etiqueta rua", "Agregar `rua=mailto:` a un buzón que se revise.",
                           "email"))
    return out


def analyze_caa(caa: list[tuple]) -> list[Finding]:
    if any(tag in ("issue", "issuewild") for _, tag, _ in caa):
        return []
    return [Finding("DNS-CAA-MISSING", Severity.LOW,
                    "Cualquier autoridad certificadora puede emitir certificados del dominio",
                    "Sin registros CAA issue/issuewild",
                    "Publicar registros CAA con las autoridades que sí se usan.", "dns")]
