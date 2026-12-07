// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

import {LaunchpadTestBase} from "../c4-poc/LaunchpadTestBase.sol";
import {ILaunchpad} from "contracts/launchpad/interfaces/ILaunchpad.sol";
import {LaunchToken} from "contracts/launchpad/LaunchToken.sol";
import {Distributor} from "contracts/launchpad/Distributor.sol";
import {GTELaunchpadV2PairFactory} from "contracts/launchpad/uniswap/GTELaunchpadV2PairFactory.sol";
import {GTELaunchpadV2Pair} from "contracts/launchpad/uniswap/GTELaunchpadV2Pair.sol";
import {ERC20Harness} from "../harnesses/ERC20Harness.sol";

contract NexusLaunchpad is LaunchpadTestBase {
    address trader = makeAddr("trader");
    address friend = makeAddr("friend");

    function _graduate(address buyer) internal {
        uint256 remaining = BONDING_SUPPLY - curve.baseSoldFromCurve(token);
        quoteToken.mint(buyer, 1e40);
        vm.startPrank(buyer);
        quoteToken.approve(address(launchpad), type(uint256).max);
        launchpad.buy(
            ILaunchpad.BuyData({
                account: buyer,
                token: token,
                recipient: buyer,
                amountOutBase: remaining,
                maxAmountInQuote: type(uint256).max
            })
        );
        vm.stopPrank();
        assertTrue(LaunchToken(token).unlocked(), "graduated");
    }

    /// @dev builds the launchpad fee pair exactly as the launchpad would with the in-scope factory
    function _feePair() internal returns (GTELaunchpadV2Pair pair) {
        GTELaunchpadV2PairFactory f =
            new GTELaunchpadV2PairFactory(owner, address(launchpad), address(launchpadLPVault), distributor);
        vm.prank(address(launchpad));
        pair = GTELaunchpadV2Pair(f.createPair(token, address(quoteToken)));

        // seed liquidity with the 200M locked base and some quote (mock router holds what addLiquidity pulled)
        uint256 baseLiq = LaunchToken(token).balanceOf(address(uniV2Router));
        vm.prank(address(uniV2Router));
        LaunchToken(token).transfer(address(pair), baseLiq);
        quoteToken.mint(address(pair), 100 ether);
        pair.mint(address(launchpadLPVault));
    }

    function _swapQuoteForBase(GTELaunchpadV2Pair pair, address who, uint256 quoteIn) internal {
        quoteToken.mint(who, quoteIn);
        (uint112 r0, uint112 r1,) = pair.getReserves();
        bool quoteIs0 = pair.token0() == address(quoteToken);
        (uint256 rIn, uint256 rOut) = quoteIs0 ? (uint256(r0), uint256(r1)) : (uint256(r1), uint256(r0));
        uint256 out = (quoteIn * 997 * rOut) / (rIn * 1000 + quoteIn * 997) / 2;
        vm.startPrank(who);
        quoteToken.transfer(address(pair), quoteIn);
        if (quoteIs0) pair.swap(0, out, who, "");
        else pair.swap(out, 0, who, "");
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
      N-L1: rewards owed to a bonder are paid to the Launchpad (not
      the bonder) whenever its stake changes; they are stuck there
    //////////////////////////////////////////////////////////////*/
    function test_NL1_rewards_sent_to_launchpad() external {
        _graduate(user);
        GTELaunchpadV2Pair pair = _feePair();

        // trading generates launchpad fees for bonders
        vm.warp(block.timestamp + 10);
        _swapQuoteForBase(pair, trader, 10 ether);
        vm.warp(block.timestamp + 10);
        _swapQuoteForBase(pair, trader, 10 ether); // first update in new block distributes accrued fees

        (, uint256 pendingQuote) = Distributor(distributor).getPendingRewards(token, user);
        assertGt(pendingQuote, 0, "user has rewards");
        emit log_named_uint("user pending quote rewards", pendingQuote);

        uint256 lpBefore = quoteToken.balanceOf(address(launchpad));
        uint256 userBefore = quoteToken.balanceOf(user);

        // user moves part of its tokens (sell / transfer) -> unstake pays the rewards to msg.sender = launchpad
        uint256 bal = LaunchToken(token).balanceOf(user);
        vm.prank(user);
        LaunchToken(token).transfer(friend, bal / 2);

        uint256 toLaunchpad = quoteToken.balanceOf(address(launchpad)) - lpBefore;
        emit log_named_uint("quote rewards sent to the Launchpad", toLaunchpad);
        assertEq(toLaunchpad, pendingQuote, "all user rewards went to the launchpad");
        assertEq(quoteToken.balanceOf(user), userBefore, "user received nothing");
        (, uint256 pendingAfter) = Distributor(distributor).getPendingRewards(token, user);
        assertEq(pendingAfter, 0, "rewards are gone for the user");
    }

    /*//////////////////////////////////////////////////////////////
      N-L2: once every bonding share is gone after graduation, every
      swap on the fee pair reverts (Distributor.addRewards reverts)
    //////////////////////////////////////////////////////////////*/
    function test_NL2_pair_bricked_when_no_shares() external {
        _graduate(user);
        GTELaunchpadV2Pair pair = _feePair();

        vm.warp(block.timestamp + 10);
        _swapQuoteForBase(pair, trader, 1 ether); // works while shares exist

        // the (only) bonder moves its tokens -> totalShares == 0
        uint256 bal = LaunchToken(token).balanceOf(user);
        vm.prank(user);
        LaunchToken(token).transfer(friend, bal);
        assertEq(Distributor(distributor).getRewardsPoolData(token).totalShares, 0);

        // any later swap reverts
        vm.warp(block.timestamp + 10);
        quoteToken.mint(trader, 1 ether);
        vm.startPrank(trader);
        quoteToken.transfer(address(pair), 1 ether);
        bool quoteIs0 = pair.token0() == address(quoteToken);
        vm.expectRevert(Distributor.NoSharesToIncentivize.selector);
        if (quoteIs0) pair.swap(0, 1e18, trader, "");
        else pair.swap(1e18, 0, trader, "");
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
      N-L3: anyone can pre-create the pair in the permissionless
      factory -> graduation reverts forever
    //////////////////////////////////////////////////////////////*/
    function _useGteFactory() internal {
        // replace the factory code at the router's factory address with the in-scope GTE factory
        GTELaunchpadV2PairFactory f =
            new GTELaunchpadV2PairFactory(owner, address(launchpad), address(launchpadLPVault), distributor);
        vm.etch(uniV2Router.factory(), address(f).code);
    }

    function test_NL3_graduation_control() external {
        _useGteFactory();
        _graduate(user);
    }

    function test_NL3_graduation_dos_by_precreated_pair() external {
        _useGteFactory();
        // even with the correct init code hash configured by the owner
        vm.prank(owner);
        launchpad.updateInitCodeHash(abi.encodePacked(keccak256(type(GTELaunchpadV2Pair).creationCode)));
        // attacker creates the pair first (anyone can)
        vm.prank(makeAddr("attacker"));
        GTELaunchpadV2PairFactory(uniV2Router.factory()).createPair(token, address(quoteToken));

        uint256 remaining = BONDING_SUPPLY - curve.baseSoldFromCurve(token);
        quoteToken.mint(user, 1e40);
        vm.startPrank(user);
        quoteToken.approve(address(launchpad), type(uint256).max);
        vm.expectRevert();
        launchpad.buy(
            ILaunchpad.BuyData({
                account: user,
                token: token,
                recipient: user,
                amountOutBase: remaining,
                maxAmountInQuote: type(uint256).max
            })
        );
        vm.stopPrank();
        assertFalse(LaunchToken(token).unlocked(), "token can never graduate");
    }

    /*//////////////////////////////////////////////////////////////
      N-L4: PRECISION_FACTOR = 1e12 is far too small for shares in
      wei (up to 8e26): quote fees below totalShares/1e12 per update
      are credited as 0 and stay locked in the Distributor
    //////////////////////////////////////////////////////////////*/
    function test_NL4_quote_rewards_rounded_to_zero() external {
        _graduate(user);
        GTELaunchpadV2Pair pair = _feePair();

        uint256 distBefore = quoteToken.balanceOf(distributor);
        vm.warp(block.timestamp + 10);
        _swapQuoteForBase(pair, trader, 0.5 ether); // launchpad fee = 0.0005 quote
        vm.warp(block.timestamp + 10);
        _swapQuoteForBase(pair, trader, 1e12); // first update of the block distributes the accrued fee

        uint256 received = quoteToken.balanceOf(distributor) - distBefore;
        emit log_named_uint("quote fees paid into the Distributor", received);
        emit log_named_uint("totalShares", Distributor(distributor).getRewardsPoolData(token).totalShares);
        assertGt(received, 4e14);

        // force the pool to update (any stake change); user claims
        vm.prank(user);
        (, uint256 claimedQuote) = Distributor(distributor).claimRewards(token);
        emit log_named_uint("quote rewards the only bonder can claim", claimedQuote);
        assertEq(claimedQuote, 0, "all quote fees rounded to zero");
        assertEq(Distributor(distributor).getRewardsPoolData(token).accQuoteRewardPerShare, 0);

        // and they cannot be recovered: totalPendingRewards still counts them
        vm.prank(address(this));
        vm.expectRevert(Distributor.SkimOverflow.selector);
        Distributor(distributor).skimExcessRewards(address(quoteToken), 1);
    }
}
