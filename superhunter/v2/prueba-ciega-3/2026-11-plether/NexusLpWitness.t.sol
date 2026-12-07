// SPDX-License-Identifier: AGPL-3.0
pragma solidity 0.8.35;

import {BasePerpTest} from "../perps/BasePerpTest.sol";
import {MockSettlementToken} from "../utils/MockSettlementToken.sol";
import {SafeCast} from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import {HousePool} from "@plether/perps/HousePool.sol";
import {TrancheVault} from "@plether/perps/TrancheVault.sol";
import {IHousePool} from "@plether/perps/interfaces/IHousePool.sol";
import {Test, console2} from "forge-std/Test.sol";

/// @notice SUPERHUNTER LP handler: three LPs cycle every async request/cancel/claim path on both tranches while no
///         trader position exists. The test contract is the TESTIGO (witness): it holds junior shares and never acts.
contract NexusLpHandler is Test {

    MockSettlementToken internal token;
    HousePool internal pool;
    TrancheVault internal senior;
    TrancheVault internal junior;
    address[3] internal actors;
    mapping(address => mapping(address => uint256[])) internal depReqs;
    mapping(address => mapping(address => uint256[])) internal redReqs;

    uint256 public mintedToActors;
    uint256 public calls;
    mapping(bytes32 => uint256) public ok;

    constructor(MockSettlementToken token_, HousePool pool_, TrancheVault senior_, TrancheVault junior_) {
        token = token_;
        pool = pool_;
        senior = senior_;
        junior = junior_;
        actors[0] = address(0xA11CE);
        actors[1] = address(0xB0B);
        actors[2] = address(0xC4A11);
    }

    function actor(uint256 i) external view returns (address) {
        return actors[i % 3];
    }

    function _v(bool isJunior) internal view returns (TrancheVault) {
        return isJunior ? junior : senior;
    }

    function requestDeposit(uint256 who, bool isJunior, uint256 amount) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        amount = bound(amount, 1e6, 200_000e6);
        token.mint(a, amount);
        mintedToActors += amount;
        vm.startPrank(a);
        token.approve(address(v), amount);
        try v.requestDeposit(amount, a, a) returns (uint256 id) {
            depReqs[a][address(v)].push(id);
            ok["reqDep"]++;
        } catch {}
        vm.stopPrank();
    }

    function cancelDeposit(uint256 who, bool isJunior, uint256 idx) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256[] storage ids = depReqs[a][address(v)];
        if (ids.length == 0) return;
        vm.prank(a);
        try v.cancelPendingDeposit(ids[idx % ids.length]) {
            ok["cancelDep"]++;
        } catch {}
    }

    function claimDeposits(uint256 who, bool isJunior, bool half) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256[] storage ids = depReqs[a][address(v)];
        for (uint256 i; i < ids.length; ++i) {
            uint256 c = v.claimableDepositRequest(ids[i], a);
            if (c == 0) continue;
            uint256 amt = half && c > 2 ? c / 2 : c;
            vm.prank(a);
            try v.claimDeposit(ids[i], amt, a, a) {
                ok["claimDep"]++;
            } catch {}
        }
    }

    function requestRedeem(uint256 who, bool isJunior, uint256 frac) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256 maxShares = v.maxRequestRedeem(a);
        if (maxShares == 0) return;
        uint256 shares = bound(frac, 1, maxShares);
        vm.prank(a);
        try v.requestRedeem(shares, a, a) returns (uint256 id) {
            redReqs[a][address(v)].push(id);
            ok["reqRed"]++;
        } catch {}
    }

    function cancelRedeem(uint256 who, bool isJunior, uint256 idx) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256[] storage ids = redReqs[a][address(v)];
        if (ids.length == 0) return;
        vm.prank(a);
        try v.cancelRedeemRequest(ids[idx % ids.length], a, a) {
            ok["cancelRed"]++;
        } catch {}
    }

    function claimRedeems(uint256 who, bool isJunior, bool half) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256[] storage ids = redReqs[a][address(v)];
        for (uint256 i; i < ids.length; ++i) {
            uint256 s = v.claimableRedeemRequest(ids[i], a);
            if (s != 0) {
                uint256 amt = half && s > 2 ? s / 2 : s;
                vm.prank(a);
                try v.claimRedeem(ids[i], amt, a, a) {
                    ok["claimRed"]++;
                } catch {}
            }
            if (v.redeemRefundPending(ids[i], a)) {
                vm.prank(a);
                try v.claimRedeemRefund(ids[i], a, a) {} catch {}
            }
        }
    }

    function redeemFromClaimable(uint256 who, bool isJunior) external {
        calls++;
        address a = actors[who % 3];
        TrancheVault v = _v(isJunior);
        uint256[] storage ids = depReqs[a][address(v)];
        for (uint256 i; i < ids.length; ++i) {
            uint256 m = v.maxRequestRedeemFromClaimableDeposit(ids[i], a);
            if (m == 0) continue;
            vm.prank(a);
            try v.requestRedeemFromClaimableDeposit(ids[i], m, a) returns (uint256 rid) {
                redReqs[a][address(v)].push(rid);
            } catch {}
        }
    }

    function warp(uint256 secs) external {
        calls++;
        secs = bound(secs, 1, 3 hours);
        vm.warp(block.timestamp + secs);
        vm.roll(block.number + 1);
    }

    function settle() external {
        calls++;
        try pool.settleLpEpoch(0, 0) {
            ok["settle"]++;
        } catch {}
    }

}

