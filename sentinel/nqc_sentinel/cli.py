"""Command line: posture | code | ledger-verify."""
from __future__ import annotations

import argparse
import datetime as dt
import sys
from pathlib import Path

from . import __version__, ledger
from .code.secrets import load_baseline, scan_tree
from .code.workflows import scan_workflows
from .model import Report, Severity
from .report import to_markdown
from .scope import Scope, ScopeError


def _now() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0)


def _emit(report: Report, args) -> int:
    if args.out:
        out = Path(args.out)
        out.mkdir(parents=True, exist_ok=True)
        (out / "report.json").write_text(report.to_json(), encoding="utf-8")
        (out / "report.md").write_text(to_markdown(report), encoding="utf-8")
    if args.ledger:
        ledger.append(args.ledger, report.generated_at, f"{report.kind}-audit",
                      {"target": report.target, "report_sha256": report.digest(),
                       "score": report.score, "counts": report.counts()})
    print(report.to_json() if args.json else to_markdown(report), end="")
    worst = report.max_severity()
    if args.fail_on and worst is not None and worst >= Severity.parse(args.fail_on):
        return 1
    return 0


def _posture(args) -> int:
    from .posture.collect import audit
    try:
        scope = Scope.load(args.scope)
        report = audit(args.host, scope, _now(), resolver=args.resolver, timeout=args.timeout)
    except ScopeError as exc:
        print(f"Fuera de alcance: {exc}", file=sys.stderr)
        return 2
    return _emit(report, args)


def _code(args) -> int:
    root = Path(args.path)
    if not root.is_dir():
        print(f"No es un directorio: {root}", file=sys.stderr)
        return 2
    now = _now()
    report = Report(str(root.resolve().name), "code", now.strftime("%Y-%m-%dT%H:%M:%SZ"))
    secrets, scanned, skipped = scan_tree(root, load_baseline(args.baseline))
    ci, workflows = scan_workflows(root, args.workflows_dir)
    report.findings += secrets + ci
    report.notes.append(f"Archivos revisados en busca de secretos: {scanned} "
                        f"(omitidos por binarios o tamaño: {skipped})")
    report.notes.append(f"Workflows revisados: {workflows}")
    report.notes.append("No se revisó el historial de git, solo los archivos actuales")
    return _emit(report, args)


def _ledger_verify(args) -> int:
    try:
        count, head = ledger.verify(args.file)
    except ledger.LedgerError as exc:
        print(f"BITÁCORA ALTERADA: {exc}", file=sys.stderr)
        return 1
    print(f"Bitácora íntegra: {count} registros, cabeza {head}")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="nqc-sentinel", description=__doc__)
    parser.add_argument("--version", action="version", version=__version__)
    sub = parser.add_subparsers(dest="command", required=True)

    def common(p):
        p.add_argument("--out", help="directorio donde guardar report.json y report.md")
        p.add_argument("--json", action="store_true", help="imprimir JSON en vez de Markdown")
        p.add_argument("--ledger", help="bitácora encadenada donde registrar la auditoría")
        p.add_argument("--fail-on", choices=[s.name.lower() for s in Severity],
                       help="salir con código 1 si hay hallazgos de esta severidad o mayor")

    p = sub.add_parser("posture", help="auditoría pasiva de un dominio autorizado")
    p.add_argument("host")
    p.add_argument("--scope", required=True, help="archivo JSON de alcance autorizado")
    p.add_argument("--resolver", default="1.1.1.1")
    p.add_argument("--timeout", type=float, default=10.0)
    common(p)
    p.set_defaults(func=_posture)

    p = sub.add_parser("code", help="secretos y endurecimiento de CI en un repositorio")
    p.add_argument("path")
    p.add_argument("--baseline", help="huellas aceptadas, una por línea")
    p.add_argument("--workflows-dir", action="append",
                   help="directorio adicional con workflows (repetible)")
    common(p)
    p.set_defaults(func=_code)

    p = sub.add_parser("ledger-verify", help="verificar una bitácora encadenada")
    p.add_argument("file")
    p.set_defaults(func=_ledger_verify)

    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
