"""Network collectors and the posture audit entry point.

Everything here is what an ordinary browser or mail server already does:
a DNS lookup, a TLS handshake, GET / and GET /.well-known/security.txt.
About ten requests per audit, no crawling, no fuzzing, no authentication.
"""
from __future__ import annotations

import datetime as dt
import http.client
import ipaddress
import socket
import ssl

from .. import __version__, dnsq
from ..model import Finding, Report, Severity
from ..scope import Scope, normalize_host
from .email import analyze_caa, analyze_dmarc, analyze_spf
from .headers import Headers, analyze_headers
from .tls import TlsInfo, analyze_tls

USER_AGENT = f"nqc-sentinel/{__version__} (auditoria de postura autorizada)"
MAX_BODY = 65536


class CollectError(Exception):
    pass


def resolve_public(host: str) -> list[str]:
    """Resolve host and refuse anything that is not a public address."""
    try:
        infos = socket.getaddrinfo(host, None, type=socket.SOCK_STREAM)
    except OSError as exc:
        raise CollectError(f"no se pudo resolver {host}: {exc}") from None
    addresses = list(dict.fromkeys(info[4][0] for info in infos))
    if not addresses:
        raise CollectError(f"{host} no tiene direcciones")
    for address in addresses:
        if not ipaddress.ip_address(address.split("%")[0]).is_global:
            raise CollectError(f"{host} resuelve a una dirección no pública ({address})")
    return addresses


def _request(sock, host: str, path: str) -> tuple[int, Headers, bytes]:
    sock.sendall((f"GET {path} HTTP/1.1\r\nHost: {host}\r\nUser-Agent: {USER_AGENT}\r\n"
                  "Accept: */*\r\nConnection: close\r\n\r\n").encode("ascii"))
    response = http.client.HTTPResponse(sock, method="GET")
    response.begin()
    headers: Headers = {}
    for name, value in response.getheaders():
        headers.setdefault(name.lower(), []).append(value)
    body = response.read(MAX_BODY)
    return response.status, headers, body


def fetch_https(host: str, address: str, path: str, timeout: float, port: int = 443,
                context: ssl.SSLContext | None = None):
    """GET over verified TLS. Returns (TlsInfo, status, headers, body)."""
    context = context or ssl.create_default_context()
    try:
        with socket.create_connection((address, port), timeout=timeout) as raw:
            with context.wrap_socket(raw, server_hostname=host) as tls:
                cert = tls.getpeercert() or {}
                not_after = None
                if cert.get("notAfter"):
                    not_after = dt.datetime.fromtimestamp(
                        ssl.cert_time_to_seconds(cert["notAfter"]), dt.timezone.utc)
                info = TlsInfo(True, version=tls.version() or "",
                               cipher=(tls.cipher() or ("",))[0], not_after=not_after)
                status, headers, body = _request(tls, host, path)
                return info, status, headers, body
    except ssl.SSLCertVerificationError as exc:
        return TlsInfo(False, error=exc.verify_message or str(exc)), None, {}, b""
    except (OSError, http.client.HTTPException) as exc:
        raise CollectError(f"HTTPS no disponible en {host}: {exc}") from None


def probe_legacy_tls(host: str, address: str, timeout: float) -> list[str] | None:
    """Which of TLS 1.0/1.1 the server accepts; None when this client cannot test."""
    accepted = []
    for label, version in (("TLS 1.0", ssl.TLSVersion.TLSv1), ("TLS 1.1", ssl.TLSVersion.TLSv1_1)):
        try:
            context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
            context.check_hostname = False
            context.verify_mode = ssl.CERT_NONE  # handshake probe only; no data is exchanged
            context.set_ciphers("DEFAULT:@SECLEVEL=0")
            context.minimum_version = version
            context.maximum_version = version
        except (ssl.SSLError, ValueError):
            return None
        try:
            with socket.create_connection((address, 443), timeout=timeout) as raw:
                with context.wrap_socket(raw, server_hostname=host):
                    accepted.append(label)
        except ssl.SSLError as exc:
            reason = (getattr(exc, "reason", "") or str(exc)).upper()
            if "NO_PROTOCOLS_AVAILABLE" in reason or "UNSUPPORTED_PROTOCOL" in reason \
                    or "NO_CIPHERS_AVAILABLE" in reason:
                return None  # local OpenSSL refuses to offer it
        except OSError:
            return None
    return accepted


