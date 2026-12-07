// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {console} from "../../lib/forge-std/src/Test.sol";
import {BaseTest} from "../BaseTest.sol";
import {Oracle} from "../helpers/Oracle.sol";
import {IMidnight, Market, CollateralParams} from "../../src/interfaces/IMidnight.sol";

/// L candidate: when the liquidated collateral's oracle returns 0, liquidate with the *seized* input does not
/// revert (only the repaid input does, as LIVENESS documents) and repaidUnits rounds to 0: the liquidator takes the
/// whole collateral of that index for free, and the remaining debt is realized as bad debt for the lenders.
contract ZeroPriceSeizeTest is BaseTest {
    Market internal market;
    bytes32 internal id;

    function setUp() public override {
        super.setUp();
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
        id = toId(market);
    }

    function testSeizeForFreeWhenPriceIsZero() public {
        uint256 units = 100e18;
        collateralize(market, borrower, units);
        setupMarket(market, units);
        uint256 coll = midnight.collateral(id, borrower, 0);
        assertGt(coll, 0);

        // Oracle failure: price 0.
        Oracle(address(oracle1)).setPrice(0);

        // repaid input reverts (documented)...
        vm.prank(liquidator);
        vm.expectRevert();
        midnight.liquidate(market, 0, 0, 1, borrower, false, liquidator, address(0), "");

        // ...but the seized input seizes everything for 0 repaid units.
        uint256 balBefore = loanToken.balanceOf(liquidator);
        vm.prank(liquidator);
        (uint256 seized, uint256 repaid) =
            midnight.liquidate(market, 0, coll, 0, borrower, false, liquidator, address(0), "");
        assertEq(seized, coll, "seized all");
        assertEq(repaid, 0, "paid nothing");
        assertEq(collateralToken1.balanceOf(liquidator), coll, "liquidator got the collateral");
        assertEq(loanToken.balanceOf(liquidator), balBefore, "no loan token paid");
        console.log("seized", seized, "repaid", repaid);
        console.log("lossFactor after", midnight.lossFactor(id));
    }
}
