// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import {Test} from "forge-std/Test.sol";

/// @notice Base para handlers de invariantes de SUPERHUNTER.
/// Actores fijos: usuarios normales, el dueño (mueve ajustes en cualquier momento), un saboteador (polvo, topes,
/// adelantos), un atacante con mucho dinero y un TESTIGO que nunca actúa: si su saldo baja, alguien gastó lo ajeno.
abstract contract NexusBase is Test {
    address internal DUENO;
    address internal constant SABOTEADOR = address(0x5AB07EAD0);
    address internal constant ATACANTE = address(0xA7AC4E7E);
    address internal constant TESTIGO = address(0x7E571C0);
    address[] internal USUARIOS;
    address[] internal DIRECCIONES; // candidatos para parámetros address (incluye al testigo y a los contratos)
    uint256[] internal MONTOS; // montos que importan en este protocolo (saldos, depósitos, topes); los agrega el harness

    // Reloj del modelo en storage: con via-ir, block.timestamp puede releerse mal después de vm.warp.
    uint256 internal relojT;
    uint256 internal relojB;

    function _iniciarActores(address dueno, uint256 nUsuarios) internal {
        DUENO = dueno;
        for (uint256 i = 0; i < nUsuarios; i++) USUARIOS.push(address(uint160(0xB0B0 + i)));
        for (uint256 i = 0; i < USUARIOS.length; i++) DIRECCIONES.push(USUARIOS[i]);
        DIRECCIONES.push(TESTIGO);
        DIRECCIONES.push(SABOTEADOR);
        DIRECCIONES.push(ATACANTE);
        relojT = block.timestamp;
        relojB = block.number;
    }

    function _agregarDireccion(address a) internal {
        DIRECCIONES.push(a);
    }

    /// Quién actúa: usuarios, saboteador o atacante. Nunca el testigo.
    function _actor(uint256 s) internal view returns (address) {
        uint256 k = s % (USUARIOS.length + 2);
        if (k < USUARIOS.length) return USUARIOS[k];
        return k == USUARIOS.length ? SABOTEADOR : ATACANTE;
    }

    function _agregarMonto(uint256 m) internal {
        MONTOS.push(m);
    }

    /// Monto con sentido: 0, 1, polvo, un monto conocido del protocolo (completo, mitad o +1), o cualquiera hasta tope.
    function _monto(uint256 s, uint256 tope) internal view returns (uint256) {
        uint256 k = s % 10;
        uint256 r = uint256(keccak256(abi.encode(s, "m")));
        if (k == 0) return 0;
        if (k == 1) return 1;
        if (k == 2) return r % 1e6;
        if (MONTOS.length > 0 && k <= 6) {
            uint256 m = MONTOS[r % MONTOS.length];
            if (k == 3) return m;
            if (k == 4) return m / 2;
            if (k == 5) return m + 1;
            return m == 0 ? 0 : r % m;
        }
        if (k == 7) return tope;
        return tope == 0 ? 0 : r % tope;
    }

    function _direccion(uint256 s) internal view returns (address) {
        return DIRECCIONES[s % DIRECCIONES.length];
    }

    /// Valor con sesgo a los bordes: 0, 1, hi-1, hi o algo dentro del rango.
    function _borde(uint256 s, uint256 lo, uint256 hi) internal pure returns (uint256) {
        if (hi <= lo) return lo;
        uint256 k = s % 8;
        if (k == 0) return lo;
        if (k == 1) return lo + 1 <= hi ? lo + 1 : hi;
        if (k == 2) return hi;
        if (k == 3) return hi - 1;
        return lo + (uint256(keccak256(abi.encode(s))) % (hi - lo + 1));
    }

    /// Avanza el reloj; a veces cae exacto en una frontera (fin de época, de sorteo, de cooldown) o un segundo antes/después.
    function _avanzar(uint256 s, uint256 frontera) internal {
        uint256 k = s % 5;
        uint256 nuevo;
        if (frontera > relojT && k == 0) nuevo = frontera;
        else if (frontera > relojT + 1 && k == 1) nuevo = frontera - 1;
        else if (frontera >= relojT && k == 2) nuevo = frontera + 1;
        else nuevo = relojT + _borde(s >> 3, 1, 30 days);
        relojT = nuevo;
        relojB += 1 + (s % 50);
        vm.warp(relojT);
        vm.roll(relojB);
    }

    /// Antes de cada acción: deja el reloj del bloque donde dice el modelo (el fuzzer puede moverlo por su cuenta).
    modifier fijado() {
        vm.warp(relojT);
        vm.roll(relojB);
        _;
    }

    /// Llama sin que una reversión tumbe la corrida; devuelve si funcionó.
    function _como(address quien, address destino, bytes memory datos) internal returns (bool ok) {
        vm.prank(quien);
        (ok,) = destino.call(datos);
    }

    /// Prueba una llamada sin dejar rastro (para reglas de "siempre se puede").
    /// Para reglas de "siempre se puede" desde la suite de invariantes.
    function sePuede(address quien, address destino, bytes calldata datos) external returns (bool) {
        return _sePuede(quien, destino, datos);
    }

    /// Usa los cheatcodes por firma para no depender de la versión de forge-std del concurso.
    function _sePuede(address quien, address destino, bytes memory datos) internal returns (bool ok) {
        address hevm = address(uint160(uint256(keccak256("hevm cheat code"))));
        (, bytes memory r) = hevm.call(abi.encodeWithSignature("snapshotState()"));
        uint256 snap = abi.decode(r, (uint256));
        vm.prank(quien);
        (ok,) = destino.call(datos);
        (bool back,) = hevm.call(abi.encodeWithSignature("revertToState(uint256)", snap));
        require(back, "revertToState");
    }
}
