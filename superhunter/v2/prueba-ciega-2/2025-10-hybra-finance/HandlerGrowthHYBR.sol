// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerGrowthHYBR is NexusBase {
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

    /// público: approve(address,uint256)
    function h_approve(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("approve(address,uint256)", a0, a1));
        if (ok) exitos["approve(address,uint256)"]++;
    }

    /// dueño: claimRewards()
    function h_claimRewards(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("claimRewards()"));
        if (ok) exitos["claimRewards()"]++;
    }

    /// dueño: compound()
    function h_compound(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("compound()"));
        if (ok) exitos["compound()"]++;
    }

    /// público: decreaseAllowance(address,uint256)
    function h_decreaseAllowance(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("decreaseAllowance(address,uint256)", a0, a1));
        if (ok) exitos["decreaseAllowance(address,uint256)"]++;
    }

    /// público: deposit(uint256,address)
    function h_deposit(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deposit(uint256,address)", a0, a1));
        if (ok) exitos["deposit(uint256,address)"]++;
    }

    /// dueño: emergencyUnlock(address)
    function h_emergencyUnlock(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("emergencyUnlock(address)", a0));
        if (ok) exitos["emergencyUnlock(address)"]++;
    }

    /// público: increaseAllowance(address,uint256)
    function h_increaseAllowance(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("increaseAllowance(address,uint256)", a0, a1));
        if (ok) exitos["increaseAllowance(address,uint256)"]++;
    }

    /// público: receivePenaltyReward(uint256)
    function h_receivePenaltyReward(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("receivePenaltyReward(uint256)", a0));
        if (ok) exitos["receivePenaltyReward(uint256)"]++;
    }

    /// dueño: renounceOwnership()
    function h_renounceOwnership(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("renounceOwnership()"));
        if (ok) exitos["renounceOwnership()"]++;
    }

    /// dueño: reset()
    function h_reset(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("reset()"));
        if (ok) exitos["reset()"]++;
    }

    /// dueño: setGaugeManager(address)
    function h_setGaugeManager(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setGaugeManager(address)", a0));
        if (ok) exitos["setGaugeManager(address)"]++;
    }

    /// dueño: setHeadNotWithdrawTime(uint256)
    function h_setHeadNotWithdrawTime(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setHeadNotWithdrawTime(uint256)", a0));
        if (ok) exitos["setHeadNotWithdrawTime(uint256)"]++;
    }

    /// dueño: setOperator(address)
    function h_setOperator(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setOperator(address)", a0));
        if (ok) exitos["setOperator(address)"]++;
    }

    /// dueño: setRewardsDistributor(address)
    function h_setRewardsDistributor(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setRewardsDistributor(address)", a0));
        if (ok) exitos["setRewardsDistributor(address)"]++;
    }

    /// dueño: setSwapper(address)
    function h_setSwapper(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setSwapper(address)", a0));
        if (ok) exitos["setSwapper(address)"]++;
    }

    /// dueño: setTailNotWithdrawTime(uint256)
    function h_setTailNotWithdrawTime(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setTailNotWithdrawTime(uint256)", a0));
        if (ok) exitos["setTailNotWithdrawTime(uint256)"]++;
    }

    /// dueño: setTeam(address)
    function h_setTeam(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setTeam(address)", a0));
        if (ok) exitos["setTeam(address)"]++;
    }

    /// dueño: setTransferLockPeriod(uint256)
    function h_setTransferLockPeriod(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setTransferLockPeriod(uint256)", a0));
        if (ok) exitos["setTransferLockPeriod(uint256)"]++;
    }

    /// dueño: setVoter(address)
    function h_setVoter(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setVoter(address)", a0));
        if (ok) exitos["setVoter(address)"]++;
    }

    /// dueño: setWithdrawFee(uint256)
    function h_setWithdrawFee(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setWithdrawFee(uint256)", a0));
        if (ok) exitos["setWithdrawFee(uint256)"]++;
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
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("transferOwnership(address)", a0));
        if (ok) exitos["transferOwnership(address)"]++;
    }

    /// público: withdraw(uint256)
    function h_withdraw(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdraw(uint256)", a0));
        if (ok) exitos["withdraw(uint256)"]++;
    }

    // Hacer a mano (structs o arreglos): executeSwap(tuple), vote(address[],uint256[])
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
