// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerTrailsIntentEntrypoint is NexusBase {
    address public objetivo;
    uint256 internal constant MONTO_MAX = 1 * 10 ** 24;
    mapping(string => uint256) public exitos;

    constructor(address _objetivo, address dueno, uint256 nUsuarios) {
        objetivo = _objetivo;
        _iniciarActores(dueno, nUsuarios);
        _agregarDireccion(_objetivo);
    }

    /// El harness registra montos que importan (depósito del testigo, topes, saldos iniciales).
    function agregarMonto(uint256 m) external {
        _agregarMonto(m);
    }

    /// El tiempo avanza; con sesgo a la frontera que devuelva frontera() (sobrescríbela en el harness si aplica).
    function h_avanzar(uint256 s) external {
        _avanzar(s, frontera());
    }

    function frontera() public view virtual returns (uint256) {
        return 0;
    }

    /// público: depositToIntent(address,address,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32)
    function h_depositToIntent(uint256 sActor, uint256[11] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a3 = _direccion(s[3]);
        uint256 a4 = uint256(_monto(s[4], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a5 = uint256(_monto(s[5], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a6 = uint256(_monto(s[6], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a7 = _direccion(s[7]);
        uint8 a8 = uint8(_borde(s[8], 0, type(uint8).max));
        bytes32 a9 = bytes32(bytes32(s[9]));
        bytes32 a10 = bytes32(bytes32(s[10]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("depositToIntent(address,address,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32)", a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10));
        if (ok) exitos["depositToIntent(address,address,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32)"]++;
    }

    /// público: depositToIntentWithPermit(address,address,uint256,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32,uint8,bytes32,bytes32)
    function h_depositToIntentWithPermit(uint256 sActor, uint256[15] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a3 = uint256(_monto(s[3], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a4 = _direccion(s[4]);
        uint256 a5 = uint256(_monto(s[5], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a6 = uint256(_monto(s[6], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a7 = uint256(_monto(s[7], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a8 = _direccion(s[8]);
        uint8 a9 = uint8(_borde(s[9], 0, type(uint8).max));
        bytes32 a10 = bytes32(bytes32(s[10]));
        bytes32 a11 = bytes32(bytes32(s[11]));
        uint8 a12 = uint8(_borde(s[12], 0, type(uint8).max));
        bytes32 a13 = bytes32(bytes32(s[13]));
        bytes32 a14 = bytes32(bytes32(s[14]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("depositToIntentWithPermit(address,address,uint256,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32,uint8,bytes32,bytes32)", a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14));
        if (ok) exitos["depositToIntentWithPermit(address,address,uint256,uint256,address,uint256,uint256,uint256,address,uint8,bytes32,bytes32,uint8,bytes32,bytes32)"]++;
    }

    // Hacer a mano (structs o arreglos): ninguna
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
