// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerPerpManager is NexusBase {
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

    /// dueño: activateMarket(bytes32)
    function h_activateMarket(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("activateMarket(bytes32)", a0));
        if (ok) exitos["activateMarket(bytes32)"]++;
    }

    /// dueño: activateProtocol()
    function h_activateProtocol(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("activateProtocol()"));
        if (ok) exitos["activateProtocol()"]++;
    }

    /// dueño: backstopLiquidate(bytes32,address,uint256)
    function h_backstopLiquidate(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("backstopLiquidate(bytes32,address,uint256)", a0, a1, a2));
        if (ok) exitos["backstopLiquidate(bytes32,address,uint256)"]++;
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

    /// dueño: deactivateMarket(bytes32)
    function h_deactivateMarket(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deactivateMarket(bytes32)", a0));
        if (ok) exitos["deactivateMarket(bytes32)"]++;
    }

    /// dueño: deactivateProtocol()
    function h_deactivateProtocol(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("deactivateProtocol()"));
        if (ok) exitos["deactivateProtocol()"]++;
    }

    /// dueño: delistMarket(bytes32)
    function h_delistMarket(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("delistMarket(bytes32)", a0));
        if (ok) exitos["delistMarket(bytes32)"]++;
    }

    /// público: depositTo(address,uint256)
    function h_depositTo(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("depositTo(address,uint256)", a0, a1));
        if (ok) exitos["depositTo(address,uint256)"]++;
    }

    /// dueño: disableCrossMargin(bytes32)
    function h_disableCrossMargin(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("disableCrossMargin(bytes32)", a0));
        if (ok) exitos["disableCrossMargin(bytes32)"]++;
    }

    /// dueño: enableCrossMargin(bytes32)
    function h_enableCrossMargin(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("enableCrossMargin(bytes32)", a0));
        if (ok) exitos["enableCrossMargin(bytes32)"]++;
    }

    /// dueño: grantAdmin(address)
    function h_grantAdmin(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("grantAdmin(address)", a0));
        if (ok) exitos["grantAdmin(address)"]++;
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

    /// dueño: insuranceFundDeposit(uint256)
    function h_insuranceFundDeposit(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("insuranceFundDeposit(uint256)", a0));
        if (ok) exitos["insuranceFundDeposit(uint256)"]++;
    }

    /// dueño: insuranceFundWithdraw(uint256)
    function h_insuranceFundWithdraw(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("insuranceFundWithdraw(uint256)", a0));
        if (ok) exitos["insuranceFundWithdraw(uint256)"]++;
    }

    /// dueño: liquidate(bytes32,address,uint256)
    function h_liquidate(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        address a1 = _direccion(s[1]);
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("liquidate(bytes32,address,uint256)", a0, a1, a2));
        if (ok) exitos["liquidate(bytes32,address,uint256)"]++;
    }

    /// dueño: relistMarket(bytes32)
    function h_relistMarket(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("relistMarket(bytes32)", a0));
        if (ok) exitos["relistMarket(bytes32)"]++;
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

    /// dueño: revokeAdmin(address)
    function h_revokeAdmin(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("revokeAdmin(address)", a0));
        if (ok) exitos["revokeAdmin(address)"]++;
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

    /// dueño: setDivergenceCap(bytes32,uint256)
    function h_setDivergenceCap(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setDivergenceCap(bytes32,uint256)", a0, a1));
        if (ok) exitos["setDivergenceCap(bytes32,uint256)"]++;
    }

    /// dueño: setFundingClamps(bytes32,uint256,uint256)
    function h_setFundingClamps(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setFundingClamps(bytes32,uint256,uint256)", a0, a1, a2));
        if (ok) exitos["setFundingClamps(bytes32,uint256,uint256)"]++;
    }

    /// dueño: setFundingInterval(bytes32,uint256,uint256)
    function h_setFundingInterval(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setFundingInterval(bytes32,uint256,uint256)", a0, a1, a2));
        if (ok) exitos["setFundingInterval(bytes32,uint256,uint256)"]++;
    }

    /// dueño: setInterestRate(bytes32,int256)
    function h_setInterestRate(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        int256 a1 = int256(int256(_borde(s[1], 0, 2 * MONTO_MAX)) - int256(MONTO_MAX));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setInterestRate(bytes32,int256)", a0, a1));
        if (ok) exitos["setInterestRate(bytes32,int256)"]++;
    }

    /// dueño: setLiquidationFeeRate(bytes32,uint256)
    function h_setLiquidationFeeRate(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setLiquidationFeeRate(bytes32,uint256)", a0, a1));
        if (ok) exitos["setLiquidationFeeRate(bytes32,uint256)"]++;
    }

    /// dueño: setLiquidatorPoints(address,uint256)
    function h_setLiquidatorPoints(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setLiquidatorPoints(address,uint256)", a0, a1));
        if (ok) exitos["setLiquidatorPoints(address,uint256)"]++;
    }

    /// dueño: setMarkPrice(bytes32,uint256)
    function h_setMarkPrice(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMarkPrice(bytes32,uint256)", a0, a1));
        if (ok) exitos["setMarkPrice(bytes32,uint256)"]++;
    }

    /// dueño: setMaxLeverage(bytes32,uint256)
    function h_setMaxLeverage(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMaxLeverage(bytes32,uint256)", a0, a1));
        if (ok) exitos["setMaxLeverage(bytes32,uint256)"]++;
    }

    /// dueño: setMaxLimitsPerTx(bytes32,uint8)
    function h_setMaxLimitsPerTx(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint8 a1 = uint8(_borde(s[1], 0, type(uint8).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMaxLimitsPerTx(bytes32,uint8)", a0, a1));
        if (ok) exitos["setMaxLimitsPerTx(bytes32,uint8)"]++;
    }

    /// dueño: setMaxNumOrders(bytes32,uint256)
    function h_setMaxNumOrders(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMaxNumOrders(bytes32,uint256)", a0, a1));
        if (ok) exitos["setMaxNumOrders(bytes32,uint256)"]++;
    }

    /// dueño: setMinLimitOrderAmountInBase(bytes32,uint256)
    function h_setMinLimitOrderAmountInBase(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMinLimitOrderAmountInBase(bytes32,uint256)", a0, a1));
        if (ok) exitos["setMinLimitOrderAmountInBase(bytes32,uint256)"]++;
    }

    /// dueño: setMinMarginRatio(bytes32,uint256)
    function h_setMinMarginRatio(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setMinMarginRatio(bytes32,uint256)", a0, a1));
        if (ok) exitos["setMinMarginRatio(bytes32,uint256)"]++;
    }

    /// dueño: setPartialLiquidationRate(bytes32,uint256)
    function h_setPartialLiquidationRate(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setPartialLiquidationRate(bytes32,uint256)", a0, a1));
        if (ok) exitos["setPartialLiquidationRate(bytes32,uint256)"]++;
    }

    /// dueño: setPartialLiquidationThreshold(bytes32,uint256)
    function h_setPartialLiquidationThreshold(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setPartialLiquidationThreshold(bytes32,uint256)", a0, a1));
        if (ok) exitos["setPartialLiquidationThreshold(bytes32,uint256)"]++;
    }

    /// dueño: setReduceOnlyCap(bytes32,uint256)
    function h_setReduceOnlyCap(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setReduceOnlyCap(bytes32,uint256)", a0, a1));
        if (ok) exitos["setReduceOnlyCap(bytes32,uint256)"]++;
    }

    /// dueño: setResetIterations(bytes32,uint256)
    function h_setResetIterations(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setResetIterations(bytes32,uint256)", a0, a1));
        if (ok) exitos["setResetIterations(bytes32,uint256)"]++;
    }

    /// dueño: setTickSize(bytes32,uint256)
    function h_setTickSize(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setTickSize(bytes32,uint256)", a0, a1));
        if (ok) exitos["setTickSize(bytes32,uint256)"]++;
    }

    /// dueño: settleFunding(bytes32)
    function h_settleFunding(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        bytes32 a0 = bytes32(bytes32(s[0]));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("settleFunding(bytes32)", a0));
        if (ok) exitos["settleFunding(bytes32)"]++;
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

    /// dueño: withdrawToSpot(address,uint256)
    function h_withdrawToSpot(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdrawToSpot(address,uint256)", a0, a1));
        if (ok) exitos["withdrawToSpot(address,uint256)"]++;
    }

    // Hacer a mano (structs o arreglos): createMarket(bytes32,tuple), deleverage(bytes32,tuple[]), delistClose(bytes32,tuple[]), initialize(address,uint16[],uint16[]), placeTPSLOrder(address,tuple,tuple,tuple), placeTwapOrder(address,tuple,tuple), setBookSettings(bytes32,tuple), setFeeTiers(address[],uint8[]), setFundingRateSettings(bytes32,tuple), setMakerFeeRates(uint16[]), setMarketSettings(bytes32,tuple), setTakerFeeRates(uint16[])
    // Omitidas (solo las llama otro contrato del protocolo): addMargin(address,uint256,uint256), amendLimitOrder(address,tuple), amendLimitOrderBackstop(address,tuple), approveOperator(address,address,uint256), cancelConditionalOrders(address,uint256[]), cancelLimitOrders(bytes32,address,uint256,uint256[]), cancelLimitOrdersBackstop(bytes32,address,uint256,uint256[]), deposit(address,uint256), depositFromSpot(address,uint256), disapproveOperator(address,address,uint256), placeOrder(address,tuple), postLimitOrderBackstop(address,tuple), removeMargin(address,uint256,uint256), setPositionLeverage(bytes32,address,uint256,uint256), withdraw(address,uint256)
}