def check_http_redirect(host: str, address: str, timeout: float,
                        port: int = 80) -> Finding | None:
    """Plain HTTP must redirect to HTTPS (or be closed)."""
    try:
        with socket.create_connection((address, port), timeout=timeout) as sock:
            status, headers, _ = _request(sock, host, "/")
    except (OSError, http.client.HTTPException):
        return None  # port 80 closed: nothing is served in clear text
    location = (headers.get("location") or [""])[0]
    if status in (301, 302, 303, 307, 308) and location.lower().startswith("https://"):
        return None
    return Finding("HTTP-NO-REDIRECT", Severity.HIGH,
                   "El sitio responde por HTTP sin cifrar y no redirige a HTTPS",
                   f"http://{host}/ respondió {status}"
                   + (f" con Location: {location[:80]}" if location else ""),
                   "Redirigir todo el tráfico HTTP a HTTPS con un 301.", "headers",
                   f"http://{host}/")


def _dns(report: Report, name: str, rtype: int, resolver: str, timeout: float, what: str):
    try:
        return dnsq.query(name, rtype, resolver, timeout)
    except dnsq.DnsError as exc:
        report.notes.append(f"No se pudo consultar {what}: {exc}")
        return None


def audit(host: str, scope: Scope, now: dt.datetime, resolver: str = "1.1.1.1",
          timeout: float = 10.0) -> Report:
    """Run the full passive posture audit against an authorized host."""
    host = normalize_host(host)
    entry = scope.authorize(host, now.date())
    report = Report(host, "posture", now.strftime("%Y-%m-%dT%H:%M:%SZ"))
    report.notes.append(f"Autorizado por: {entry.authorized_by} (vigente hasta {entry.expires})")

    try:
        address = resolve_public(host)[0]
        info, status, headers, _ = fetch_https(host, address, "/", timeout)
    except CollectError as exc:
        report.notes.append(f"Revisión web omitida: {exc}")
    else:
        if info.verified:
            info.legacy_accepted = probe_legacy_tls(host, address, timeout)
            if info.legacy_accepted is None:
                report.notes.append("No se pudo probar TLS 1.0/1.1 desde este equipo")
            report.findings += analyze_headers(headers)
            try:
                _, sec_status, _, body = fetch_https(host, address,
                                                     "/.well-known/security.txt", timeout)
            except CollectError:
                sec_status, body = None, b""
            if sec_status != 200 or b"contact:" not in body.lower():
                report.findings.append(Finding(
                    "WEB-SECURITY-TXT", Severity.INFO,
                    "Sin security.txt: quien encuentre una falla no sabe a quién avisar",
                    f"/.well-known/security.txt respondió {sec_status}",
                    "Publicar /.well-known/security.txt con un Contact: vigente (RFC 9116).",
                    "headers"))
        else:
            report.notes.append("Cabeceras no revisadas: el certificado no es válido")
        report.findings += analyze_tls(info, now)
        redirect = check_http_redirect(host, address, timeout)
        if redirect:
            report.findings.append(redirect)

    # Mail and CAA policy live on the registrable domain, not on "www".
    mail_domain = host[4:] if host.startswith("www.") and host.count(".") >= 2 else host
    if mail_domain.count(".") >= 2:
        report.notes.append(
            f"Correo revisado en {mail_domain}; si es un subdominio, SPF y DMARC pueden "
            "heredarse del dominio principal: audítalo también")
    txt = _dns(report, mail_domain, dnsq.TXT, resolver, timeout, "SPF")
    if txt is not None:
        report.findings += analyze_spf(txt)
    dmarc = _dns(report, "_dmarc." + mail_domain, dnsq.TXT, resolver, timeout, "DMARC")
    if dmarc is not None:
        report.findings += analyze_dmarc(dmarc)
    # CAA is inherited from the closest ancestor that publishes it (RFC 8659).
    name, caa = host, None
    while True:
        caa = _dns(report, name, dnsq.CAA, resolver, timeout, "CAA")
        if caa is None or caa or name.count(".") < 2:
            break
        name = name.split(".", 1)[1]
    if caa is not None:
        report.findings += analyze_caa(caa)
    return report
