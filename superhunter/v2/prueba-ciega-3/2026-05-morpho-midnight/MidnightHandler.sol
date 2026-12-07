// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "../../lib/forge-std/src/Test.sol";
import {ERC20} from "../erc20s/ERC20.sol";
import {Oracle} from "../helpers/Oracle.sol";
import {DummyRatifier} from "../helpers/DummyRatifier.sol";
import {Midnight} from "../../src/Midnight.sol";
import {Market, Offer, CollateralParams} from "../../src/interfaces/IMidnight.sol";
import {MAX_TICK} from "../../src/libraries/TickLib.sol";
import {
    WAD,
    ORACLE_PRICE_SCALE,
    MAX_CONTINUOUS_FEE,
    CALLBACK_SUCCESS
} from "../../src/libraries/ConstantsLib.sol";

/// Callback that re-enters Midnight during take: as buyer it withdraws whatever it can before paying,
/// as seller it supplies collateral after receiving the loan.
contract ReentrantUser {
    Midnight internal m;
    ERC20 internal loan;
    ERC20 internal coll;

    constructor(Midnight _m, ERC20 _loan, ERC20 _coll) {
        m = _m;
        loan = _loan;
        coll = _coll;
        loan.approve(address(_m), type(uint256).max);
        coll.approve(address(_m), type(uint256).max);
    }

    function onBuy(bytes32 id, Market memory market, uint256, uint256, uint256, address buyer, bytes memory)
        external
        returns (bytes32)
    {
        // Try to withdraw the freshly bought credit before paying (flash-credit).
        (uint128 credit,,) = m.updatePositionView(market, id, buyer);
        uint256 w = m.withdrawable(id);
        uint256 amt = credit < w ? credit : w;
        if (amt > 0 && buyer == address(this)) {
            try m.withdraw(market, amt, buyer, address(this)) {} catch {}
        }
        return CALLBACK_SUCCESS;
    }

    function onSell(bytes32, Market memory market, uint256, uint256 units, uint256, address seller, address, bytes memory)
        external
        returns (bytes32)
    {
        if (seller == address(this) && units > 0) {
            uint256 c = coll.balanceOf(address(this));
            uint256 i = market.collateralParams[0].token == address(coll) ? 0 : 1;
            if (c > 0) try m.supplyCollateral(market, i, c, seller) {} catch {}
        }
        return CALLBACK_SUCCESS;
    }

    function exec(address target, bytes calldata data) external returns (bool ok) {
        (ok,) = target.call(data);
    }
}

