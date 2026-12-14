"""HTTP response header and cookie analysis. Pure functions, no network."""
from __future__ import annotations

import re

from ..model import Finding, Severity

HSTS_MIN_AGE = 15552000  # 180 days

Headers = dict[str, list[str]]  # lower-cased name -> values


def _first(headers: Headers, name: str) -> str | None:
    values = headers.get(name)
    return values[0] if values else None


def parse_csp(value: str) -> dict[str, list[str]]:
    policy: dict[str, list[str]] = {}
    for part in value.split(";"):
        tokens = part.split()
        if tokens and tokens[0].lower() not in policy:  # first occurrence wins
            policy[tokens[0].lower()] = [t.lower() for t in tokens[1:]]
    return policy


def _hsts(headers: Headers) -> list[Finding]:
    value = _first(headers, "strict-transport-security")
    fix = ("Enviar `Strict-Transport-Security: max-age=31536000; includeSubDomains` "
           "en todas las respuestas HTTPS.")
    if value is None:
        return [Finding("HDR-HSTS-MISSING", Severity.HIGH,
                        "El sitio no obliga a los navegadores a usar HTTPS (falta HSTS)",
                        "Cabecera Strict-Transport-Security ausente", fix, "headers")]
    match = re.search(r"max-age\s*=\s*\"?(\d+)", value, re.I)
    age = int(match.group(1)) if match else 0
    out = []
    if age < HSTS_MIN_AGE:
        out.append(Finding("HDR-HSTS-SHORT", Severity.MEDIUM,
                           "HSTS con vigencia demasiado corta",
                           f"max-age={age} (mínimo recomendado {HSTS_MIN_AGE})", fix, "headers"))
    if "includesubdomains" not in value.lower():
        out.append(Finding("HDR-HSTS-NO-SUBDOMAINS", Severity.LOW,
                           "HSTS no cubre los subdominios",
                           f"Strict-Transport-Security: {value}", fix, "headers"))
    return out


def _csp(headers: Headers) -> list[Finding]:
    value = _first(headers, "content-security-policy")
    xfo = (_first(headers, "x-frame-options") or "").strip().lower()
    out = []
    if value is None:
        out.append(Finding("HDR-CSP-MISSING", Severity.MEDIUM,
                           "Sin política de seguridad de contenido (CSP)",
                           "Cabecera Content-Security-Policy ausente",
                           "Definir una CSP que limite de dónde se cargan scripts; empezar en "
                           "modo Report-Only y endurecerla.", "headers"))
        policy = {}
    else:
        policy = parse_csp(value)
        scripts = policy.get("script-src", policy.get("default-src"))
        if scripts is None:
            out.append(Finding("HDR-CSP-NO-SCRIPT-SRC", Severity.MEDIUM,
                               "La CSP no restringe los scripts",
                               "Sin script-src ni default-src",
                               "Agregar `script-src 'self'` más los orígenes necesarios.",
                               "headers"))
        else:
            hardened = any(t.startswith(("'nonce-", "'sha256-", "'sha384-", "'sha512-"))
                           for t in scripts)
            if "'unsafe-inline'" in scripts and not hardened:
                out.append(Finding("HDR-CSP-UNSAFE-INLINE", Severity.MEDIUM,
                                   "La CSP permite scripts en línea, lo que anula su protección "
                                   "contra XSS",
                                   "script-src incluye 'unsafe-inline' sin nonce ni hash",
                                   "Sustituir 'unsafe-inline' por nonces o hashes.", "headers"))
            if "'unsafe-eval'" in scripts:
                out.append(Finding("HDR-CSP-UNSAFE-EVAL", Severity.LOW,
                                   "La CSP permite eval()",
                                   "script-src incluye 'unsafe-eval'",
                                   "Quitar 'unsafe-eval' y el código que dependa de eval().",
                                   "headers"))
            wide = sorted({t for t in scripts if t in ("*", "http:", "https:", "data:")})
            if wide and "'strict-dynamic'" not in scripts:
                out.append(Finding("HDR-CSP-WILDCARD", Severity.MEDIUM,
                                   "La CSP acepta scripts de cualquier origen",
                                   f"script-src incluye {' '.join(wide)}",
                                   "Listar solo los orígenes de script necesarios.", "headers"))
    ancestors = policy.get("frame-ancestors")
    framing_ok = (ancestors is not None and "*" not in ancestors) or xfo in ("deny", "sameorigin")
    if not framing_ok:
        out.append(Finding("HDR-CLICKJACKING", Severity.MEDIUM,
                           "El sitio puede incrustarse en páginas ajenas (clickjacking)",
                           "Sin frame-ancestors restrictivo ni X-Frame-Options válido",
                           "Enviar `Content-Security-Policy: frame-ancestors 'self'` "
                           "(y `X-Frame-Options: SAMEORIGIN` por compatibilidad).", "headers"))
    return out


