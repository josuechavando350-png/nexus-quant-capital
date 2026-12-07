#!/usr/bin/env python3
"""Activa las listas de chequeo según lo que importe el código del alcance.

  activar.py <proyecto> [--alcance scope.txt]
Escribe <proyecto>/superhunter/integraciones.md con cada lista que aplica, los archivos que la activaron y sus puntos.
"""
import json
import re
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
import solast  # noqa: E402


def activar(proyecto, alcance_archivo=None):
    proyecto = Path(proyecto)
    alcance = solast.leer_alcance(proyecto, alcance_archivo)
    archivos = []
    for f in proyecto.rglob("*.sol"):
        rel = f.relative_to(proyecto).as_posix()
        if not f.is_file() or rel.startswith(("out/", "cache", "superhunter/")):
            continue
        if any(x in rel for x in ("lib/", "node_modules/", "test/", "tests/", "script/", "mock", "Mock")):
            continue
        if alcance and not any(rel == a or a.endswith("/" + rel) or rel.endswith("/" + a) for a in alcance):
            continue
        archivos.append(f)
    patrones = json.loads((AQUI / "patrones.json").read_text())
    md = ["# Listas de chequeo que aplican", ""]
    activas = []
    for nombre, pat in patrones.items():
        rx = re.compile(pat)
        quienes = sorted({f.relative_to(proyecto).as_posix() for f in archivos if rx.search(f.read_text(errors="ignore"))})
        if not quienes:
            continue
        activas.append(nombre)
        md.append((AQUI / "listas" / f"{nombre}.md").read_text().strip())
        md.append(f"\nActivada por: {', '.join(quienes[:8])}{' ...' if len(quienes) > 8 else ''}\n")
    sal = proyecto / "superhunter"
    sal.mkdir(exist_ok=True)
    (sal / "integraciones.md").write_text("\n".join(md))
    print("listas activas:", ", ".join(activas) or "ninguna")
    return activas


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    activar(a[0], a[a.index("--alcance") + 1] if "--alcance" in a else None)