contract MidnightHandler is Test {
    Midnight public m;
    ERC20 public loan;
    ERC20 public c0;
    ERC20 public c1;
    Oracle public o0;
    Oracle public o1;
    DummyRatifier public r;
    Market internal mkt;
    bytes32 public id;
    address[] public actors;
    address public constant TESTIGO = address(0x7E571C0);
    address public owner;

    // Ghosts.
    uint256 public lossFactorChanges;
    uint256 public calls;
    mapping(bytes4 => uint256) public okCalls;
    mapping(bytes4 => uint256) public liqErr;
    bytes4 public lastLiqErr;

    constructor(Midnight _m, ERC20 _loan, ERC20 _c0, ERC20 _c1, Oracle _o0, Oracle _o1, DummyRatifier _r, Market memory _mkt)
    {
        m = _m;
        loan = _loan;
        c0 = _c0;
        c1 = _c1;
        o0 = _o0;
        o1 = _o1;
        r = _r;
        mkt = _mkt;
        id = m.toId(_mkt);
        owner = msg.sender;
        for (uint256 i = 0; i < 3; i++) {
            address a = address(uint160(0xB0B0 + i));
            actors.push(a);
            _setupActor(a);
        }
        ReentrantUser ru = new ReentrantUser(_m, _loan, _c0);
        actors.push(address(ru));
        vm.prank(address(ru));
        m.setIsAuthorized(address(r), true, address(ru));
    }

    function _setupActor(address a) internal {
        vm.startPrank(a);
        loan.approve(address(m), type(uint256).max);
        c0.approve(address(m), type(uint256).max);
        c1.approve(address(m), type(uint256).max);
        m.setIsAuthorized(address(r), true, a);
        vm.stopPrank();
    }

    function market() external view returns (Market memory) {
        return mkt;
    }

    function nActors() external view returns (uint256) {
        return actors.length;
    }

    function _mint(ERC20 t, address to, uint256 amt) internal {
        deal(address(t), to, t.balanceOf(to) + amt);
    }

    function _actor(uint256 s) internal view returns (address) {
        return actors[s % actors.length];
    }

    // ---------------- actions ----------------

    function take(
        uint256 makerSeed,
        uint256 takerSeed,
        bool buy,
        uint256 tickSeed,
        uint256 units,
        uint8 flags,
        uint256 collat
    ) external {
        calls++;
        address maker = _actor(makerSeed);
        address taker = _actor(takerSeed);
        if (maker == taker) return;
        units = bound(units, 0, 1e24);
        Offer memory o;
        o.market = mkt;
        o.buy = buy;
        o.maker = maker;
        o.start = 0;
        o.expiry = type(uint256).max;
        o.tick = 2400 + (tickSeed % ((MAX_TICK - 2400) / 4 + 1)) * 4;
        o.group = keccak256(abi.encode(maker, o.tick, buy, flags & 1));
        o.ratifier = address(r);
        o.receiverIfMakerIsSeller = maker;
        o.reduceOnly = (flags & 10) == 10;
        if ((flags & 1) != 0) o.maxAssets = type(uint128).max;
        else o.maxUnits = type(uint128).max;
        bool useCallback = (flags & 4) != 0;
        if (useCallback && maker == actors[3]) o.callback = maker;

        address buyer = buy ? maker : taker;
        address seller = buy ? taker : maker;
        // fund the payer
        _mint(loan, buy ? buyer : taker, 2e24);
        if (buyer == actors[3]) _mint(loan, buyer, 2e24);
        // optionally collateralize the seller
        {
            uint256 i0 = _idx(address(c0));
            uint256 p0 = (i0 == 0 ? o0 : o0).price();
            uint256 need = (units + m.debtOf(id, seller)) * 1e36 / p0 * WAD / mkt.collateralParams[i0].lltv;
            need = need * (101 + collat % 50) / 100;
            uint256 have = m.collateral(id, seller, i0);
            collat = collat % 4 == 0 || need <= have ? 0 : need - have;
        }
        if (collat > 0) {
            _mint(c0, owner, collat);
            vm.prank(seller);
            m.setIsAuthorized(owner, true, seller);
            vm.startPrank(owner);
            c0.approve(address(m), type(uint256).max);
            try m.supplyCollateral(mkt, _idx(address(c0)), collat, seller) {} catch {}
            vm.stopPrank();
        }
        if (seller == actors[3]) _mint(c0, seller, collat);

        address takerCb = (useCallback && taker == actors[3]) ? taker : address(0);
        vm.prank(taker);
        try m.take(o, "", units, taker, taker, takerCb, "") {
            okCalls[this.take.selector]++;
        } catch {}
    }

    function withdraw(uint256 s, uint256 units) external {
        calls++;
        address a = _actor(s);
        (uint128 credit,,) = m.updatePositionView(mkt, id, a);
        uint256 w = m.withdrawable(id);
        uint256 mx = credit < w ? credit : w;
        units = bound(units, 0, mx);
        vm.prank(a);
        try m.withdraw(mkt, units, a, a) {
            okCalls[this.withdraw.selector]++;
        } catch {
            revert("withdraw of available credit reverted");
        }
    }

    function repay(uint256 s, uint256 units) external {
        calls++;
        address a = _actor(s);
        uint256 d = m.debtOf(id, a);
        units = bound(units, 0, d);
        _mint(loan, a, units);
        vm.prank(a);
        try m.repay(mkt, units, a, address(0), "") {
            okCalls[this.repay.selector]++;
        } catch {
            revert("repay reverted");
        }
    }

    function supplyCollateral(uint256 s, bool idx, uint256 amt) external {
        calls++;
        address a = _actor(s);
        amt = bound(amt, 0, 1e24);
        ERC20 t = idx ? c1 : c0;
        uint256 i = _idx(address(t));
        _mint(t, a, amt);
        vm.prank(a);
        try m.supplyCollateral(mkt, i, amt, a) {
            okCalls[this.supplyCollateral.selector]++;
        } catch {}
    }

    function withdrawCollateral(uint256 s, bool idx, uint256 amt) external {
        calls++;
        address a = _actor(s);
        ERC20 t = idx ? c1 : c0;
        uint256 i = _idx(address(t));
        amt = bound(amt, 0, m.collateral(id, a, i));
        vm.prank(a);
        try m.withdrawCollateral(mkt, i, amt, a, a) {
            okCalls[this.withdrawCollateral.selector]++;
        } catch {}
    }

    function liquidate(uint256 liqSeed, uint256 bSeed, bool idx, uint256 amt, uint8 mode) external {
        calls++;
        address liq = _actor(liqSeed);
        address b = bSeed % 5 == 4 ? address(0xBEEF) : _actor(bSeed);
        uint256 i = _idx(address(idx ? c1 : c0));
        uint256 seized;
        uint256 repaid;
        if (mode % 3 == 1) repaid = bound(amt, 0, m.debtOf(id, b));
        else if (mode % 3 == 2) seized = bound(amt, 0, m.collateral(id, b, i));
        _mint(loan, liq, repaid + 1e24);
        uint128 lfBefore = m.lossFactor(id);
        vm.prank(liq);
        try m.liquidate(mkt, i, seized, repaid, b, (mode & 4) != 0, liq, address(0), "") {
            okCalls[this.liquidate.selector]++;
        } catch (bytes memory err) {
            bytes4 sel = err.length >= 4 ? bytes4(err) : bytes4(0);
            liqErr[sel]++;
            lastLiqErr = sel;
        }
        if (m.lossFactor(id) != lfBefore) lossFactorChanges++;
    }

    function setPrice(bool idx, uint256 p) external {
        calls++;
        p = bound(p, 0.01e36, 3e36);
        (idx ? o1 : o0).setPrice(p);
    }

    function warp(uint256 dt) external {
        calls++;
        dt = bound(dt, 0, 40 days);
        vm.warp(block.timestamp + dt);
    }

    function updatePosition(uint256 s) external {
        calls++;
        address a = _actor(s);
        try m.updatePosition(mkt, a) {} catch {
            revert("updatePosition reverted");
        }
    }

    function claimContinuousFee(uint256 amt) external {
        calls++;
        uint256 c = m.continuousFeeCredit(id);
        uint256 w = m.withdrawable(id);
        amt = bound(amt, 0, c < w ? c : w);
        vm.prank(owner);
        try m.claimContinuousFee(mkt, amt, owner) {} catch {
            revert("claimContinuousFee reverted");
        }
    }

    function claimSettlementFee(uint256 amt) external {
        calls++;
        amt = bound(amt, 0, m.claimableSettlementFee(address(loan)));
        vm.prank(owner);
        try m.claimSettlementFee(address(loan), amt, owner) {} catch {
            revert("claimSettlementFee reverted");
        }
    }

    function setContinuousFee(uint256 f) external {
        calls++;
        f = bound(f, 0, MAX_CONTINUOUS_FEE);
        vm.prank(owner);
        m.setMarketContinuousFee(id, f);
    }

    function _idx(address token) internal view returns (uint256) {
        return mkt.collateralParams[0].token == token ? 0 : 1;
    }
}
