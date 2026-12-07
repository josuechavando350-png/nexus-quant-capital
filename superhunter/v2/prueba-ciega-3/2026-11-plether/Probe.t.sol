// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.35;

import {BasePerpTest} from "../perps/BasePerpTest.sol";

contract NexusProbeTest is BasePerpTest {
    function test_probe() public view {
        assertGt(pool.totalAssets(), 0);
    }
}
