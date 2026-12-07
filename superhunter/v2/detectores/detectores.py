#!/usr/bin/env python3
"""Detectores propios de SUPERHUNTER, sobre el AST de forge (sin Slither).

Nacieron de lo que se escapó en la primera prueba ciega:
  fondos_ajenos        quema o mueve fondos de una dirección que pasa el usuario sin relacionarla con msg.sender
                       (SukukFi H-01)
  llamada_arbitraria   llamada de bajo nivel con destino y datos que pone el usuario (Megapot H-01)
  retorno_ignorado     approve/transfer/transferFrom de ERC20 sin revisar el retorno (Garden M-01)
  tabla_entradas       varias entradas llegan al mismo efecto con guardias distintas (Brix M-01)
  ajuste_en_vuelo      un ajuste del dueño cambia algo que un proceso en curso lee después (Megapot M-01/M-06/M-07/M-08,
                       Morpheus M-03, Merkl M-03)
  ajuste_trabable      un ajuste del dueño revierte según un valor que los usuarios pueden mover (Megapot M-03)

Uso: detectores.py <proyecto> [--alcance scope.txt] [--sin-compilar]
Escribe <proyecto>/superhunter/detectores.json y detectores.md. Son pistas para revisar, no hallazgos confirmados.
"""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import solast  # noqa: E402
from solast import caminar  # noqa: E402

SUMIDEROS_FONDOS = re.compile(r"^_?(burn|burnFrom|transferFrom|safeTransferFrom|_transfer|_update|withdraw|redeem|"
                              r"_withdraw|_redeem|_burnShares|_spend|debit|_debit|seize|slash)$", re.I)
NOMBRES_DUENO = re.compile(r"^_?(owner|from|account|holder|user|src|sender|payer|depositor|controller)$", re.I)
ADMIN_NOMBRE = re.compile(r"^_?(owner|admin\w*|gov\w*|guardian|\w*manager|operator|keeper|timelock|dao|multisig|"
                          r"authority|pendingOwner|curator|pauser|minter|executor)$", re.I)
ADMIN_MOD = re.compile(r"only|auth|role|admin|owner|gov|manager|guardian|operator|keeper|whenNotPaused_?admin", re.I)
PROCESO = re.compile(r"round|epoch|draw|period|batch|request|pending|queue|cycle|campaign|auction|cooldown|"
                     r"sequence|settle|ticket|position|lock|vesting|stream|order|withdrawal|claim", re.I)
GUARDIA = re.compile(r"restrict|blacklist|whitelist|allowlist|denylist|blocked|frozen|sanction|kyc|role|pause|deny|ban|limit|cap", re.I)
EFECTO = re.compile(r"^_?(mint|burn|deposit|stake|unstake|cooldown|withdraw|redeem|lock|bridge|borrow|"
                    r"repay|liquidate|claim|swap)", re.I)
INTERFACES_GENERICAS = {"IERC20", "IERC20Metadata", "IERC721", "IERC1155", "ERC20", "IWETH", "IERC20Permit"}


def caminar_sin_eventos(n):
    """Como caminar(), pero sin entrar a emit ni revert: un evento con msg.sender no es un control de acceso."""
    pila = [n]
    while pila:
        x = pila.pop()
        if isinstance(x, dict):
            if x.get("nodeType") in ("EmitStatement", "RevertStatement"):
                continue
            yield x
            pila.extend(v for v in x.values() if isinstance(v, (dict, list)))
        elif isinstance(x, list):
            pila.extend(x)


def es_sender(e):
    for n in caminar(e):
        if n.get("nodeType") == "MemberAccess" and n.get("memberName") == "sender" and \
                n.get("expression", {}).get("name") == "msg":
            return True
        if n.get("nodeType") == "FunctionCall" and (n.get("expression", {}).get("name") == "_msgSender"):
            return True
    return False


def refs(e):
    return {n.get("referencedDeclaration") for n in caminar(e) if n.get("nodeType") == "Identifier"}


def args_de(llamada):
    return llamada.get("arguments", []) or []


def nombre_llamada(llamada):
    ex = llamada.get("expression", {})
    if ex.get("nodeType") == "FunctionCallOptions":
        ex = ex.get("expression", {})
    return ex.get("name") or ex.get("memberName") or ""


