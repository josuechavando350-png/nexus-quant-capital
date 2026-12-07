// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerVotingEscrow is NexusBase {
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

    /// público: abstain(uint256)
    function h_abstain(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("abstain(uint256)", a0));
        if (ok) exitos["abstain(uint256)"]++;
    }

    /// público: approve(address,uint256)
    function h_approve(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("approve(address,uint256)", a0, a1));
        if (ok) exitos["approve(address,uint256)"]++;
    }

    /// público: attach(uint256)
    function h_attach(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("attach(uint256)", a0));
        if (ok) exitos["attach(uint256)"]++;
    }

    /// público: checkpoint()
    function h_checkpoint(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("checkpoint()"));
        if (ok) exitos["checkpoint()"]++;
    }

    /// público: create_lock(uint256,uint256,bool)
    function h_create_lock(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool a2 = (s[2] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("create_lock(uint256,uint256,bool)", a0, a1, a2));
        if (ok) exitos["create_lock(uint256,uint256,bool)"]++;
    }

    /// público: create_lock_for(uint256,uint256,address,bool)
    function h_create_lock_for(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a2 = _direccion(s[2]);
        bool a3 = (s[3] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("create_lock_for(uint256,uint256,address,bool)", a0, a1, a2, a3));
        if (ok) exitos["create_lock_for(uint256,uint256,address,bool)"]++;
    }

    /// público: delegate(address)
    function h_delegate(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("delegate(address)", a0));
        if (ok) exitos["delegate(address)"]++;
    }

    /// público: delegateBySig(address,uint256,uint256,uint8,bytes32,bytes32)
    function h_delegateBySig(uint256 sActor, uint256[6] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint8 a3 = uint8(_borde(s[3], 0, type(uint8).max));
        bytes32 a4 = bytes32(bytes32(s[4]));
        bytes32 a5 = bytes32(bytes32(s[5]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("delegateBySig(address,uint256,uint256,uint8,bytes32,bytes32)", a0, a1, a2, a3, a4, a5));
        if (ok) exitos["delegateBySig(address,uint256,uint256,uint8,bytes32,bytes32)"]++;
    }

    /// público: deposit_for(uint256,uint256)
    function h_deposit_for(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deposit_for(uint256,uint256)", a0, a1));
        if (ok) exitos["deposit_for(uint256,uint256)"]++;
    }

    /// público: detach(uint256)
    function h_detach(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("detach(uint256)", a0));
        if (ok) exitos["detach(uint256)"]++;
    }

    /// público: increase_amount(uint256,uint256)
    function h_increase_amount(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("increase_amount(uint256,uint256)", a0, a1));
        if (ok) exitos["increase_amount(uint256,uint256)"]++;
    }

    /// público: increase_unlock_time(uint256,uint256,bool)
    function h_increase_unlock_time(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool a2 = (s[2] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("increase_unlock_time(uint256,uint256,bool)", a0, a1, a2));
        if (ok) exitos["increase_unlock_time(uint256,uint256,bool)"]++;
    }

    /// público: lockPermanent(uint256)
    function h_lockPermanent(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("lockPermanent(uint256)", a0));
        if (ok) exitos["lockPermanent(uint256)"]++;
    }

    /// público: merge(uint256,uint256)
    function h_merge(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("merge(uint256,uint256)", a0, a1));
        if (ok) exitos["merge(uint256,uint256)"]++;
    }

    /// público: safeTransferFrom(address,address,uint256)
    function h_safeTransferFrom(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("safeTransferFrom(address,address,uint256)", a0, a1, a2));
        if (ok) exitos["safeTransferFrom(address,address,uint256)"]++;
    }

    /// público: safeTransferFrom(address,address,uint256,bytes)
    function h_safeTransferFrom2(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bytes memory a3 = bytes("");
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("safeTransferFrom(address,address,uint256,bytes)", a0, a1, a2, a3));
        if (ok) exitos["safeTransferFrom(address,address,uint256,bytes)"]++;
    }

    /// público: setAVM(address)
    function h_setAVM(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setAVM(address)", a0));
        if (ok) exitos["setAVM(address)"]++;
    }

    /// público: setApprovalForAll(address,bool)
    function h_setApprovalForAll(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool a1 = (s[1] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setApprovalForAll(address,bool)", a0, a1));
        if (ok) exitos["setApprovalForAll(address,bool)"]++;
    }

    /// público: setArtProxy(address)
    function h_setArtProxy(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setArtProxy(address)", a0));
        if (ok) exitos["setArtProxy(address)"]++;
    }

    /// público: setSmNFTBonus(uint256)
    function h_setSmNFTBonus(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setSmNFTBonus(uint256)", a0));
        if (ok) exitos["setSmNFTBonus(uint256)"]++;
    }

    /// público: setTeam(address)
    function h_setTeam(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setTeam(address)", a0));
        if (ok) exitos["setTeam(address)"]++;
    }

    /// público: setVoter(address)
    function h_setVoter(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setVoter(address)", a0));
        if (ok) exitos["setVoter(address)"]++;
    }

    /// público: split(uint256,uint256)
    function h_split(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("split(uint256,uint256)", a0, a1));
        if (ok) exitos["split(uint256,uint256)"]++;
    }

    /// público: toggleSplit(address,bool)
    function h_toggleSplit(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool a1 = (s[1] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("toggleSplit(address,bool)", a0, a1));
        if (ok) exitos["toggleSplit(address,bool)"]++;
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

    /// público: unlockPermanent(uint256)
    function h_unlockPermanent(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("unlockPermanent(uint256)", a0));
        if (ok) exitos["unlockPermanent(uint256)"]++;
    }

    /// público: voting(uint256)
    function h_voting(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("voting(uint256)", a0));
        if (ok) exitos["voting(uint256)"]++;
    }

    /// público: withdraw(uint256)
    function h_withdraw(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdraw(uint256)", a0));
        if (ok) exitos["withdraw(uint256)"]++;
    }

    // Hacer a mano (structs o arreglos): ninguna
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
