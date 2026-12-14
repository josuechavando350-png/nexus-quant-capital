"""TLS certificate and protocol analysis. Pure functions, no network."""
from __future__ import annotations

import datetime as dt
from dataclasses import dataclass

from ..model import Finding, Severity


@dataclass
class TlsInfo:
    verified: bool                       # chain and host name validated
    error: str = ""                      # verification or handshake error
    version: str = ""                    # negotiated, e.g. "TLSv1.3"
    cipher: str = ""
    not_after: dt.datetime | None = None # certificate expiry (UTC)
    legacy_accepted: list[str] | None = None  # None: could not be tested


def analyze_tls(info: TlsInfo, now: dt.datetime) -> list[Finding]:
    renew = "Renovar el certificado y automatizar la renovación (p. ej. ACME/Let's Encrypt)."
    if not info.verified:
        return [Finding("TLS-CERT-INVALID", Severity.CRITICAL,
                        "El certificado HTTPS no es válido: los navegadores muestran una "
                        "advertencia y la conexión puede ser interceptada",
                        info.error or "La validación del certificado falló",
                        "Instalar un certificado vigente, emitido por una autoridad reconocida "
                        "y que cubra este nombre de dominio, con la cadena completa.", "tls")]
    out = []
    if info.not_after is not None:
        days = (info.not_after - now).days
        when = info.not_after.date().isoformat()
        if days < 14:
            out.append(Finding("TLS-CERT-EXPIRING", Severity.HIGH,
                               "El certificado HTTPS vence en menos de 14 días",
                               f"Vence el {when} (faltan {days} días)", renew, "tls"))
        elif days < 30:
            out.append(Finding("TLS-CERT-EXPIRING", Severity.MEDIUM,
                               "El certificado HTTPS vence en menos de 30 días",
                               f"Vence el {when} (faltan {days} días)", renew, "tls"))
    if info.version in ("SSLv3", "TLSv1", "TLSv1.1"):
        out.append(Finding("TLS-OLD-NEGOTIATED", Severity.HIGH,
                           "El servidor negocia una versión obsoleta de TLS",
                           f"Versión negociada: {info.version}",
                           "Habilitar TLS 1.2 y 1.3 y desactivar las versiones anteriores.",
                           "tls"))
    elif info.legacy_accepted:
        out.append(Finding("TLS-LEGACY-ENABLED", Severity.MEDIUM,
                           "El servidor todavía acepta versiones obsoletas de TLS",
                           f"Acepta: {', '.join(info.legacy_accepted)}",
                           "Desactivar TLS 1.0 y 1.1; dejar solo 1.2 y 1.3.", "tls"))
    return out