class Detector:
    def __init__(self, ix):
        self.ix = ix
        self.out = []

    def reportar(self, det, cid, fid, nodo, detalle, prioridad="media"):
        self.out.append({"detector": det, "prioridad": prioridad, "contrato": self.ix.nombre(cid),
                         "funcion": self.ix.firma(self.ix.funcs[fid]) if fid in self.ix.funcs else "?",
                         "donde": self.ix.donde(nodo) if nodo else "?", "detalle": detalle})

    # ---- recorrido interprocedural con alias de parámetros ----
    def _recorrer(self, fid, cid, alias, sender_alias, visita, prof=0, vistos=None):
        """alias: ids de declaraciones que representan la dirección sospechosa; sender_alias: las que valen msg.sender."""
        vistos = vistos if vistos is not None else set()
        clave = (fid, frozenset(alias), frozenset(sender_alias))
        if clave in vistos or prof > 6 or fid not in self.ix.funcs:
            return
        vistos.add(clave)
        d = self.ix.directo(fid, cid)
        fn = self.ix.funcs[fid]
        # variables locales que copian un alias
        for n in caminar(fn.get("body") or {}):
            if n.get("nodeType") == "VariableDeclarationStatement" and n.get("initialValue"):
                iv = n["initialValue"]
                for dec in n.get("declarations", []) or []:
                    if not dec:
                        continue
                    if refs(iv) & alias and len(n.get("declarations", [])) == 1:
                        alias = alias | {dec["id"]}
                    if es_sender(iv) or (refs(iv) & sender_alias):
                        sender_alias = sender_alias | {dec["id"]}
        visita(fid, cid, d, alias, sender_alias)
        for ll in d["nodos_llamada"]:
            ex = ll.get("expression", {})
            ref = ex.get("referencedDeclaration")
            if ref not in self.ix.funcs or self.ix.funcs[ref].get("nodeType") != "FunctionDefinition":
                continue
            destino = self.ix.resolver(cid, ref) if ex.get("nodeType") == "Identifier" else ref
            params = self.ix.parametros(destino)
            na, ns = set(), set()
            for i, a in enumerate(args_de(ll)):
                if i < len(params):
                    if refs(a) & alias:
                        na.add(params[i][2])
                    if es_sender(a) or refs(a) & sender_alias:
                        ns.add(params[i][2])
            ctx = self.ix.contrato_de.get(destino)
            ctx = cid if ctx in self.ix.linealizacion(cid) else ctx
            self._recorrer(destino, ctx, alias | na, sender_alias | ns, visita, prof + 1, vistos)

    def de_terceros(self, fid):
        ruta = self.ix.ruta_de.get(self.ix.contrato_de.get(fid), "")
        return ruta.startswith(("lib/", "node_modules/")) or "/lib/" in ruta and "openzeppelin" in ruta.lower()

    def es_inicializador(self, fid):
        fn = self.ix.funcs[fid]
        return (fn.get("name") or "").lower().startswith("initiali") or "initializer" in self.ix.modificadores(fid) \
            or "reinitializer" in self.ix.modificadores(fid)

    # ---- fondos_ajenos ----
    def fondos_ajenos(self):
        for cid in self.ix.contratos_concretos():
            for fid in self.ix.entradas(cid):
                if self.mod_restringe(fid) or self.de_terceros(fid):
                    continue
                for nom, tipo, pid in self.ix.parametros(fid):
                    if not tipo.startswith("address") or not NOMBRES_DUENO.match(nom or ""):
                        continue
                    hallado = {"sumidero": None, "relacion": False}

                    def visita(f, c, d, alias, salias, hallado=hallado):
                        cuerpo = self.ix.funcs[f].get("body") or {}
                        for n in caminar_sin_eventos(cuerpo):
                            t = n.get("nodeType")
                            if t == "BinaryOperation" and n.get("operator") in ("==", "!="):
                                lados = [n.get("leftExpression"), n.get("rightExpression")]
                                if any(refs(x) & alias for x in lados) and \
                                        any(es_sender(x) or refs(x) & salias for x in lados):
                                    hallado["relacion"] = True
                            elif t == "FunctionCall":
                                a = args_de(n)
                                tiene_alias = any(refs(x) & alias for x in a)
                                tiene_sender = any(es_sender(x) or refs(x) & salias for x in a)
                                if tiene_alias and tiene_sender:
                                    hallado["relacion"] = True
                                nm = nombre_llamada(n)
                                if tiene_alias and SUMIDEROS_FONDOS.match(nm) and a and refs(a[0]) & alias:
                                    hallado["sumidero"] = hallado["sumidero"] or (n, nm)

                    self._recorrer(fid, cid, {pid}, set(), visita)
                    if hallado["sumidero"] and not hallado["relacion"]:
                        n, nm = hallado["sumidero"]
                        self.reportar("fondos_ajenos", cid, fid, n, prioridad="alta", detalle=
                                      f"`{nom}` llega a {nm}() sin compararse ni pasarse junto con msg.sender "
                                      f"(¿cualquiera puede gastar los fondos de {nom}?)")

    # ---- llamada_arbitraria ----
    def llamada_arbitraria(self):
        for cid in self.ix.contratos_concretos():
            for fid in self.ix.entradas(cid):
                pids = {p[2] for p in self.ix.parametros(fid)}
                vistos = []

                def visita(f, c, d, alias, salias, vistos=vistos):
                    for n in d["bajo_nivel"] + [x for x in d["nodos_llamada"]
                                                if nombre_llamada(x) in ("functionCall", "functionCallWithValue",
                                                                         "functionDelegateCall")]:
                        ex = n.get("expression", {})
                        if ex.get("nodeType") == "FunctionCallOptions":
                            ex = ex.get("expression", {})
                        if nombre_llamada(n) in solast.LOW_LEVEL:
                            destino, datos = ex.get("expression"), (args_de(n) or [None])[0]
                        else:
                            a = args_de(n)
                            destino = a[0] if a else ex.get("expression")
                            datos = a[1] if len(a) > 1 else None
                        if destino is not None and datos is not None and refs(destino) & alias and refs(datos) & alias:
                            vistos.append(n)

                self._recorrer(fid, cid, set(pids), set(), visita)
                if vistos and not self.mod_restringe(fid):
                    self.reportar("llamada_arbitraria", cid, fid, vistos[0], prioridad="alta", detalle=
                                  "destino y datos de la llamada salen de parámetros del usuario; revisar qué puede "
                                  "ejecutar el contrato en nombre propio (transferir NFTs, tokens, aprobaciones)")

    # ---- retorno_ignorado ----
    def retorno_ignorado(self):
        vistos = set()
        for cid in self.ix.contratos_concretos():
            for b in self.ix.linealizacion(cid):
                if not self.ix.en_alcance(b):
                    continue
                for m in self.ix.contratos[b].get("nodes", []):
                    if m.get("nodeType") != "FunctionDefinition" or m["id"] in vistos:
                        continue
                    vistos.add(m["id"])
                    for n in caminar(m.get("body") or {}):
                        if n.get("nodeType") != "ExpressionStatement":
                            continue
                        e = n.get("expression", {})
                        if e.get("nodeType") != "FunctionCall":
                            continue
                        ex = e.get("expression", {})
                        tipo = ex.get("expression", {}).get("typeDescriptions", {}).get("typeString", "")
                        if ex.get("memberName") in ("approve", "transfer", "transferFrom") and tipo.startswith("contract"):
                            self.reportar("retorno_ignorado", b, m["id"], e, prioridad="alta", detalle=
                                          f"{ex['memberName']}() sin revisar el retorno; con USDT y tokens que no "
                                          f"devuelven bool, falla en silencio o revierte (usar SafeERC20/forceApprove)")

    # ---- datos por entrada ----
    def _perfil(self, cid, fid, prof=0):
        if not hasattr(self, "_perfiles"):
            self._perfiles = {}
        if (cid, fid) in self._perfiles:
            return self._perfiles[(cid, fid)]
        self._perfiles[(cid, fid)] = (self.ix.transitivo(fid, cid), set(), set())  # corta ciclos
        t = self.ix.transitivo(fid, cid)
        nombres = {self.ix.nombre(f) for f in t["funciones"]}
        guardias = set(self.ix.modificadores(fid))
        guardias |= {n for n in nombres if re.match(r"^_?(check|require|validate|only|ensure|assert|verify)", n or "", re.I)}
        guardias |= {self.ix.nombre(v) for v in t["lee"] if GUARDIA.search(self.ix.nombre(v) or "")}
        guardias |= {(x.get("expression", {}).get("memberName") or "") for x in t["externas"]
                     if GUARDIA.search(x.get("expression", {}).get("memberName") or "")}
        yo = "self:" + self.ix.nombre(cid)
        efectos = {(n.lstrip("_").lower(), yo) for n in nombres if EFECTO.match(n or "")}
        for x in t["externas"]:
            mn = x.get("expression", {}).get("memberName") or ""
            if not EFECTO.match(mn):
                continue
            tipo = x.get("expression", {}).get("expression", {}).get("typeDescriptions", {}).get("typeString", "")
            nombre_tipo = tipo.replace("contract ", "").strip()
            impl = [] if nombre_tipo in INTERFACES_GENERICAS else self.implementadores(nombre_tipo)
            for i in impl or ["ext:" + nombre_tipo]:
                efectos.add((mn.lstrip("_").lower(), i))
            # seguir la llamada dentro del contrato del protocolo: hereda sus efectos y sus guardias
            if prof < 2:
                for i in impl:
                    c2 = next((c for c in self.ix.contratos_concretos() if "self:" + self.ix.nombre(c) == i), None)
                    for f2 in (self.ix.entradas(c2) if c2 else []):
                        if self.ix.funcs[f2].get("name") == mn:
                            _, g2, e2 = self._perfil(c2, f2, prof + 1)
                            efectos |= e2
                            guardias |= g2
        self._perfiles[(cid, fid)] = (t, guardias, efectos)
        return t, guardias, efectos

    def implementadores(self, nombre_tipo):
        if not hasattr(self, "_impl"):
            self._impl = {}
        if nombre_tipo not in self._impl:
            ids = {i for i, c in self.ix.contratos.items() if c.get("name") == nombre_tipo}
            self._impl[nombre_tipo] = sorted({"self:" + self.ix.nombre(c) for c in self.ix.contratos_concretos()
                                              if ids & set(self.ix.linealizacion(c))})
        return self._impl[nombre_tipo]

    def mod_admin(self, fid):
        """True si algún modificador es de dueño o rol (no cuenta 'onlyJackpot'-style: lo llama otro contrato del protocolo)."""
        for m in self.ix.funcs[fid].get("modifiers", []):
            nom = m.get("modifierName", {}).get("name", "")
            ref = m.get("modifierName", {}).get("referencedDeclaration")
            if re.match(r"^only(Owner|Role|Admin|Gov|Governance|Governor|Guardian|Manager|Operator|Keeper|Timelock|"
                        r"Authorized|Auth|Pauser|Minter|Curator|Executor|DAO|Multisig)", nom, re.I) or nom in ("auth", "requiresAuth"):
                return True
            cuerpo = self.ix.funcs.get(ref, {}).get("body") or {}
            for n in caminar(cuerpo):
                if n.get("nodeType") == "FunctionCall" and re.match(r"^_?(checkOwner|checkRole|hasRole|_authorize|isAdmin|isOwner)",
                                                                    nombre_llamada(n)):
                    return True
                if n.get("nodeType") == "BinaryOperation" and n.get("operator") in ("==", "!="):
                    lados = [n.get("leftExpression"), n.get("rightExpression")]
                    if any(es_sender(x) for x in lados):
                        nombres = [str(k.get("name") or k.get("memberName") or "") for x in lados for k in caminar(x)]
                        if any(ADMIN_NOMBRE.match(x) for x in nombres):
                            return True
        return False

    def mod_restringe(self, fid):
        """True si algún modificador limita quién llama (dueño, rol u otro contrato del protocolo)."""
        for m in self.ix.funcs[fid].get("modifiers", []):
            nom = m.get("modifierName", {}).get("name", "")
            if re.match(r"^only|^auth$|^requiresAuth$", nom, re.I):
                return True
            cuerpo = self.ix.funcs.get(m.get("modifierName", {}).get("referencedDeclaration"), {}).get("body") or {}
            if any(es_sender(x) for x in caminar(cuerpo) if x.get("nodeType") in ("BinaryOperation", "FunctionCall")):
                return True
        return False

    def es_admin(self, cid, fid):
        if self.mod_admin(fid):
            return True
        fn = self.ix.funcs[fid]
        for n in caminar(fn.get("body") or {}):
            if n.get("nodeType") == "BinaryOperation" and n.get("operator") in ("==", "!="):
                lados = [n.get("leftExpression"), n.get("rightExpression")]
                params = {p[2] for p in self.ix.parametros(fid)}
                otro = [x for x in lados if not es_sender(x)]
                if any(es_sender(x) for x in lados) and otro and not (refs(otro[0]) & params):
                    nombres = [str(m.get("name") or m.get("memberName") or "") for m in caminar(otro[0])]
                    if any(ADMIN_NOMBRE.match(x) for x in nombres):
                        return True
            if n.get("nodeType") == "FunctionCall" and re.match(r"^_?(checkOwner|checkRole|onlyOwner|_authorize)",
                                                                nombre_llamada(n)):
                return True
        return False

    # ---- tabla_entradas ----
    def tabla_entradas(self):
        fuerte = re.compile(r"restrict|blacklist|blackList|whitelist|sanction|kyc|frozen|blocked|ban|role", re.I)
        por_efecto = defaultdict(list)
        for cid in self.ix.contratos_concretos():
            for fid in self.ix.entradas(cid):
                if self.es_admin(cid, fid):
                    continue
                _, g, efs = self._perfil(cid, fid)
                for e in efs:
                    por_efecto[e].append((cid, fid, g))
        for (efecto, destino), filas in por_efecto.items():
            if len(filas) < 2:
                continue
            relevantes = {g for g in set().union(*[g for _, _, g in filas]) if GUARDIA.search(g)}
            grupos = defaultdict(list)
            for cid, fid, g in filas:
                faltan = tuple(sorted(relevantes - g))
                if faltan and len(faltan) < len(relevantes) + 1:
                    grupos[faltan].append((cid, fid))
            for faltan, quienes in grupos.items():
                con = [f"{self.ix.nombre(c)}.{self.ix.nombre(f)}" for c, f, gg in filas if set(faltan) & gg][:3]
                if not con:
                    continue
                prio = "alta" if any(fuerte.search(x) for x in faltan) else "baja"
                cid, fid = quienes[0]
                sin = ", ".join(f"{self.ix.nombre(c)}.{self.ix.nombre(f)}" for c, f in quienes[:4])
                self.reportar("tabla_entradas", cid, fid, self.ix.funcs[fid], prioridad=prio,
                              detalle=f"'{efecto}' en {destino.split(':', 1)[1]}: {sin} llegan sin {', '.join(faltan)}, que sí revisan {', '.join(con)}")

    # ---- ajuste_en_vuelo y ajuste_trabable ----
    def ajustes(self):
        for cid in self.ix.contratos_concretos():
            entradas = self.ix.entradas(cid)
            admin = [f for f in entradas if self.es_admin(cid, f) and not self.de_terceros(f) and not self.es_inicializador(f)]
            setters = [f for f in entradas if f not in admin and not self.de_terceros(f) and
                       re.match(r"^(set|update|configure|change)", self.ix.funcs[f].get("name") or "", re.I)]
            usuario = [f for f in entradas if f not in admin and f not in setters and not self.es_admin(cid, f)]
            perfiles = {f: self.ix.transitivo(f, cid) for f in entradas}
            escrito_por_usuario = set().union(*[perfiles[f]["escribe"] for f in usuario]) if usuario else set()
            config = set().union(*[perfiles[f]["escribe"] for f in admin + setters]) - escrito_por_usuario if (admin or setters) else set()
            for a in admin + setters:
                w = perfiles[a]["escribe"]
                if not w:
                    continue
                afectados = []
                for u in usuario:
                    pu = perfiles[u]
                    comunes = w & pu["lee"] & config
                    if not comunes:
                        continue
                    proceso = {v for v in (pu["lee"] | pu["escribe"]) if PROCESO.search(self.ix.nombre(v) or "")}
                    if proceso:
                        afectados.append((u, comunes, proceso))
                if afectados:
                    vs = sorted({self.ix.nombre(v) for _, c, _ in afectados for v in c})
                    us = sorted({self.ix.nombre(u) for u, _, _ in afectados})[:6]
                    self.reportar("ajuste_en_vuelo", cid, a, self.ix.funcs[a], prioridad="media", detalle=
                                  f"cambia {', '.join(vs)}, que leen {', '.join(us)} mientras hay procesos abiertos; "
                                  f"¿qué pasa si se cambia a la mitad?")
                # condiciones que dependen de estado que mueven los usuarios
                for f in self.ix.alcanzables(a, cid):
                    cuerpo = self.ix.funcs[f].get("body") or {}
                    for n in caminar(cuerpo):
                        cond = None
                        if n.get("nodeType") == "FunctionCall" and nombre_llamada(n) == "require":
                            cond = (args_de(n) or [None])[0]
                        elif n.get("nodeType") == "IfStatement":
                            cuerpo_if = n.get("trueBody", {})
                            if any(x.get("nodeType") == "RevertStatement" for x in caminar(cuerpo_if)):
                                cond = n.get("condition")
                        estado_cond = {self.ix.estado_de(r) for r in refs(cond)} - {None}
                        if cond and estado_cond & escrito_por_usuario:
                            vs = sorted({self.ix.nombre(v) for v in estado_cond & escrito_por_usuario})
                            prio = "media" if re.match(r"^(set|update|configure|change)",
                                                       self.ix.funcs[a].get("name") or "", re.I) else "baja"
                            self.reportar("ajuste_trabable", cid, a, n, prioridad=prio, detalle=
                                          f"el ajuste revierte según {', '.join(vs)}, que los usuarios pueden mover; "
                                          f"¿alguien puede bloquear este ajuste depositando o actuando antes?")
                            break

    def correr(self):
        for d in (self.fondos_ajenos, self.llamada_arbitraria, self.retorno_ignorado, self.tabla_entradas, self.ajustes):
            try:
                d()
            except Exception as e:  # un detector roto no debe tumbar a los demás
                self.out.append({"detector": d.__name__, "error": repr(e)})
        vistos, unicos = set(), []
        for h in self.out:
            k = (h.get("detector"), h.get("contrato"), h.get("funcion"), h.get("detalle"))
            if k not in vistos:
                vistos.add(k)
                unicos.append(h)
        self.out = unicos
        return self.out


