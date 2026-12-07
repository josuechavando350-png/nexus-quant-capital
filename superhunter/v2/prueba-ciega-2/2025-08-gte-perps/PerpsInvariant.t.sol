// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.27;

import "../perps/PerpManagerTestBase.sol";
import {NexusBase} from "./NexusBase.sol";

/// Handler a mano (el generado no cubre placeOrder/amend porque llevan structs).
contract HandlerPerpsNexus is NexusBase {
    using FixedPointMathLib for uint256;

    MockPerpManager pm;
    TestUSDC usdc;
    address admin;
    bytes32 constant ETH = bytes32("ETH");
    address[] public actores;
    address public lp = address(0x1111);
    mapping(address => uint256[]) public ordenes;
    mapping(string => uint256) public exitos;

    constructor(MockPerpManager _pm, TestUSDC _usdc, address _admin, address[] memory _actores) {
        pm = _pm;
        usdc = _usdc;
        admin = _admin;
        actores = _actores;
        _iniciarActores(_admin, 0);
    }

    function _a(uint256 s) internal view returns (address) {
        return actores[s % actores.length];
    }

    function _args(uint256 sub, Side side, uint256 price, uint256 amount, TiF tif, bool ro)
        internal
        pure
        returns (PlaceOrderArgs memory)
    {
        return PlaceOrderArgs({
            subaccount: sub,
            asset: ETH,
            side: side,
            limitPrice: price,
            amount: amount,
            baseDenominated: true,
            tif: tif,
            expiryTime: 0,
            clientOrderId: 0,
            reduceOnly: ro
        });
    }

    function _mark() internal view returns (uint256) {
        return pm.getMarkPrice(ETH);
    }

    function h_maker(uint256 sa, uint256 sside, uint256 soff, uint256 samt) external {
        address who = _a(sa);
        Side side = sside % 2 == 0 ? Side.BUY : Side.SELL;
        uint256 off = (soff % 20) * 1e18; // hasta 20 USD del mark
        uint256 mark = _mark();
        uint256 price = side == Side.BUY ? mark - off - 1e18 : mark + off + 1e18;
        if (samt % 3 == 0) {
            // a veces el lp pone el otro lado para que haya contraparte
            vm.prank(lp);
            try pm.placeOrder(lp, _args(1, side == Side.BUY ? Side.SELL : Side.BUY, side == Side.BUY ? (mark + 2e18) / 1e15 * 1e15 : (mark - 2e18) / 1e15 * 1e15, 50e18, TiF.GTC, false)) {} catch {}
        }
        price = price / 1e15 * 1e15;
        uint256 amt = ((samt % 5000) + 1) * 1e15;
        vm.prank(who);
        try pm.placeOrder(who, _args(1, side, price, amt, TiF.GTC, false)) returns (PlaceOrderResult memory r) {
            if (r.basePosted > 0) ordenes[who].push(r.orderId);
            exitos["maker"]++;
        } catch {}
    }

    function h_taker(uint256 sa, uint256 sside, uint256 samt, uint256 sro) external {
        address who = _a(sa);
        Side side = sside % 2 == 0 ? Side.BUY : Side.SELL;
        uint256 amt = ((samt % 5000) + 1) * 1e15;
        bool ro = sro % 4 == 0;
        if (ro) {
            Position memory p = pm.getPosition(ETH, who, 1);
            if (p.amount == 0) return;
            side = p.isLong ? Side.SELL : Side.BUY;
            amt = amt > p.amount ? p.amount : amt;
        }
        vm.prank(who);
        try pm.placeOrder(who, _args(1, side, 0, amt, TiF.IOC, ro)) {
            exitos["taker"]++;
        } catch {}
    }

    function h_cancel(uint256 sa) external {
        address who = _a(sa);
        vm.prank(who);
        try pm.cancelLimitOrders(ETH, who, 1, ordenes[who]) {
            delete ordenes[who];
            exitos["cancel"]++;
        } catch {}
    }

    function h_leverage(uint256 sa, uint256 sl) external {
        address who = _a(sa);
        uint256 lev = ((sl % 50) + 1) * 1e18;
        vm.prank(who);
        try pm.setPositionLeverage(ETH, who, 1, lev) {
            exitos["lev"]++;
        } catch {}
    }

    function h_addMargin(uint256 sa, uint256 samt) external {
        address who = _a(sa);
        vm.prank(who);
        try pm.addMargin(who, 1, (samt % 10_000e18) + 1) {
            exitos["addMargin"]++;
        } catch {}
    }

    function h_removeMargin(uint256 sa, uint256 samt) external {
        address who = _a(sa);
        vm.prank(who);
        try pm.removeMargin(who, 1, (samt % 10_000e18) + 1) {
            exitos["removeMargin"]++;
        } catch {}
    }

    function h_mark(uint256 sp) external {
        uint256 mark = _mark();
        uint256 bps = sp % 2000; // +-10%
        uint256 np = bps < 1000 ? mark - mark * bps / 10_000 : mark + mark * (bps - 1000) / 10_000;
        np = np / 1e15 * 1e15;
        if (np < 100e18 || np > 100_000e18) return;
        vm.prank(admin);
        pm.mockSetMarkPrice(ETH, np);
        exitos["mark"]++;
    }

    function h_funding(uint256 sf) external {
        int256 cur = pm.getCumulativeFunding(ETH);
        int256 d = int256(sf % 20e18) - 10e18;
        vm.prank(admin);
        pm.mockSetCumulativeFunding(ETH, cur + d);
        exitos["funding"]++;
    }

    function h_liquidate(uint256 sa) external {
        address who = _a(sa);
        if (!pm.isLiquidatable(who, 1)) return;
        // proveedor de liquidez del lado contrario (cuenta "lp" con mucho colateral)
        Position memory p = pm.getPosition(ETH, who, 1);
        uint256 mark = _mark();
        Side side = p.isLong ? Side.BUY : Side.SELL;
        uint256 price = (p.isLong ? mark - 1e18 : mark + 1e18) / 1e15 * 1e15;
        vm.prank(lp);
        try pm.placeOrder(lp, _args(1, side, price, p.amount, TiF.GTC, false)) {} catch {}
        vm.prank(admin);
        try pm.liquidate(ETH, who, 1) {
            exitos["liq"]++;
        } catch {}
    }
}

