#!/usr/bin/env python3
"""Genera un handler de invariantes para un contrato, a partir de su ABI y del AST.

  gen_handler.py <proyecto> <Contrato> [--salida test/nexus] [--monto-max 1e24] [--sin-dueno]

Por cada función que cambia estado crea una acción h_<nombre>(semillas...) que:
  - la llama como el DUEÑO si es de dueño o rol, o como usuario/saboteador/atacante si es pública;
  - arma los argumentos con sesgo a los bordes (0, 1, máximo, máximo-1) y direcciones que incluyen al TESTIGO;
  - nunca deja que una reversión tumbe la corrida.
Las funciones con structs o arreglos quedan anotadas para hacerlas a mano. Las que solo puede llamar otro
contrato del protocolo (onlyVault, onlyJackpot...) se omiten.
"""
import json
import re
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI.parent / "detectores"))
import solast  # noqa: E402
import detectores  # noqa: E402


def arg_solidity(tipo, k, monto_max):
    s = f"s[{k}]"
    m = re.fullmatch(r"uint(\d*)", tipo)
    if m:
        bits = int(m.group(1) or 256)
        if bits < 80:
            return f"uint{bits}(_borde({s}, 0, type(uint{bits}).max))"
        return f"uint{bits}(_monto({s}, MONTO_MAX < type(uint{bits}).max ? MONTO_MAX : type(uint{bits}).max))"
    m = re.fullmatch(r"int(\d*)", tipo)
    if m:
        bits = int(m.group(1) or 256)
        if bits >= 128:
            return f"int{bits}(int256(_borde({s}, 0, 2 * MONTO_MAX)) - int256(MONTO_MAX))"
        return f"int{bits}(int256(_borde({s}, 0, uint256(uint{bits}(type(int{bits}).max)) * 2)) - int256(type(int{bits}).max))"
    if tipo == "address":
        return f"_direccion({s})"
    if tipo == "bool":
        return f"({s} % 2 == 0)"
    m = re.fullmatch(r"bytes(\d+)", tipo)
    if m:
        return f"bytes{m.group(1)}(bytes32({s}))"
    if tipo in ("bytes", "string"):
        return f'{tipo}("")'
    return None


def generar(proyecto, contrato, salida="test/nexus", monto_max="1e24", sin_dueno=False):
    proyecto = Path(proyecto)
    arts = list(proyecto.glob(f"out/**/{contrato}.json"))
    if not arts:
        sys.exit(f"no encontré out/**/{contrato}.json; compila primero (forge build --ast)")
    abi = json.loads(arts[0].read_text())["abi"]
    ix = solast.Indice(proyecto, alcance=None)
    det = detectores.Detector(ix)
    cid = next((c for c, n in ix.contratos.items() if n.get("name") == contrato and
                n.get("contractKind") == "contract"), None)
    admin, restringidas = set(), set()
    if cid is not None:
        for fid in ix.entradas(cid):
            firma = ix.firma(ix.funcs[fid]).replace("contract ", "").replace("struct ", "").replace("enum ", "")
            nombre = ix.funcs[fid].get("name")
            if det.es_admin(cid, fid):
                admin.add(nombre)
            elif det.mod_restringe(fid):
                restringidas.add(nombre)
    acciones, manuales, omitidas = [], [], []
    cuenta = {}
    for item in abi:
        if item.get("type") != "function" or item.get("stateMutability") in ("view", "pure"):
            continue
        nombre = item["name"]
        tipos = [i["type"] for i in item.get("inputs", [])]
        firma = f"{nombre}({','.join(tipos)})"
        if (nombre in restringidas and nombre not in admin) or (sin_dueno and nombre in admin):
            omitidas.append(firma)
            continue
        args = [arg_solidity(t, k, monto_max) for k, t in enumerate(tipos)]
        if any(a is None for a in args):
            manuales.append(firma)
            continue
        cuenta[nombre] = cuenta.get(nombre, 0) + 1
        sufijo = "" if cuenta[nombre] == 1 else str(cuenta[nombre])
        quien = "DUENO" if nombre in admin else "_actor(sActor)"
        n = max(len(tipos), 1)
        cuerpo = [f"        address quien = {quien};"]
        for k, (t, a) in enumerate(zip(tipos, args)):
            mem = " memory" if t in ("bytes", "string") else ""
            cuerpo.append(f"        {t}{mem} a{k} = {a};")
        lista = ", ".join(f"a{k}" for k in range(len(tipos)))
        datos = f'abi.encodeWithSignature("{firma}"' + (f", {lista})" if lista else ")")
        if item.get("stateMutability") == "payable":
            cuerpo.append("        uint256 valor = _borde(sActor >> 8, 0, 100 ether);")
            cuerpo.append("        vm.deal(quien, quien.balance + valor);")
            cuerpo.append("        vm.prank(quien);")
            cuerpo.append(f"        (bool ok,) = objetivo.call{{value: valor}}({datos});")
        else:
            cuerpo.append(f"        bool ok = _como(quien, objetivo, {datos});")
        cuerpo.append(f'        if (ok) exitos["{firma}"]++;')
        acciones.append(
            f"    /// {'dueño' if nombre in admin else 'público'}: {firma}\n"
            f"    function h_{nombre}{sufijo}(uint256 sActor, uint256[{n}] calldata s) external fijado {{\n"
            + "\n".join(cuerpo) + "\n    }\n")
    nombre_handler = f"Handler{contrato}"
    sol = f"""// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {{NexusBase}} from "./NexusBase.sol";

contract {nombre_handler} is NexusBase {{
    address public objetivo;
    uint256 internal constant MONTO_MAX = {monto_max.replace('e', ' * 10 ** ') if 'e' in monto_max else monto_max};
    mapping(string => uint256) public exitos;

    constructor(address _objetivo, address dueno, uint256 nUsuarios) {{
        objetivo = _objetivo;
        _iniciarActores(dueno, nUsuarios);
        _agregarDireccion(_objetivo);
    }}

    /// El harness registra montos que importan (depósito del testigo, topes, saldos iniciales).
    function agregarMonto(uint256 m) external {{
        _agregarMonto(m);
    }}

    /// El tiempo avanza; con sesgo a la frontera que devuelva frontera() (sobrescríbela en el harness si aplica).
    function h_avanzar(uint256 s) external {{
        _avanzar(s, frontera());
    }}

    function frontera() public view virtual returns (uint256) {{
        return 0;
    }}

{chr(10).join(acciones)}
    // Hacer a mano (structs o arreglos): {', '.join(manuales) or 'ninguna'}
    // Omitidas (solo las llama otro contrato del protocolo): {', '.join(omitidas) or 'ninguna'}
}}
"""
    destino = proyecto / salida
    destino.mkdir(parents=True, exist_ok=True)
    (destino / f"{nombre_handler}.sol").write_text(sol)
    base = destino / "NexusBase.sol"
    if not base.exists():
        base.write_text((AQUI / "NexusBase.sol").read_text())
    print(f"{nombre_handler}: {len(acciones)} acciones, {len(manuales)} a mano, {len(omitidas)} omitidas -> {destino}")
    return destino / f"{nombre_handler}.sol"


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) < 2:
        sys.exit(__doc__)
    generar(a[0], a[1], a[a.index("--salida") + 1] if "--salida" in a else "test/nexus",
            a[a.index("--monto-max") + 1] if "--monto-max" in a else "1e24", sin_dueno="--sin-dueno" in a)
