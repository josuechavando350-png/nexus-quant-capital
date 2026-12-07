// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerStage1Module is NexusBase {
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

    /// público: addHook(bytes4,address)
    function h_addHook(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes4 a0 = bytes4(bytes32(s[0]));
        address a1 = _direccion(s[1]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("addHook(bytes4,address)", a0, a1));
        if (ok) exitos["addHook(bytes4,address)"]++;
    }

    /// público: execute(bytes,bytes)
    function h_execute(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes memory a0 = bytes("");
        bytes memory a1 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("execute(bytes,bytes)", a0, a1));
        if (ok) exitos["execute(bytes,bytes)"]++;
    }

    /// público: executeUserOp(bytes)
    function h_executeUserOp(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes memory a0 = bytes("");
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("executeUserOp(bytes)", a0));
        if (ok) exitos["executeUserOp(bytes)"]++;
    }

    /// público: removeHook(bytes4)
    function h_removeHook(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes4 a0 = bytes4(bytes32(s[0]));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("removeHook(bytes4)", a0));
        if (ok) exitos["removeHook(bytes4)"]++;
    }

    /// público: selfExecute(bytes)
    function h_selfExecute(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes memory a0 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("selfExecute(bytes)", a0));
        if (ok) exitos["selfExecute(bytes)"]++;
    }

    /// público: setStaticSignature(bytes32,address,uint96)
    function h_setStaticSignature(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes32 a0 = bytes32(bytes32(s[0]));
        address a1 = _direccion(s[1]);
        uint96 a2 = uint96(_monto(s[2], MONTO_MAX < type(uint96).max ? MONTO_MAX : type(uint96).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setStaticSignature(bytes32,address,uint96)", a0, a1, a2));
        if (ok) exitos["setStaticSignature(bytes32,address,uint96)"]++;
    }

    /// público: tokensReceived(address,address,address,uint256,bytes,bytes)
    function h_tokensReceived(uint256 sActor, uint256[6] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        uint256 a3 = uint256(_monto(s[3], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bytes memory a4 = bytes("");
        bytes memory a5 = bytes("");
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("tokensReceived(address,address,address,uint256,bytes,bytes)", a0, a1, a2, a3, a4, a5));
        if (ok) exitos["tokensReceived(address,address,address,uint256,bytes,bytes)"]++;
    }

    /// público: updateImageHash(bytes32)
    function h_updateImageHash(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("updateImageHash(bytes32)", a0));
        if (ok) exitos["updateImageHash(bytes32)"]++;
    }

    /// público: updateImplementation(address)
    function h_updateImplementation(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("updateImplementation(address)", a0));
        if (ok) exitos["updateImplementation(address)"]++;
    }

    // Hacer a mano (structs o arreglos): validateUserOp(tuple,bytes32,uint256)
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
