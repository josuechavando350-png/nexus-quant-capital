// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "forge-std/Test.sol";
import {C4PoCTestbed} from "../C4PoCTestbed.t.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {GaugeCL} from "../../contracts/CLGauge/GaugeCL.sol";

contract MockTok is ERC20 {
    constructor(string memory n) ERC20(n, n) {}
    function mint(address to, uint256 a) external { _mint(to, a); }
}

interface ICLFactoryX {
    function createPool(address tokenA, address tokenB, int24 tickSpacing, uint160 sqrtPriceX96) external returns (address);
    function setGaugeManager(address) external;
    function owner() external view returns (address);
    function getPool(address, address, int24) external view returns (address);
}

interface ICLPoolX {
    function rollover() external view returns (uint256);
    function rewardReserve() external view returns (uint256);
    function rewardRate() external view returns (uint256);
    function stakedLiquidity() external view returns (uint128);
    function gauge() external view returns (address);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

interface INFPMX {
    struct MintParams {
        address token0;
        address token1;
        int24 tickSpacing;
        int24 tickLower;
        int24 tickUpper;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        address recipient;
        uint256 deadline;
        uint160 sqrtPriceX96;
    }
    function mint(MintParams calldata p) external payable returns (uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1);
    function approve(address to, uint256 tokenId) external;
    function ownerOf(uint256 tokenId) external view returns (address);
}

interface IRouterX {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        int24 tickSpacing;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata p) external payable returns (uint256);
}

interface ISlot0X {
    function slot0() external view returns (uint160 sqrtPriceX96, int24 tick, uint16, uint16, uint16, bool);
}

interface IBribeX {
    function tokenRewardsPerEpoch(address token, uint256 ts) external view returns (uint256);
}