contract NexusLpWitnessTest is BasePerpTest {

    NexusLpHandler internal handler;
    uint256 internal lastWitnessValue;
    uint256 internal witnessShares;

    function setUp() public override {
        super.setUp();
        // Zero senior coupon so the witness' junior value only moves with other LPs' actions.
        vm.prank(address(router));
        engine.updateMarkPrice(1e8, SafeCast.toUint64(block.timestamp));
        IHousePool.PoolConfig memory config = _currentPoolConfig();
        config.seniorRateBps = 0;
        pool.proposePoolConfig(config);
        vm.warp(pool.poolConfigActivationTime());
        vm.prank(address(router));
        engine.updateMarkPrice(1e8, SafeCast.toUint64(block.timestamp));
        pool.finalizePoolConfig();
        // back to a weekday morning
        vm.warp(SETUP_TIMESTAMP + 7 days);

        handler = new NexusLpHandler(settlementToken, pool, seniorVault, juniorVault);
        witnessShares = juniorVault.balanceOf(address(this));
        lastWitnessValue = juniorVault.convertToAssets(witnessShares);
        targetContract(address(handler));
    }

    function afterInvariant() public view {
        console2.log("reqDep", handler.ok("reqDep"), "claimDep", handler.ok("claimDep"));
        console2.log("reqRed", handler.ok("reqRed"), "claimRed", handler.ok("claimRed"));
        console2.log("cancelDep", handler.ok("cancelDep"), "cancelRed", handler.ok("cancelRed"));
        console2.log("settle", handler.ok("settle"));
    }

    /// TESTIGO: the passive junior holder never loses value from other LPs' async flows (no trading, no coupon).
    function invariant_witnessDoesNotLose() public view {
        assertEq(juniorVault.balanceOf(address(this)), witnessShares, "witness shares moved");
        uint256 v = juniorVault.convertToAssets(witnessShares);
        assertGe(v + 2, lastWitnessValue, "witness lost value");
    }

    /// SOLVENCIA: each vault holds the USDG it owes to pending depositors and funded redeemers.
    function invariant_vaultEscrowBacked() public view {
        assertGe(
            settlementToken.balanceOf(address(juniorVault)),
            juniorVault.pendingDepositEscrowAssets() + juniorVault.withdrawalEscrowAssets(),
            "junior escrow"
        );
        assertGe(
            settlementToken.balanceOf(address(seniorVault)),
            seniorVault.pendingDepositEscrowAssets() + seniorVault.withdrawalEscrowAssets(),
            "senior escrow"
        );
    }

    /// SOLVENCIA: recognized pool assets back both tranche principals with no positions open.
    function invariant_poolBacksPrincipal() public view {
        assertGe(pool.totalAssets() + 2, pool.seniorPrincipal() + pool.juniorPrincipal(), "principal > assets");
    }

    /// No value creation: actors can never end up with more USDG than they minted.
    function invariant_noFreeMoney() public view {
        uint256 held;
        for (uint256 i; i < 3; ++i) {
            held += settlementToken.balanceOf(handler.actor(i));
        }
        assertLe(held, handler.mintedToActors() + 10, "actors extracted value");
    }

}
