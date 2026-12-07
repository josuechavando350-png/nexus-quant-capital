// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerGTL is NexusBase {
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

    /// dueño: addSubaccount(uint256)
    function h_addSubaccount(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("addSubaccount(uint256)", a0));
        if (ok) exitos["addSubaccount(uint256)"]++;
    }

    /// público: approve(address,uint256)
    function h_approve(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("approve(address,uint256)", a0, a1));
        if (ok) exitos["approve(address,uint256)"]++;
    }

    /// dueño: approveOperator(address)
    function h_approveOperator(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("approveOperator(address)", a0));
        if (ok) exitos["approveOperator(address)"]++;
    }

    /// público: cancelOwnershipHandover()
    function h_cancelOwnershipHandover(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("cancelOwnershipHandover()"));
        if (ok) exitos["cancelOwnershipHandover()"]++;
    }

    /// público: cancelWithdrawal(uint256)
    function h_cancelWithdrawal(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelWithdrawal(uint256)", a0));
        if (ok) exitos["cancelWithdrawal(uint256)"]++;
    }

    /// dueño: completeOwnershipHandover(address)
    function h_completeOwnershipHandover(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("completeOwnershipHandover(address)", a0));
        if (ok) exitos["completeOwnershipHandover(address)"]++;
    }

    /// público: deposit(uint256,address)
    function h_deposit(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deposit(uint256,address)", a0, a1));
        if (ok) exitos["deposit(uint256,address)"]++;
    }

    /// dueño: disapproveOperator(address)
    function h_disapproveOperator(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("disapproveOperator(address)", a0));
        if (ok) exitos["disapproveOperator(address)"]++;
    }

    /// dueño: grantAdminRole(address)
    function h_grantAdminRole(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("grantAdminRole(address)", a0));
        if (ok) exitos["grantAdminRole(address)"]++;
    }

    /// dueño: grantRoles(address,uint256)
    function h_grantRoles(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("grantRoles(address,uint256)", a0, a1));
        if (ok) exitos["grantRoles(address,uint256)"]++;
    }

    /// público: initialize(address)
    function h_initialize(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("initialize(address)", a0));
        if (ok) exitos["initialize(address)"]++;
    }

    /// público: mint(uint256,address)
    function h_mint(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("mint(uint256,address)", a0, a1));
        if (ok) exitos["mint(uint256,address)"]++;
    }

    /// público: permit(address,address,uint256,uint256,uint8,bytes32,bytes32)
    function h_permit(uint256 sActor, uint256[7] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a3 = uint256(_monto(s[3], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint8 a4 = uint8(_borde(s[4], 0, type(uint8).max));
        bytes32 a5 = bytes32(bytes32(s[5]));
        bytes32 a6 = bytes32(bytes32(s[6]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("permit(address,address,uint256,uint256,uint8,bytes32,bytes32)", a0, a1, a2, a3, a4, a5, a6));
        if (ok) exitos["permit(address,address,uint256,uint256,uint8,bytes32,bytes32)"]++;
    }

    /// dueño: processWithdrawals(uint256)
    function h_processWithdrawals(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("processWithdrawals(uint256)", a0));
        if (ok) exitos["processWithdrawals(uint256)"]++;
    }

    /// público: queueWithdrawal(uint256)
    function h_queueWithdrawal(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("queueWithdrawal(uint256)", a0));
        if (ok) exitos["queueWithdrawal(uint256)"]++;
    }

    /// público: redeem(uint256,address,address)
    function h_redeem(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("redeem(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["redeem(uint256,address,address)"]++;
    }

    /// dueño: removeSubaccount(uint256)
    function h_removeSubaccount(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("removeSubaccount(uint256)", a0));
        if (ok) exitos["removeSubaccount(uint256)"]++;
    }

    /// dueño: renounceOwnership()
    function h_renounceOwnership(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("renounceOwnership()"));
        if (ok) exitos["renounceOwnership()"]++;
    }

    /// público: renounceRoles(uint256)
    function h_renounceRoles(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("renounceRoles(uint256)", a0));
        if (ok) exitos["renounceRoles(uint256)"]++;
    }

    /// público: requestOwnershipHandover()
    function h_requestOwnershipHandover(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("requestOwnershipHandover()"));
        if (ok) exitos["requestOwnershipHandover()"]++;
    }

    /// dueño: revokeAdminRole(address)
    function h_revokeAdminRole(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("revokeAdminRole(address)", a0));
        if (ok) exitos["revokeAdminRole(address)"]++;
    }

    /// dueño: revokeRoles(address,uint256)
    function h_revokeRoles(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("revokeRoles(address,uint256)", a0, a1));
        if (ok) exitos["revokeRoles(address,uint256)"]++;
    }

    /// público: transfer(address,uint256)
    function h_transfer(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("transfer(address,uint256)", a0, a1));
        if (ok) exitos["transfer(address,uint256)"]++;
    }

    /// público: transferFrom(address,address,uint256)
    function h_transferFrom(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("transferFrom(address,address,uint256)", a0, a1, a2));
        if (ok) exitos["transferFrom(address,address,uint256)"]++;
    }

    /// dueño: transferOwnership(address)
    function h_transferOwnership(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("transferOwnership(address)", a0));
        if (ok) exitos["transferOwnership(address)"]++;
    }

    /// público: withdraw(uint256,address,address)
    function h_withdraw(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdraw(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["withdraw(uint256,address,address)"]++;
    }

    // Hacer a mano (structs o arreglos): ninguna
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
