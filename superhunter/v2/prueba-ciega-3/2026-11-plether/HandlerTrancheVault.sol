// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerTrancheVault is NexusBase {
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

    /// dueño: cancelMaintenanceFeeConfigProposal()
    function h_cancelMaintenanceFeeConfigProposal(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelMaintenanceFeeConfigProposal()"));
        if (ok) exitos["cancelMaintenanceFeeConfigProposal()"]++;
    }

    /// público: cancelPendingDeposit(uint256,address,address)
    function h_cancelPendingDeposit(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelPendingDeposit(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["cancelPendingDeposit(uint256,address,address)"]++;
    }

    /// público: cancelPendingDeposit(uint256)
    function h_cancelPendingDeposit2(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelPendingDeposit(uint256)", a0));
        if (ok) exitos["cancelPendingDeposit(uint256)"]++;
    }

    /// público: cancelRedeemRequest(uint256,address)
    function h_cancelRedeemRequest(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelRedeemRequest(uint256,address)", a0, a1));
        if (ok) exitos["cancelRedeemRequest(uint256,address)"]++;
    }

    /// público: cancelRedeemRequest(uint256,address,address)
    function h_cancelRedeemRequest2(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("cancelRedeemRequest(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["cancelRedeemRequest(uint256,address,address)"]++;
    }

    /// público: claimDeposit(uint256,uint256,address,address)
    function h_claimDeposit(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a2 = _direccion(s[2]);
        address a3 = _direccion(s[3]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("claimDeposit(uint256,uint256,address,address)", a0, a1, a2, a3));
        if (ok) exitos["claimDeposit(uint256,uint256,address,address)"]++;
    }

    /// público: claimDepositShares(uint256)
    function h_claimDepositShares(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("claimDepositShares(uint256)", a0));
        if (ok) exitos["claimDepositShares(uint256)"]++;
    }

    /// público: claimRedeem(uint256,uint256,address,address)
    function h_claimRedeem(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a2 = _direccion(s[2]);
        address a3 = _direccion(s[3]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("claimRedeem(uint256,uint256,address,address)", a0, a1, a2, a3));
        if (ok) exitos["claimRedeem(uint256,uint256,address,address)"]++;
    }

    /// público: claimRedeemRefund(uint256,address,address)
    function h_claimRedeemRefund(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("claimRedeemRefund(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["claimRedeemRefund(uint256,address,address)"]++;
    }

    /// público: deposit(uint256,address,address)
    function h_deposit(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deposit(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["deposit(uint256,address,address)"]++;
    }

    /// público: deposit(uint256,address)
    function h_deposit2(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deposit(uint256,address)", a0, a1));
        if (ok) exitos["deposit(uint256,address)"]++;
    }

    /// dueño: finalizeMaintenanceFeeConfig()
    function h_finalizeMaintenanceFeeConfig(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("finalizeMaintenanceFeeConfig()"));
        if (ok) exitos["finalizeMaintenanceFeeConfig()"]++;
    }

    /// público: mint(uint256,address)
    function h_mint(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("mint(uint256,address)", a0, a1));
        if (ok) exitos["mint(uint256,address)"]++;
    }

    /// público: mint(uint256,address,address)
    function h_mint2(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("mint(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["mint(uint256,address,address)"]++;
    }

    /// dueño: proposeMaintenanceFeeConfig(uint256,address)
    function h_proposeMaintenanceFeeConfig(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("proposeMaintenanceFeeConfig(uint256,address)", a0, a1));
        if (ok) exitos["proposeMaintenanceFeeConfig(uint256,address)"]++;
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

    /// público: requestDeposit(uint256,address)
    function h_requestDeposit(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("requestDeposit(uint256,address)", a0, a1));
        if (ok) exitos["requestDeposit(uint256,address)"]++;
    }

    /// público: requestDeposit(uint256,address,address)
    function h_requestDeposit2(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("requestDeposit(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["requestDeposit(uint256,address,address)"]++;
    }

    /// público: requestRedeem(uint256,address,address)
    function h_requestRedeem(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("requestRedeem(uint256,address,address)", a0, a1, a2));
        if (ok) exitos["requestRedeem(uint256,address,address)"]++;
    }

    /// público: requestRedeemFromClaimableDeposit(uint256,uint256,address)
    function h_requestRedeemFromClaimableDeposit(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a2 = _direccion(s[2]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("requestRedeemFromClaimableDeposit(uint256,uint256,address)", a0, a1, a2));
        if (ok) exitos["requestRedeemFromClaimableDeposit(uint256,uint256,address)"]++;
    }

    /// público: setOperator(address,bool)
    function h_setOperator(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool a1 = (s[1] % 2 == 0);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setOperator(address,bool)", a0, a1));
        if (ok) exitos["setOperator(address,bool)"]++;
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
    // Omitidas (solo las llama otro contrato del protocolo): bootstrapMint(uint256,address), configureSeedPosition(address,uint256), finalizeDepositEpochFromPool(uint256,uint256), fundRedeemEpoch(uint256,uint256,uint256), refundRedeemEpochRemainder(uint256,uint256)
}
