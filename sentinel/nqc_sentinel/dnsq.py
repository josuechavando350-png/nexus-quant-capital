"""Minimal DNS client (TXT, MX, CAA) with strict response parsing."""
from __future__ import annotations

import secrets
import socket
import struct

TXT, MX, CAA = 16, 15, 257
_MAX_POINTERS = 32


class DnsError(Exception):
    pass


def encode_name(name: str) -> bytes:
    out = b""
    for label in name.rstrip(".").split("."):
        raw = label.encode("ascii")
        if not 0 < len(raw) < 64:
            raise DnsError(f"bad label in {name!r}")
        out += bytes([len(raw)]) + raw
    return out + b"\x00"


def build_query(name: str, rtype: int, txid: int) -> bytes:
    header = struct.pack("!HHHHHH", txid, 0x0100, 1, 0, 0, 0)  # RD set
    return header + encode_name(name) + struct.pack("!HH", rtype, 1)


def _read_name(msg: bytes, pos: int) -> tuple[str, int]:
    """Decode a possibly compressed name. Returns (name, offset after it)."""
    labels, end, jumps = [], None, 0
    while True:
        if pos >= len(msg):
            raise DnsError("name runs past end of message")
        length = msg[pos]
        if length & 0xC0 == 0xC0:
            if pos + 1 >= len(msg):
                raise DnsError("truncated compression pointer")
            if end is None:
                end = pos + 2
            jumps += 1
            if jumps > _MAX_POINTERS:
                raise DnsError("compression loop")
            pos = ((length & 0x3F) << 8) | msg[pos + 1]
        elif length & 0xC0:
            raise DnsError("unsupported label type")
        elif length == 0:
            return ".".join(labels).lower(), (end if end is not None else pos + 1)
        else:
            if pos + 1 + length > len(msg):
                raise DnsError("label runs past end of message")
            labels.append(msg[pos + 1:pos + 1 + length].decode("ascii", "replace"))
            pos += 1 + length


def parse_response(msg: bytes, name: str, rtype: int, txid: int) -> list:
    """Return the answers of type rtype. NXDOMAIN/NODATA yield []."""
    if len(msg) < 12:
        raise DnsError("short message")
    rid, flags, qd, an, _, _ = struct.unpack("!HHHHHH", msg[:12])
    if rid != txid:
        raise DnsError("transaction id mismatch")
    if not flags & 0x8000:
        raise DnsError("not a response")
    if flags & 0x0200:
        raise DnsError("truncated")
    rcode = flags & 0x000F
    if rcode == 3:
        return []
    if rcode != 0:
        raise DnsError(f"server returned rcode {rcode}")
    if qd != 1:
        raise DnsError("unexpected question count")
    qname, pos = _read_name(msg, 12)
    if pos + 4 > len(msg):
        raise DnsError("truncated question")
    qtype, _ = struct.unpack("!HH", msg[pos:pos + 4])
    pos += 4
    if qname != name.rstrip(".").lower() or qtype != rtype:
        raise DnsError("question does not match the query")
    answers = []
    for _ in range(an):
        _, pos = _read_name(msg, pos)
        if pos + 10 > len(msg):
            raise DnsError("truncated record header")
        atype, _, _, rdlen = struct.unpack("!HHIH", msg[pos:pos + 10])
        pos += 10
        if pos + rdlen > len(msg):
            raise DnsError("record data runs past end of message")
        rdata = msg[pos:pos + rdlen]
        if atype == rtype:
            answers.append(_decode(msg, pos, rdata, rtype))
        pos += rdlen
    return answers


def _decode(msg: bytes, pos: int, rdata: bytes, rtype: int):
    if rtype == TXT:
        chunks, i = [], 0
        while i < len(rdata):
            n = rdata[i]
            if i + 1 + n > len(rdata):
                raise DnsError("bad TXT string")
            chunks.append(rdata[i + 1:i + 1 + n])
            i += 1 + n
        return b"".join(chunks).decode("utf-8", "replace")
    if rtype == MX:
        if len(rdata) < 3:
            raise DnsError("bad MX record")
        host, _ = _read_name(msg, pos + 2)
        return struct.unpack("!H", rdata[:2])[0], host
    if rtype == CAA:
        if len(rdata) < 2 or 2 + rdata[1] > len(rdata):
            raise DnsError("bad CAA record")
        tag = rdata[2:2 + rdata[1]].decode("ascii", "replace").lower()
        return rdata[0], tag, rdata[2 + rdata[1]:].decode("ascii", "replace")
    raise DnsError(f"unsupported record type {rtype}")


def _recv_exact(sock: socket.socket, n: int) -> bytes:
    buf = b""
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise DnsError("connection closed by resolver")
        buf += chunk
    return buf


def query(name: str, rtype: int, resolver: str = "1.1.1.1", timeout: float = 5.0) -> list:
    """Resolve over UDP, retrying over TCP when the answer is truncated."""
    txid = secrets.randbelow(1 << 16)
    packet = build_query(name, rtype, txid)
    family = socket.AF_INET6 if ":" in resolver else socket.AF_INET
    try:
        with socket.socket(family, socket.SOCK_DGRAM) as sock:
            sock.settimeout(timeout)
            sock.connect((resolver, 53))
            sock.send(packet)
            reply = sock.recv(4096)
        try:
            return parse_response(reply, name, rtype, txid)
        except DnsError as exc:
            if str(exc) != "truncated":
                raise
        with socket.create_connection((resolver, 53), timeout=timeout) as sock:
            sock.sendall(struct.pack("!H", len(packet)) + packet)
            (size,) = struct.unpack("!H", _recv_exact(sock, 2))
            return parse_response(_recv_exact(sock, size), name, rtype, txid)
    except OSError as exc:
        raise DnsError(f"resolver unreachable: {exc}") from None
