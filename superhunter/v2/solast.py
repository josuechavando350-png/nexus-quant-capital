"""Índice del AST de Solidity a partir de la salida de `forge build --ast`.

Lo usan el mapa de cobertura (cobertura/mapa.py) y los detectores propios (detectores/detectores.py).
No depende de Slither: funciona con la versión de Forge que traiga el concurso.
"""
import glob
import json
import os
import re
import subprocess
from pathlib import Path

LOW_LEVEL = {"call", "delegatecall", "staticcall"}
SALIDAS = {"transfer", "send"}


def compilar(proyecto, extra=None):
    """Compila solo código fuente (sin tests ni scripts) y deja el AST en out/."""
    cmd = ["forge", "build", "--ast", "--skip", "test", "--skip", "script"] + (extra or [])
    r = subprocess.run(cmd, cwd=proyecto, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("forge build falló:\n" + (r.stderr or r.stdout)[-3000:])


def leer_alcance(proyecto, archivo=None):
    """Lee scope.txt (formato de Code4rena) o una lista dada. Devuelve rutas relativas normalizadas."""
    p = Path(proyecto) / (archivo or "scope.txt")
    if not p.exists() and not archivo:
        p = Path(proyecto).resolve().parent / "scope.txt"  # p. ej. evm/ dentro del repo del concurso
    if not p.exists():
        return None
    out = set()
    for linea in p.read_text().splitlines():
        linea = linea.strip()
        if linea and not linea.startswith("#") and linea.endswith(".sol"):
            out.add(os.path.normpath(linea.lstrip("./")))
    return out


def _walk(n, f):
    if isinstance(n, dict):
        f(n)
        for v in n.values():
            if isinstance(v, (dict, list)):
                _walk(v, f)
    elif isinstance(n, list):
        for v in n:
            _walk(v, f)


def caminar(n):
    pila = [n]
    while pila:
        x = pila.pop()
        if isinstance(x, dict):
            yield x
            pila.extend(v for v in x.values() if isinstance(v, (dict, list)))
        elif isinstance(x, list):
            pila.extend(x)


def carpeta_salida(proyecto):
    """La carpeta de artefactos de forge: `out` por defecto, o la que diga foundry.toml (p. ej. artifacts-forge)."""
    toml = Path(proyecto) / "foundry.toml"
    if toml.exists():
        m = re.search(r'^\s*out\s*=\s*["\']([^"\']+)["\']', toml.read_text(errors="ignore"), re.M)
        if m and (Path(proyecto) / m.group(1)).is_dir():
            return m.group(1)
    for cand in ("out", "artifacts-forge", "forge-out"):
        if (Path(proyecto) / cand).is_dir():
            return cand
    return "out"


class Indice:
    def __init__(self, proyecto, out_dir=None, alcance=None):
        self.proyecto = Path(proyecto)
        self.unidades = {}
        out_dir = out_dir or carpeta_salida(proyecto)
        for f in glob.glob(str(self.proyecto / out_dir / "**" / "*.json"), recursive=True):
            try:
                d = json.load(open(f))
            except Exception:
                continue
            a = d.get("ast") if isinstance(d, dict) else None
            if a and a.get("nodeType") == "SourceUnit":
                self.unidades.setdefault(a["absolutePath"], a)
        self.alcance = alcance
        self.nodos = {}
        for u in self.unidades.values():
            for n in caminar(u):
                if "id" in n:
                    self.nodos[n["id"]] = n
        self.contratos = {}
        self.ruta_de = {}
        for ruta, u in self.unidades.items():
            for n in u.get("nodes", []):
                if n.get("nodeType") == "ContractDefinition":
                    self.contratos[n["id"]] = n
                    self.ruta_de[n["id"]] = ruta
        self.funcs = {}
        self.contrato_de = {}
        self.vars_estado = {}
        for cid, c in self.contratos.items():
            for n in c.get("nodes", []):
                if n.get("nodeType") in ("FunctionDefinition", "ModifierDefinition"):
                    self.funcs[n["id"]] = n
                    self.contrato_de[n["id"]] = cid
                elif n.get("nodeType") == "VariableDeclaration" and n.get("stateVariable"):
                    self.vars_estado[n["id"]] = n
                    self.contrato_de[n["id"]] = cid
        self._cache = {}
        self.punteros = {}  # id de variable local `storage` -> id de la variable de estado (o pseudo-variable) a la que apunta
        self._pseudo = {}

    def estado_de(self, ref):
        """Si ref es una variable de estado o un puntero local a una, devuelve el id de esa variable."""
        if ref in self.vars_estado:
            return ref
        return self.punteros.get(ref)

    def _registrar_punteros(self, fn):
        for n in caminar(fn.get("body") or {}):
            if n.get("nodeType") != "VariableDeclarationStatement" or not n.get("initialValue"):
                continue
            decs = [d for d in n.get("declarations", []) if d]
            if len(decs) != 1 or decs[0].get("storageLocation") != "storage":
                continue
            iv = n["initialValue"]
            b = self._base_ident(iv)
            if b and self.estado_de(b.get("referencedDeclaration")) is not None:
                self.punteros[decs[0]["id"]] = self.estado_de(b["referencedDeclaration"])
            elif iv.get("nodeType") == "FunctionCall":
                ref = iv.get("expression", {}).get("referencedDeclaration")
                nom = iv.get("expression", {}).get("name") or iv.get("expression", {}).get("memberName") or "almacen"
                if ref is not None:
                    pid = -abs(ref)
                    if pid not in self.vars_estado:
                        self.vars_estado[pid] = {"name": nom + "()", "id": pid, "pseudo": True}
                        self.contrato_de[pid] = self.contrato_de.get(ref)
                    self.punteros[decs[0]["id"]] = pid

    # ---------- alcance ----------
    def en_alcance(self, cid):
        ruta = os.path.normpath(self.ruta_de.get(cid, ""))
        if self.alcance is None:
            return not ruta.startswith(("lib/", "node_modules/", "test/", "tests/", "script/"))
        # el scope.txt puede estar un nivel arriba (p. ej. "evm/src/X.sol" contra "src/X.sol")
        return any(ruta == a or a.endswith("/" + ruta) or ruta.endswith("/" + a) for a in self.alcance)

    def contratos_concretos(self, con_abstractos=False):
        """Contratos del alcance. Con con_abstractos, también los abstractos del alcance que ningún contrato
        concreto del alcance hereda (si no, sus funciones no aparecerían en ningún lado)."""
        concretos = [cid for cid, c in self.contratos.items()
                     if c.get("contractKind") == "contract" and not c.get("abstract") and self.en_alcance(cid)]
        yield from concretos
        if con_abstractos:
            heredados = {b for c in concretos for b in self.linealizacion(c)}
            for cid, c in self.contratos.items():
                if c.get("contractKind") == "contract" and c.get("abstract") and self.en_alcance(cid) \
                        and cid not in heredados:
                    yield cid

    # ---------- funciones visibles y resolución ----------
    @staticmethod
    def firma(fn):
        tipos = [p.get("typeDescriptions", {}).get("typeString", "") for p in fn.get("parameters", {}).get("parameters", [])]
        return f"{fn.get('name') or fn.get('kind')}({','.join(tipos)})"

    def linealizacion(self, cid):
        return [b for b in self.contratos[cid].get("linearizedBaseContracts", [cid]) if b in self.contratos]

    def resolver(self, cid, fid):
        """Implementación más derivada de fid dentro del contrato cid (por nombre y número de parámetros)."""
        fn = self.funcs.get(fid)
        if fn is None or fn.get("nodeType") != "FunctionDefinition":
            return fid
        nom, n = fn.get("name"), len(fn.get("parameters", {}).get("parameters", []))
        for b in self.linealizacion(cid):
            for m in self.contratos[b].get("nodes", []):
                if (m.get("nodeType") == "FunctionDefinition" and m.get("name") == nom and m.get("implemented")
                        and len(m.get("parameters", {}).get("parameters", [])) == n):
                    return m["id"]
        return fid

    def entradas(self, cid, con_vistas=False):
        """Funciones externas o públicas que cambian estado (incluye heredadas), ya resueltas.
        Con con_vistas también las view (útil cuando la superficie es validación de firmas)."""
        vistas, out = set(), []
        for b in self.linealizacion(cid):
            for m in self.contratos[b].get("nodes", []):
                if m.get("nodeType") != "FunctionDefinition" or not m.get("implemented"):
                    continue
                if m.get("kind") not in ("function", "fallback", "receive"):
                    continue
                if m.get("visibility") not in ("external", "public"):
                    continue
                if m.get("stateMutability") in ("view", "pure") and not con_vistas:
                    continue
                s = self.firma(m)
                if s in vistas:
                    continue
                vistas.add(s)
                out.append(m["id"])
        return out

    def modificadores(self, fid):
        fn = self.funcs[fid]
        return [m.get("modifierName", {}).get("name", "") for m in fn.get("modifiers", [])
                if m.get("modifierName", {}).get("name")]

    def parametros(self, fid):
        return [(p.get("name", ""), p.get("typeDescriptions", {}).get("typeString", ""), p["id"])
                for p in self.funcs[fid].get("parameters", {}).get("parameters", [])]

    # ---------- llamadas, lecturas y escrituras ----------
    def _base_ident(self, e):
        while isinstance(e, dict):
            t = e.get("nodeType")
            if t == "Identifier":
                return e
            if t == "IndexAccess":
                e = e.get("baseExpression")
            elif t == "MemberAccess":
                e = e.get("expression")
            elif t == "TupleExpression":
                comps = [c for c in e.get("components", []) if c]
                if len(comps) != 1:
                    return None
                e = comps[0]
            else:
                return None
        return None

    def directo(self, fid, cid):
        """Lo que hace una función sin seguir llamadas: escrituras, lecturas, llamadas internas y externas."""
        clave = (fid, cid)
        if clave in self._cache:
            return self._cache[clave]
        fn = self.funcs[fid]
        r = {"escribe": set(), "lee": set(), "internas": set(), "externas": [], "bajo_nivel": [],
             "usa_sender": False, "nodos_llamada": []}
        self._registrar_punteros(fn)
        raices = [fn.get("body")]
        for m in fn.get("modifiers", []):
            ref = m.get("modifierName", {}).get("referencedDeclaration")
            if ref in self.funcs:
                raices.append(self.funcs[ref].get("body"))
        lhs = set()
        for raiz in raices:
            if not raiz:
                continue
            for n in caminar(raiz):
                t = n.get("nodeType")
                if t == "Assignment":
                    b = self._base_ident(n.get("leftHandSide"))
                    v = self.estado_de(b.get("referencedDeclaration")) if b else None
                    if v is not None:
                        r["escribe"].add(v)
                        lhs.add(id(b))
                elif t == "UnaryOperation" and n.get("operator") in ("++", "--", "delete"):
                    b = self._base_ident(n.get("subExpression"))
                    v = self.estado_de(b.get("referencedDeclaration")) if b else None
                    if v is not None:
                        r["escribe"].add(v)
                elif t == "Identifier":
                    v = self.estado_de(n.get("referencedDeclaration"))
                    if v is not None:
                        r["lee"].add(v)
                elif t == "MemberAccess" and n.get("memberName") == "sender" and \
                        n.get("expression", {}).get("name") == "msg":
                    r["usa_sender"] = True
                elif t == "FunctionCall":
                    r["nodos_llamada"].append(n)
                    ex = n.get("expression", {})
                    if ex.get("nodeType") == "FunctionCallOptions":
                        ex = ex.get("expression", {})
                    ref = ex.get("referencedDeclaration")
                    nombre = ex.get("name") or ex.get("memberName") or ""
                    if nombre == "_msgSender":
                        r["usa_sender"] = True
                    if ex.get("nodeType") == "Identifier" and ref in self.funcs:
                        r["internas"].add(self.resolver(cid, ref))
                    elif ex.get("nodeType") == "MemberAccess":
                        base = ex.get("expression", {})
                        tipo = base.get("typeDescriptions", {}).get("typeString", "")
                        if ex.get("memberName") in LOW_LEVEL and tipo.startswith("address"):
                            r["bajo_nivel"].append(n)
                        elif base.get("name") in ("super", "this") or (ref in self.funcs and
                                                                        self.funcs[ref].get("visibility") in ("internal", "private")):
                            if ref in self.funcs:
                                r["internas"].add(self.resolver(cid, ref) if base.get("name") != "super" else ref)
                        elif tipo.startswith("contract ") or tipo.startswith("address"):
                            r["externas"].append(n)
                        elif ref in self.funcs:
                            r["internas"].add(ref)  # librerías
        self._cache[clave] = r
        return r

    def alcanzables(self, fid, cid):
        vistos, pila = set(), [fid]
        while pila:
            f = pila.pop()
            if f in vistos or f not in self.funcs:
                continue
            vistos.add(f)
            ctx = self.contrato_de.get(f)
            ctx = cid if (ctx in self.linealizacion(cid)) else ctx
            pila.extend(self.directo(f, ctx)["internas"])
        return vistos

    def transitivo(self, fid, cid):
        r = {"escribe": set(), "lee": set(), "externas": [], "bajo_nivel": [], "usa_sender": False, "funciones": set()}
        for f in self.alcanzables(fid, cid):
            ctx = self.contrato_de.get(f)
            ctx = cid if (ctx in self.linealizacion(cid)) else ctx
            d = self.directo(f, ctx)
            r["escribe"] |= d["escribe"]
            r["lee"] |= d["lee"]
            r["externas"] += d["externas"]
            r["bajo_nivel"] += d["bajo_nivel"]
            r["usa_sender"] |= d["usa_sender"]
            r["funciones"].add(f)
        return r

    # ---------- utilidades de reporte ----------
    def nombre(self, x):
        n = self.funcs.get(x) or self.vars_estado.get(x) or self.contratos.get(x) or {}
        return n.get("name") or n.get("kind") or "?"

    def donde(self, nodo):
        """archivo:línea aproximada de un nodo (usa el campo src)."""
        src = nodo.get("src", "0:0:0").split(":")
        off, uid = int(src[0]), src[2]
        for ruta, u in self.unidades.items():
            if u.get("src", "").endswith(":" + uid):
                try:
                    lineas = (self.proyecto / ruta).read_bytes()[:off].count(b"\n") + 1
                    return f"{ruta}:{lineas}"
                except OSError:
                    return ruta
        return "?"

    def texto(self, nodo):
        src = nodo.get("src", "0:0:0").split(":")
        off, ln, uid = int(src[0]), int(src[1]), src[2]
        for ruta, u in self.unidades.items():
            if u.get("src", "").endswith(":" + uid):
                try:
                    return (self.proyecto / ruta).read_bytes()[off:off + ln].decode(errors="replace")
                except OSError:
                    return ""
        return ""


SENDER_RE = re.compile(r"\b(msg\.sender|_msgSender\(\))")