/// Common setup on top of the official C4 testbed: finishes the deployment steps the scripts do
/// (roles, bribe factory init, split permission, CL factory -> GaugeManager wiring, whitelists).
abstract contract NexusBase is C4PoCTestbed {
    uint256 internal constant WEEK = 1800; // HybraTimeLibrary.WEEK in scope
    uint256 internal constant NO_VOTE = 300; // HybraTimeLibrary.NO_VOTING_WINDOW

    MockTok internal tokX;
    MockTok internal tokY;

    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);
    address internal carol = address(0xCA201);
    address internal attacker = address(0xBAD);
    address internal teamFee = address(0xFEE);

    function setUp() public virtual override {
        super.setUp();
        // Testbed storage fix: CLContractsImporter writes `uint80(1) << 176`, which truncates to 0 in a
        // uint80, so NFPM._nextPoolId stays 0 and every position gets poolId 0 ("ID" revert).
        // Re-apply the constructor values _nextId = 1, _nextPoolId = 1 (same slot 14 the importer uses).
        vm.store(clNonfungiblePositionManager, bytes32(uint256(14)), bytes32(uint256(1) | (uint256(1) << 176)));
        // Set0-Permissions
        permissionsRegistry.setRoleFor(deployer, "GOVERNANCE");
        permissionsRegistry.setRoleFor(deployer, "GENESIS_MANAGER");
        permissionsRegistry.setRoleFor(deployer, "VOTER_ADMIN");
        // Set2-InitBribeFactory
        bribeFactoryV3.initialize(address(voter), address(gaugeManager), address(permissionsRegistry), address(tokenHandler));
        // EnableSplitPermission
        votingEscrow.toggleSplit(address(0), true);
        // gHYBR wiring
        gHybr.setVoter(address(voter));
        gHybr.setTeam(teamFee);
        // CL factory must know the GaugeManager before pools are created
        vm.prank(ICLFactoryX(clPoolFactory).owner());
        ICLFactoryX(clPoolFactory).setGaugeManager(address(gaugeManager));

        tokX = new MockTok("X");
        tokY = new MockTok("Y");
        tokenHandler.whitelistToken(address(hybr));
        tokenHandler.whitelistToken(address(tokX));
        tokenHandler.whitelistToken(address(tokY));
        tokenHandler.whitelistConnector(address(tokX));

        // start at a clean epoch boundary
        vm.warp(100 * WEEK);
        vm.roll(1000);
    }

    function _fundHybr(address to, uint256 amt) internal {
        hybr.transfer(to, amt);
    }

    function _toNextEpoch(uint256 offset) internal {
        uint256 next = (block.timestamp / WEEK + 1) * WEEK;
        vm.warp(next + offset);
        vm.roll(block.number + 1);
    }

    /// creates a CL pool (1:1 price) and its gauge through GaugeManager (permissionless)
    function _createCLPoolAndGauge(address a, address b) internal returns (address pool, GaugeCL gauge) {
        pool = ICLFactoryX(clPoolFactory).createPool(a, b, 200, uint160(1 << 96));
        (address g,,) = gaugeManager.createGauge(pool, 1);
        gauge = GaugeCL(g);
    }

    /// mints a wide in-range position for `who`
    function _mintPosition(address who, address pool, uint256 amt) internal returns (uint256 tokenId) {
        return _mintRange(who, pool, amt, -2000, 2000);
    }

    function _mintRange(address who, address pool, uint256 amt, int24 lo, int24 hi) internal returns (uint256 tokenId) {
        address t0 = ICLPoolX(pool).token0();
        address t1 = ICLPoolX(pool).token1();
        _give(t0, who, amt);
        _give(t1, who, amt);
        vm.startPrank(who);
        ERC20(t0).approve(clNonfungiblePositionManager, type(uint256).max);
        ERC20(t1).approve(clNonfungiblePositionManager, type(uint256).max);
        (tokenId,,,) = INFPMX(clNonfungiblePositionManager).mint(
            INFPMX.MintParams({
                token0: t0,
                token1: t1,
                tickSpacing: 200,
                tickLower: lo,
                tickUpper: hi,
                amount0Desired: amt,
                amount1Desired: amt,
                amount0Min: 0,
                amount1Min: 0,
                recipient: who,
                deadline: block.timestamp + 1,
                sqrtPriceX96: 0
            })
        );
        vm.stopPrank();
    }

    /// swaps through the CL router until the pool price reaches `limit` (or the input is exhausted)
    function _swapTo(address pool, uint160 limit) internal {
        (uint160 cur,,,,,) = ISlot0X(pool).slot0();
        bool zeroForOne = limit < cur;
        address tin = zeroForOne ? ICLPoolX(pool).token0() : ICLPoolX(pool).token1();
        address tout = zeroForOne ? ICLPoolX(pool).token1() : ICLPoolX(pool).token0();
        address swapper = address(0x5A5A);
        _give(tin, swapper, 1e27);
        vm.startPrank(swapper);
        ERC20(tin).approve(clSwapRouter, type(uint256).max);
        IRouterX(clSwapRouter).exactInputSingle(
            IRouterX.ExactInputSingleParams({
                tokenIn: tin,
                tokenOut: tout,
                tickSpacing: 200,
                recipient: swapper,
                deadline: block.timestamp + 1,
                amountIn: 1e27,
                amountOutMinimum: 0,
                sqrtPriceLimitX96: limit
            })
        );
        vm.stopPrank();
    }

    function _give(address token, address to, uint256 amt) internal {
        if (token == address(hybr)) _fundHybr(to, amt);
        else MockTok(token).mint(to, amt);
    }

    function _stake(address who, GaugeCL gauge, uint256 tokenId) internal {
        vm.startPrank(who);
        INFPMX(clNonfungiblePositionManager).approve(address(gauge), tokenId);
        gauge.deposit(tokenId);
        vm.stopPrank();
    }

    /// creates a veNFT for `who` and votes 100% for `pool` (must be inside the voting window)
    function _lockAndVote(address who, address pool, uint256 amt) internal returns (uint256 veId) {
        _fundHybr(who, amt);
        vm.startPrank(who);
        hybr.approve(address(votingEscrow), amt);
        veId = votingEscrow.create_lock(amt, 2 * 365 days);
        address[] memory pools = new address[](1);
        pools[0] = pool;
        uint256[] memory w = new uint256[](1);
        w[0] = 100;
        voter.vote(veId, pools, w);
        vm.stopPrank();
    }
}