def _misc(headers: Headers) -> list[Finding]:
    out = []
    if (_first(headers, "x-content-type-options") or "").strip().lower() != "nosniff":
        out.append(Finding("HDR-NOSNIFF-MISSING", Severity.LOW,
                           "El navegador puede reinterpretar el tipo de los archivos",
                           "X-Content-Type-Options: nosniff ausente",
                           "Enviar `X-Content-Type-Options: nosniff`.", "headers"))
    referrer = (_first(headers, "referrer-policy") or "").strip().lower()
    last = referrer.split(",")[-1].strip()
    if not referrer or last in ("unsafe-url", "no-referrer-when-downgrade"):
        out.append(Finding("HDR-REFERRER-POLICY", Severity.LOW,
                           "Las URL completas pueden filtrarse a sitios de terceros",
                           f"Referrer-Policy: {referrer or 'ausente'}",
                           "Enviar `Referrer-Policy: strict-origin-when-cross-origin`.",
                           "headers"))
    if _first(headers, "permissions-policy") is None:
        out.append(Finding("HDR-PERMISSIONS-POLICY", Severity.INFO,
                           "Sin Permissions-Policy",
                           "Cabecera Permissions-Policy ausente",
                           "Desactivar las funciones que el sitio no usa, p. ej. "
                           "`camera=(), microphone=(), geolocation=()`.", "headers"))
    for name in ("server", "x-powered-by", "x-aspnet-version"):
        value = _first(headers, name)
        if value and re.search(r"\d+\.\d+", value):
            out.append(Finding("HDR-VERSION-DISCLOSURE", Severity.LOW,
                               "El servidor revela su software y versión",
                               f"{name}: {value[:80]}",
                               "Ocultar la versión en la configuración del servidor.",
                               "headers"))
    origin = (_first(headers, "access-control-allow-origin") or "").strip()
    creds = (_first(headers, "access-control-allow-credentials") or "").strip().lower()
    if creds == "true" and origin in ("*", "null"):
        out.append(Finding("HDR-CORS-CREDENTIALS", Severity.HIGH,
                           "CORS con credenciales abierto a cualquier origen",
                           f"Access-Control-Allow-Origin: {origin} con Allow-Credentials: true",
                           "Responder solo a una lista fija de orígenes de confianza.",
                           "headers"))
    return out


_SESSION_HINT = re.compile(r"sess|auth|token|sid|login|jwt|csrf|xsrf", re.I)


def analyze_cookies(set_cookie: list[str]) -> list[Finding]:
    out = []
    for raw in set_cookie:
        parts = [p.strip() for p in raw.split(";")]
        name = parts[0].split("=", 1)[0].strip()
        if not name:
            continue
        attrs = {p.split("=", 1)[0].strip().lower() for p in parts[1:]}
        sensitive = bool(_SESSION_HINT.search(name)) or name.startswith(("__Host-", "__Secure-"))
        missing = [label for key, label in
                   (("secure", "Secure"), ("httponly", "HttpOnly"), ("samesite", "SameSite"))
                   if key not in attrs]
        # A CSRF token that scripts must read legitimately lacks HttpOnly.
        if re.search(r"csrf|xsrf", name, re.I) and "HttpOnly" in missing:
            missing.remove("HttpOnly")
        if missing:
            out.append(Finding("COOKIE-FLAGS",
                               Severity.MEDIUM if sensitive else Severity.LOW,
                               "Cookie sin atributos de protección",
                               f"Cookie `{name}` sin {', '.join(missing)}",
                               "Emitir las cookies con `Secure; HttpOnly; SameSite=Lax` "
                               "(o Strict).", "cookies"))
    return out


def analyze_headers(headers: Headers) -> list[Finding]:
    """Findings for the headers of an HTTPS response."""
    return (_hsts(headers) + _csp(headers) + _misc(headers)
            + analyze_cookies(headers.get("set-cookie", [])))
