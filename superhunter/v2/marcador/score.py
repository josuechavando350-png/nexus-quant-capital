#!/usr/bin/env python3
"""Marcador de SUPERHUNTER: compara nuestros hallazgos contra la verdad oficial de cada concurso.

Archivos por concurso (slug = nombre del repo de Code4rena):
  verdad/<slug>.json     {"hallazgos": [{"id": "H-01", "sev": "H", "titulo": ..., "clase": ..., "archivos": [...], "funciones": [...]}]}
                         Se llena SOLO después de que nuestros hallazgos estén escritos.
  hallazgos/<slug>.json  {"hallazgos": [{"id": "N-01", "sev": "H|M|L", "titulo": ..., "clase": ..., "archivos": [...],
                                          "funciones": [...], "poc": true|false}]}
  calif/<slug>.json      {"N-01": "M-03", "N-02": ["M-01", "H-02~"], "N-03": null}
                         Emparejamiento decidido por una persona (o un revisor aparte). "~" = acierto parcial.
                         Una lista cuenta para recall en todos; para precisión manda el primero.
                         Si nuestro hallazgo era L y coincide con una H/M oficial, cuenta como parcial.

Uso:
  score.py sugerir <slug>           propone emparejamientos por archivos, funciones y clase (ayuda, no decide)
  score.py calificar dev|cerrado|tercera|<slug>... [--json] [--juez]   (--juez usa calif_juez/ de un juez independiente)
"""
import json
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
ALTAS = {"H", "M"}


def cargar(carpeta, slug):
    p = AQUI / carpeta / f"{slug}.json"
    if not p.exists():
        return None
    return json.loads(p.read_text())


def _conj(xs):
    return {str(x).lower().strip() for x in xs or []}


def parecido(nuestro, oficial):
    a = _conj(nuestro.get("funciones")) & _conj(oficial.get("funciones"))
    b = _conj(nuestro.get("archivos")) & _conj(oficial.get("archivos"))
    c = 1 if nuestro.get("clase") and nuestro.get("clase") == oficial.get("clase") else 0
    return 3 * len(a) + 2 * len(b) + c


def sugerir(slug):
    nos, ver = cargar("hallazgos", slug), cargar("verdad", slug)
    if not nos or not ver:
        sys.exit(f"faltan hallazgos o verdad para {slug}")
    for h in nos["hallazgos"]:
        ranking = sorted(ver["hallazgos"], key=lambda o: -parecido(h, o))[:3]
        opciones = ", ".join(f"{o['id']}({parecido(h, o)})" for o in ranking if parecido(h, o) > 0) or "ninguno"
        print(f"{h['id']} [{h['sev']}] {h['titulo'][:70]} -> {opciones}")


CARPETA_CALIF = "calif"


