// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerTrailsRouter is NexusBase {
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

    /// público: __activateTstore()
    function h___activateTstore(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("__activateTstore()"));
        if (ok) exitos["__activateTstore()"]++;
    }

    /// público: execute(bytes)
    function h_execute(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes memory a0 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("execute(bytes)", a0));
        if (ok) exitos["execute(bytes)"]++;
    }

    /// público: injectAndCall(address,address,bytes,uint256,bytes32)
    function h_injectAndCall(uint256 sActor, uint256[5] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        bytes memory a2 = bytes("");
        uint256 a3 = uint256(_monto(s[3], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bytes32 a4 = bytes32(bytes32(s[4]));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("injectAndCall(address,address,bytes,uint256,bytes32)", a0, a1, a2, a3, a4));
        if (ok) exitos["injectAndCall(address,address,bytes,uint256,bytes32)"]++;
    }

    /// público: injectSweepAndCall(address,address,bytes,uint256,bytes32)
    function h_injectSweepAndCall(uint256 sActor, uint256[5] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        bytes memory a2 = bytes("");
        uint256 a3 = uint256(_monto(s[3], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bytes32 a4 = bytes32(bytes32(s[4]));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("injectSweepAndCall(address,address,bytes,uint256,bytes32)", a0, a1, a2, a3, a4));
        if (ok) exitos["injectSweepAndCall(address,address,bytes,uint256,bytes32)"]++;
    }

    /// público: pullAmountAndExecute(address,uint256,bytes)
    function h_pullAmountAndExecute(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bytes memory a2 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("pullAmountAndExecute(address,uint256,bytes)", a0, a1, a2));
        if (ok) exitos["pullAmountAndExecute(address,uint256,bytes)"]++;
    }

    /// público: pullAndExecute(address,bytes)
    function h_pullAndExecute(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bytes memory a1 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("pullAndExecute(address,bytes)", a0, a1));
        if (ok) exitos["pullAndExecute(address,bytes)"]++;
    }

    // Hacer a mano (structs o arreglos): ninguna
    // Omitidas (solo las llama otro contrato del protocolo): handleSequenceDelegateCall(bytes32,uint256,uint256,uint256,uint256,bytes), refundAndSweep(address,address,uint256,address), sweep(address,address), validateOpHashAndSweep(bytes32,address,address)
}