def main(a):
    if not a:
        sys.exit(__doc__)
    proyecto = a[0]
    if "--sin-compilar" not in a:
        solast.compilar(proyecto)
    alc = solast.leer_alcance(proyecto, a[a.index("--alcance") + 1] if "--alcance" in a else None)
    ix = solast.Indice(proyecto, alcance=alc)
    res = Detector(ix).correr()
    sal = Path(proyecto) / "superhunter"
    sal.mkdir(exist_ok=True)
    (sal / "detectores.json").write_text(json.dumps(res, indent=1, ensure_ascii=False))
    md = ["# Pistas de los detectores propios", "", "Son pistas para revisar, no hallazgos confirmados.", ""]
    for det in ("fondos_ajenos", "llamada_arbitraria", "retorno_ignorado", "tabla_entradas", "ajuste_en_vuelo",
                "ajuste_trabable"):
        hs = [h for h in res if h.get("detector") == det]
        if hs:
            md.append(f"## {det} ({len(hs)})")
            md += [f"- [{h.get('prioridad')}] {h.get('contrato')}.{h.get('funcion')} — {h.get('detalle', h.get('error'))} "
                   f"[{h.get('donde')}]" for h in hs if h.get("prioridad") != "baja"]
            bajas = sum(1 for h in hs if h.get("prioridad") == "baja")
            if bajas:
                md.append(f"- {bajas} pistas de prioridad baja (ver detectores.json)")
            md.append("")
    (sal / "detectores.md").write_text("\n".join(md))
    cuenta = defaultdict(int)
    for h in res:
        cuenta[h.get("detector")] += 1
    print(dict(cuenta))


if __name__ == "__main__":
    main(sys.argv[1:])