def calificar_uno(slug):
    nos, ver, cal = cargar("hallazgos", slug), cargar("verdad", slug), cargar(CARPETA_CALIF, slug)
    if ver is None or nos is None or cal is None:
        return {"slug": slug, "estado": "incompleto",
                "falta": [n for n, x in (("verdad", ver), ("hallazgos", nos), ("calif", cal)) if x is None]}
    oficiales = {o["id"]: o for o in ver["hallazgos"]}
    hm = [o for o in oficiales.values() if o["sev"] in ALTAS]
    tocados = {}  # id oficial -> "completo" | "parcial"
    reclamados = [h for h in nos["hallazgos"] if h["sev"] in ALTAS]
    validos = parciales = falsos = 0
    poc_total = poc_validos = 0
    for h in nos["hallazgos"]:
        destinos = cal.get(h["id"])
        destinos = destinos if isinstance(destinos, list) else ([destinos] if destinos else [])
        # un hallazgo que se reporta como L y coincide con una H/M oficial cuenta solo como parcial:
        # en Code4rena un Low no se sube a H/M después
        bajo = h["sev"] not in ALTAS
        for d in destinos:
            oid_d = d.rstrip("~")
            if oid_d not in oficiales:
                raise ValueError(f"{slug}: {h['id']} apunta a {oid_d}, que no está en la verdad")
            if oficiales[oid_d]["sev"] in ALTAS:
                parcial_d = d.endswith("~") or bajo
                previo = tocados.get(oid_d)
                tocados[oid_d] = "completo" if (not parcial_d or previo == "completo") else "parcial"
        destino = destinos[0] if destinos else None
        parcial = bool(destino and destino.endswith("~"))
        oid = destino.rstrip("~") if destino else None
        es_hm = bool(oid) and oficiales[oid]["sev"] in ALTAS
        if h["sev"] in ALTAS:
            if es_hm and not parcial:
                validos += 1
            elif es_hm and parcial:
                parciales += 1
            else:
                falsos += 1
            if h.get("poc"):
                poc_total += 1
                poc_validos += 1 if (es_hm and not parcial) else 0
    completos = sum(1 for v in tocados.values() if v == "completo")
    medios = sum(1 for v in tocados.values() if v == "parcial")
    altas_of = [o for o in hm if o["sev"] == "H"]
    return {"slug": slug, "estado": "ok", "oficiales_hm": len(hm), "oficiales_h": len(altas_of),
            "completos": completos, "parciales": medios,
            "altas_encontradas": sum(1 for o in altas_of if tocados.get(o["id"]) == "completo"),
            "reclamados_hm": len(reclamados), "validos": validos, "reclamos_parciales": parciales, "falsos": falsos,
            "poc_total": poc_total, "poc_validos": poc_validos,
            "escapados": [o["id"] for o in hm if o["id"] not in tocados]}


def pct(a, b):
    return f"{100 * a / b:.0f}%" if b else "n/a"


def resumen(filas):
    ok = [f for f in filas if f["estado"] == "ok"]
    t = {k: sum(f[k] for f in ok) for k in ("oficiales_hm", "oficiales_h", "completos", "parciales", "altas_encontradas",
                                             "reclamados_hm", "validos", "reclamos_parciales", "falsos", "poc_total", "poc_validos")}
    t["recall_completo"] = pct(t["completos"], t["oficiales_hm"])
    t["recall_con_parciales"] = pct(t["completos"] + 0.5 * t["parciales"], t["oficiales_hm"])
    t["precision_hm"] = pct(t["validos"] + 0.5 * t["reclamos_parciales"], t["reclamados_hm"])
    t["precision_con_poc"] = pct(t["poc_validos"], t["poc_total"])
    t["incompletos"] = [f["slug"] for f in filas if f["estado"] != "ok"]
    return t


def main(argv):
    if len(argv) < 2:
        sys.exit(__doc__)
    if argv[0] == "sugerir":
        return sugerir(argv[1])
    if argv[0] != "calificar":
        sys.exit(__doc__)
    global CARPETA_CALIF
    if "--juez" in argv:
        CARPETA_CALIF = "calif_juez"  # emparejamiento de un juez independiente
    bench = json.loads((AQUI / "bench.json").read_text())
    slugs = []
    for a in argv[1:]:
        if isinstance(bench.get(a), list):  # grupos: dev, cerrado, tercera...
            slugs += [c["slug"] for c in bench[a]]
        elif not a.startswith("--"):
            slugs.append(a)
    filas = [calificar_uno(s) for s in slugs]
    total = resumen(filas)
    if "--json" in argv:
        print(json.dumps({"concursos": filas, "total": total}, indent=1, ensure_ascii=False))
        return
    for f in filas:
        if f["estado"] != "ok":
            print(f"{f['slug']}: incompleto (falta {', '.join(f['falta'])})")
            continue
        print(f"{f['slug']}: {f['completos']}+{f['parciales']}~ de {f['oficiales_hm']} H/M "
              f"(altas {f['altas_encontradas']}/{f['oficiales_h']}); reclamados {f['reclamados_hm']}, falsos {f['falsos']}")
    print(f"TOTAL: recall {total['recall_completo']} completo, {total['recall_con_parciales']} con parciales; "
          f"altas {total['altas_encontradas']}/{total['oficiales_h']}; precisión {total['precision_hm']}; "
          f"con PoC {total['precision_con_poc']} ({total['poc_validos']}/{total['poc_total']})")


if __name__ == "__main__":
    main(sys.argv[1:])
