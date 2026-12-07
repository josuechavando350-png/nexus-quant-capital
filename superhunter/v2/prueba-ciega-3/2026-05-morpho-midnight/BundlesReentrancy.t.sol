// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {console} from "../../lib/forge-std/src/Test.sol";
import {Market, Offer, CollateralParams} from "../../src/interfaces/IMidnight.sol";
import {MAX_TICK} from "../../src/libraries/TickLib.sol";
import {CALLBACK_SUCCESS} from "../../src/libraries/ConstantsLib.sol";
import {Midnight} from "../../src/Midnight.sol";
import {ERC20} from "../erc20s/ERC20.sol";
import {MidnightBundles} from "../../src/periphery/MidnightBundles.sol";
import {Take, CollateralWithdrawal, TokenPermit} from "../../src/periphery/interfaces/IMidnightBundles.sol";
import {BaseTest} from "../BaseTest.sol";

/// Malicious maker whose onSell re-enters the bundler while it holds the victim's loan tokens.
contract EvilMaker {
    MidnightBundles public b;
    Midnight public m;
    Take[] internal stealTakes;
    bool public nestedOk;
    bool public tried;

    constructor(MidnightBundles _b, Midnight _m) {
        b = _b;
        m = _m;
    }

    function setup(address ratifier, ERC20 coll) external {
        m.setIsAuthorized(ratifier, true, address(this));
        m.setIsAuthorized(address(b), true, address(this));
        coll.approve(address(m), type(uint256).max);
    }

    function supply(Market memory market, uint256 idx, uint256 amt) external {
        m.supplyCollateral(market, idx, amt, address(this));
    }

    function setSteal(Take memory t) external {
        stealTakes.push(t);
    }

    function onSell(bytes32, Market memory, uint256, uint256, uint256, address, address, bytes memory)
        external
        returns (bytes32)
    {
        if (!tried) {
            tried = true;
            Take[] memory ts = stealTakes;
            TokenPermit memory p;
            CollateralWithdrawal[] memory cw;
            // Buy units for ourselves paying with the bundler's balance (the victim's tokens), sending 0.
            try b.buyWithUnitsTargetAndWithdrawCollateral(ts[0].units, 0, address(this), p, ts, cw, address(this), 0, address(this)) {
                nestedOk = true;
            } catch {}
        }
        return CALLBACK_SUCCESS;
    }
}

contract BundlesReentrancyTest is BaseTest {
    MidnightBundles internal bundles;
    Market internal market;
    bytes32 internal id;

    function setUp() public override {
        super.setUp();
        bundles = new MidnightBundles(address(midnight));
        market.loanToken = address(loanToken);
        market.maturity = vm.getBlockTimestamp() + 100 days;
        market.collateralParams.push(
            CollateralParams({
                token: address(collateralToken1),
                lltv: 0.77e18,
                maxLif: maxLif(0.77e18, 0.25e18),
                oracle: address(oracle1)
            })
        );
        id = midnight.touchMarket(market);
        vm.prank(lender);
        midnight.setIsAuthorized(address(bundles), true, lender);
        vm.prank(lender);
        loanToken.approve(address(bundles), type(uint256).max);
    }

    function _sellOffer(address maker, address cb, bytes32 group) internal view returns (Offer memory o) {
        o.market = market;
        o.buy = false;
        o.maker = maker;
        o.receiverIfMakerIsSeller = maker;
        o.ratifier = address(dummyRatifier);
        o.expiry = type(uint256).max;
        o.tick = MAX_TICK - 400;
        o.maxUnits = 1e30;
        o.callback = cb;
        o.group = group;
    }

    function testBundlerReentrancyCannotSpendVictimFunds() public {
        EvilMaker evil = new EvilMaker(bundles, midnight);
        evil.setup(address(dummyRatifier), collateralToken1);
        deal(address(collateralToken1), address(evil), 1000e18);
        evil.supply(market, 0, 1000e18);
        collateralize(market, borrower, 1000e18);

        Take memory evilTake = Take({units: 100e18, offer: _sellOffer(address(evil), address(evil), "a"), ratifierData: ""});
        Take memory honestTake = Take({units: 100e18, offer: _sellOffer(borrower, address(0), "b"), ratifierData: ""});
        evil.setSteal(honestTake);

        uint256 maxBuyerAssets = 1000e18;
        deal(address(loanToken), lender, maxBuyerAssets);
        Take[] memory ts = new Take[](1);
        ts[0] = evilTake;
        TokenPermit memory p;
        CollateralWithdrawal[] memory cw;
        vm.prank(lender);
        bundles.buyWithUnitsTargetAndWithdrawCollateral(100e18, maxBuyerAssets, lender, p, ts, cw, lender, 0, lender);

        assertTrue(evil.tried(), "callback ran");
        assertFalse(evil.nestedOk(), "nested bundle spent the victim's tokens");
        assertEq(midnight.creditOf(id, address(evil)), 0, "evil got no credit");
        assertEq(loanToken.balanceOf(address(bundles)), 0, "bundler holds nothing");
        console.log("lender spent", maxBuyerAssets - loanToken.balanceOf(lender));
    }
}
