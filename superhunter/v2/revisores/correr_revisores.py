#!/usr/bin/env python3
"""Revisores independientes por enfoque + abogado del diablo.

  correr_revisores.py <proyecto> [--enfoques permisos,dueno,...] [--proveedor openai|anthropic] [--modelo X] [--seco]

Cada enfoque recibe, por separado y sin ver lo de los otros: el README del concurso, el mapa de superficie,
las pistas de los detectores, las listas de chequeo activadas y el código del alcance. Devuelve JSON con
el formato de formato_hallazgo.md. Después cada candidato pasa por el abogado del diablo.

Llaves: OPENAI_API_KEY u ANTHROPIC_API_KEY en el entorno (nunca en archivos). Con --seco solo escribe los
prompts en <proyecto>/superhunter/prompts/ para revisarlos o correrlos a mano.
Salida: <proyecto>/superhunter/candidatos.json y hallazgos.json (los que sobreviven al abogado).
"""
import json
import os
import sys
import urllib.request
from pathlib import Path

AQUI = Path(__file__).resolve().parent
TOPE_CODIGO = 180_000  # caracteres de código por prompt; si el alcance es mayor, se parte por archivos


def leer(p, tope=None):
    try:
        t = Path(p).read_text(errors="ignore")
    except OSError:
        return ""
    return t[:tope] if tope else t


def codigo_alcance(proyecto):
    import solast  # noqa: E402
    alc = solast.leer_alcance(proyecto) or set()
    trozos, actual = [], ""
    for rel in sorted(alc):
        cands = [proyecto / rel, proyecto.parent / rel] + [proyecto / Path(rel).relative_to(Path(rel).parts[0])
                                                             if len(Path(rel).parts) > 1 else proyecto / rel]
        f = next((c for c in cands if c.exists()), None)
        if not f:
            continue
        bloque = f"\n// ===== {rel} =====\n{leer(f)}"
        if len(actual) + len(bloque) > TOPE_CODIGO and actual:
            trozos.append(actual)
            actual = ""
        actual += bloque
    if actual:
        trozos.append(actual)
    return trozos or [""]


def llamar(proveedor, modelo, sistema, usuario):
    if proveedor == "openai":
        url, llave = "https://api.openai.com/v1/chat/completions", os.environ["OPENAI_API_KEY"]
        cuerpo = {"model": modelo, "messages": [{"role": "system", "content": sistema}, {"role": "user", "content": usuario}],
                  "response_format": {"type": "json_object"}}
        cab = {"Authorization": f"Bearer {llave}", "Content-Type": "application/json"}
    else:
        url, llave = "https://api.anthropic.com/v1/messages", os.environ["ANTHROPIC_API_KEY"]
        cuerpo = {"model": modelo, "max_tokens": 8000, "system": sistema, "messages": [{"role": "user", "content": usuario}]}
        cab = {"x-api-key": llave, "anthropic-version": "2023-06-01", "Content-Type": "application/json"}
    req = urllib.request.Request(url, data=json.dumps(cuerpo).encode(), headers=cab)
    with urllib.request.urlopen(req, timeout=600) as r:
        d = json.loads(r.read())
    texto = d["choices"][0]["message"]["content"] if proveedor == "openai" else d["content"][0]["text"]
    ini, fin = texto.find("{"), texto.rfind("}")
    return json.loads(texto[ini:fin + 1]) if ini >= 0 else {"hallazgos": []}


def main(a):
    if not a:
        sys.exit(__doc__)
    sys.path.insert(0, str(AQUI.parent))
    proyecto = Path(a[0]).resolve()
    sal = proyecto / "superhunter"
    sal.mkdir(exist_ok=True)
    enfoques = (a[a.index("--enfoques") + 1].split(",") if "--enfoques" in a
                else [p.stem for p in sorted((AQUI / "lentes").glob("*.md"))])
    proveedor = a[a.index("--proveedor") + 1] if "--proveedor" in a else "openai"
    modelo = a[a.index("--modelo") + 1] if "--modelo" in a else os.environ.get("SUPERHUNTER_MODELO", "")
    seco = "--seco" in a
    contexto = "\n\n".join([
        "# README del concurso\n" + leer(proyecto / "README.md", 40_000),
        "# Mapa de superficie\n" + leer(sal / "mapa.md", 40_000),
        "# Pistas de detectores (no confirmadas)\n" + leer(sal / "detectores.md", 30_000),
        "# Listas de chequeo activadas\n" + leer(sal / "integraciones.md", 20_000),
    ])
    formato = leer(AQUI / "formato_hallazgo.md")
    candidatos = []
    prompts = sal / "prompts"
    for enfoque in enfoques:
        sistema = ("Eres un auditor de contratos inteligentes en un concurso. Trabajas SOLO con este enfoque; otros "
                   "revisores cubren los demás. Reporta solo lo que puedas señalar en el código con archivo y función. "
                   + leer(AQUI / "lentes" / f"{enfoque}.md") + "\n" + formato)
        for i, trozo in enumerate(codigo_alcance(proyecto)):
            usuario = contexto + "\n\n# Código del alcance\n" + trozo
            if seco:
                prompts.mkdir(exist_ok=True)
                (prompts / f"{enfoque}-{i}.txt").write_text(sistema + "\n\n=====\n\n" + usuario)
                continue
            res = llamar(proveedor, modelo, sistema, usuario)
            for h in res.get("hallazgos", []):
                h["enfoque"] = enfoque
                candidatos.append(h)
    if seco:
        print(f"prompts en {prompts}")
        return
    (sal / "candidatos.json").write_text(json.dumps(candidatos, indent=1, ensure_ascii=False))
    abogado = leer(AQUI / "abogado_del_diablo.md")
    vivos = []
    for h in candidatos:
        if h.get("sev") not in ("H", "M"):
            vivos.append(h)
            continue
        v = llamar(proveedor, modelo, abogado, contexto[:60_000] + "\n\n# Hallazgo\n" + json.dumps(h, ensure_ascii=False))
        h["abogado"] = v
        if v.get("veredicto") == "se_cae":
            continue
        if v.get("veredicto") == "baja_a_L":
            h["sev"] = "L"
        vivos.append(h)
    for k, h in enumerate(vivos, 1):
        h["id"] = f"N-{k:02d}"
    (sal / "hallazgos.json").write_text(json.dumps({"hallazgos": vivos}, indent=1, ensure_ascii=False))
    print(f"{len(candidatos)} candidatos, {len(vivos)} sobreviven al abogado del diablo")


if __name__ == "__main__":
    main(sys.argv[1:])