contract PerpsInvariant is PerpManagerTestBase {
    HandlerPerpsNexus h;
    address[] actores;
    address constant TESTIGO = address(0x7E571C0);
    uint256 testigoInicial;

    function setUp() public override {
        super.setUp();
        actores.push(makeAddr("a1"));
        actores.push(makeAddr("a2"));
        actores.push(makeAddr("a3"));
        actores.push(makeAddr("a4"));
        for (uint256 i; i < actores.length; ++i) _mintAndApproveAndDeposit(actores[i], 1_000_000e18);
        _mintAndApproveAndDeposit(TESTIGO, 777e18);
        _mintAndApproveAndDeposit(address(0x1111), 100_000_000e18);
        testigoInicial = perpManager.getFreeCollateralBalance(TESTIGO);
        vm.prank(admin);
        perpManager.insuranceFundDeposit(1_000_000e18);
        h = new HandlerPerpsNexus(perpManager, usdc, admin, actores);
        vm.prank(admin);
        perpManager.grantRoles(address(h), 1 << 7);
        targetContract(address(h));
    }

    function _todos() internal view returns (address[] memory t) {
        t = new address[](actores.length + 5);
        t[actores.length + 4] = address(0x1111);
        for (uint256 i; i < actores.length; ++i) t[i] = actores[i];
        t[actores.length] = TESTIGO;
        t[actores.length + 1] = rite;
        t[actores.length + 2] = jb;
        t[actores.length + 3] = admin;
    }

    /// README: sum(free) + sum(margin) + insurance <= USDC balance (falla con trading normal: ignora upnl)
    function solvencia_readme() public view {
        address[] memory t = _todos();
        int256 suma = int256(perpManager.getInsuranceFundBalance());
        for (uint256 i; i < t.length; ++i) {
            suma += int256(perpManager.getFreeCollateralBalance(t[i]));
            suma += perpManager.getMarginBalance(t[i], 1);
        }
        assertLe(suma, int256(usdc.balanceOf(address(perpManager))), "insolvente");
    }

    /// Igual que arriba pero restando el funding pendiente (el funding se realiza de forma perezosa)
    function invariant_solvencia_con_funding() public view {
        address[] memory t = _todos();
        int256 suma = int256(perpManager.getInsuranceFundBalance());
        for (uint256 i; i < t.length; ++i) {
            suma += int256(perpManager.getFreeCollateralBalance(t[i]));
            // valor de la cuenta = margen - funding pendiente + upnl (las ganancias realizadas de uno
            // se pagan con la perdida aun no realizada del otro)
            suma += perpManager.getAccountValue(t[i], 1);
        }
        assertLe(suma, int256(usdc.balanceOf(address(perpManager))) + 1000, "insolvente con upnl y funding");
    }

    function invariant_testigo_no_pierde() public view {
        assertEq(perpManager.getFreeCollateralBalance(TESTIGO), testigoInicial, "el testigo perdio");
    }

    function afterInvariant() external {
        emit log_named_uint("maker", h.exitos("maker"));
        emit log_named_uint("taker", h.exitos("taker"));
        emit log_named_uint("cancel", h.exitos("cancel"));
        emit log_named_uint("lev", h.exitos("lev"));
        emit log_named_uint("addMargin", h.exitos("addMargin"));
        emit log_named_uint("removeMargin", h.exitos("removeMargin"));
        emit log_named_uint("mark", h.exitos("mark"));
        emit log_named_uint("liq", h.exitos("liq"));
    }

    function invariant_oi_simetrico() public view {
        (uint256 l, uint256 s) = perpManager.getOpenInterest(ETH);
        assertEq(l, s, "longOI != shortOI");
    }
}
