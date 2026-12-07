#!/usr/bin/env python3
"""Mapa de superficie y cobertura obligatoria.

  mapa.py armar <proyecto> [--alcance scope.txt] [--sin-compilar] [--con-vistas]
      Compila (forge build --ast), lista cada contrato del alcance y cada función que cambia estado,
      con sus guardias, qué variables escribe (siguiendo llamadas internas) y qué llamadas externas hace.
      Escribe <proyecto>/superhunter/mapa.json, mapa.md y una plantilla revision.json.

  mapa.py revisar <proyecto>
      Lee revision.json y dice qué funciones faltan por pasar en cada enfoque. Sale con código 1 si falta algo.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import solast  # noqa: E402

ENFOQUES = ["permisos", "dueno", "bloqueos", "contabilidad", "oraculos", "integraciones", "cadenas",
            "inicializacion", "reentrada", "economia", "docs"]


def armar(proyecto, alcance_archivo=None, compilar=True, con_vistas=False):
    if compilar:
        solast.compilar(proyecto)
    alcance = solast.leer_alcance(proyecto, alcance_archivo)
    ix = solast.Indice(proyecto, alcance=alcance)
    mapa = {"proyecto": str(proyecto), "alcance": sorted(alcance) if alcance else None, "contratos": []}
    for cid in sorted(ix.contratos_concretos(con_abstractos=True), key=lambda c: ix.ruta_de[c]):
        filas = []
        for fid in ix.entradas(cid, con_vistas=con_vistas):
            t = ix.transitivo(fid, cid)
            filas.append({
                "funcion": ix.firma(ix.funcs[fid]),
                "definida_en": ix.nombre(ix.contrato_de[fid]),
                "guardias": ix.modificadores(fid),
                "usa_sender": t["usa_sender"],
                "escribe": sorted({ix.nombre(v) for v in t["escribe"]}),
                "externas": sorted({(n.get("expression", {}).get("memberName") or "?") for n in t["externas"]}),
                "bajo_nivel": len(t["bajo_nivel"]),
            })
        mapa["contratos"].append({"contrato": ix.nombre(cid), "archivo": ix.ruta_de[cid], "entradas": filas})
    sal = Path(proyecto) / "superhunter"
    sal.mkdir(exist_ok=True)
    (sal / "mapa.json").write_text(json.dumps(mapa, indent=1, ensure_ascii=False))
    md = ["# Mapa de superficie", ""]
    total = 0
    for c in mapa["contratos"]:
        md.append(f"## {c['contrato']} ({c['archivo']})")
        for f in c["entradas"]:
            total += 1
            g = ", ".join(f["guardias"]) or "sin modificadores"
            md.append(f"- `{f['funcion']}` — {g}; escribe: {', '.join(f['escribe']) or 'nada'}; "
                      f"externas: {', '.join(f['externas']) or 'ninguna'}"
                      + (f"; llamadas de bajo nivel: {f['bajo_nivel']}" if f["bajo_nivel"] else ""))
        md.append("")
    (sal / "mapa.md").write_text("\n".join(md))
    # revision.json se fusiona: conserva las marcas que ya había y agrega funciones nuevas
    rev = sal / "revision.json"
    previo = json.loads(rev.read_text()) if rev.exists() else {}
    nuevo = {c["contrato"]: {f["funcion"]: previo.get(c["contrato"], {}).get(f["funcion"], []) for f in c["entradas"]}
             for c in mapa["contratos"]}
    rev.write_text(json.dumps(nuevo, indent=1, ensure_ascii=False))
    print(f"{len(mapa['contratos'])} contratos, {total} funciones que cambian estado -> {sal}/mapa.md")
    return mapa


def revisar(proyecto, enfoques=ENFOQUES):
    sal = Path(proyecto) / "superhunter"
    mapa = json.loads((sal / "mapa.json").read_text())
    rev = json.loads((sal / "revision.json").read_text())
    faltan, total, hechas = [], 0, 0
    for c in mapa["contratos"]:
        for f in c["entradas"]:
            marcas = set(rev.get(c["contrato"], {}).get(f["funcion"], []))
            for e in enfoques:
                total += 1
                if e in marcas:
                    hechas += 1
                else:
                    faltan.append(f"{c['contrato']}.{f['funcion']} :: {e}")
    print(f"cobertura {hechas}/{total} ({100 * hechas / max(total, 1):.0f}%)")
    for x in faltan[:200]:
        print("  falta", x)
    if len(faltan) > 200:
        print(f"  ... y {len(faltan) - 200} más")
    return 0 if not faltan else 1


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "armar":
        alc = a[a.index("--alcance") + 1] if "--alcance" in a else None
        armar(a[1], alc, compilar="--sin-compilar" not in a, con_vistas="--con-vistas" in a)
    elif len(a) >= 2 and a[0] == "revisar":
        sys.exit(revisar(a[1]))
    else:
        sys.exit(__doc__)
