// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {TrailsRouter} from "src/TrailsRouter.sol";
import {TrailsRouterShim} from "src/TrailsRouterShim.sol";
import {
    Multicall3Canon, MiniSequenceWallet, PlainToken, FeeOnTransferToken, SupplyTarget
} from "test/nexus/NexusSupport.sol";

/// N-02: injectSweepAndCall injects the *pre-transfer* balance of msg.sender instead of what the router
/// actually received, so with fee-on-transfer tokens (README focus item) the target call always reverts.
contract InjectSweepFoTTest is Test {
    bytes32 constant PLACEHOLDER = 0xdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef;

    TrailsRouter router;
    TrailsRouterShim shim;
    MiniSequenceWallet wallet;
    address user = makeAddr("user");

    function setUp() public {
        vm.etch(0xcA11bde05977b3631167028862bE2a173976CA11, address(new Multicall3Canon()).code);
        router = new TrailsRouter();
        shim = new TrailsRouterShim(address(router));
        wallet = new MiniSequenceWallet();
    }

    function _run(address token, SupplyTarget target) internal {
        bytes memory callData = abi.encodeCall(SupplyTarget.supply, (uint256(PLACEHOLDER), user));
        bytes memory inner =
            abi.encodeCall(TrailsRouter.injectSweepAndCall, (token, address(target), callData, 4, PLACEHOLDER));
        MiniSequenceWallet.Call[] memory calls = new MiniSequenceWallet.Call[](3);
        calls[0] = MiniSequenceWallet.Call(
            token, 0, abi.encodeWithSignature("approve(address,uint256)", address(router), type(uint256).max), false, false, 1
        );
        calls[1] = MiniSequenceWallet.Call(address(shim), 0, abi.encode(inner, uint256(0)), true, false, 0);
        // destination-style refund: sweep(user) on the main path
        calls[2] = MiniSequenceWallet.Call(
            address(router), 0, abi.encodeCall(TrailsRouter.sweep, (token, user)), true, false, 0
        );
        wallet.execute(keccak256("op"), calls);
    }

    function test_N02_standardToken_works() public {
        PlainToken t = new PlainToken("USDC");
        SupplyTarget target = new SupplyTarget(address(t));
        t.mint(address(wallet), 1000e18);
        _run(address(t), target);
        assertEq(target.supplied(user), 1000e18);
    }

    function test_N02_feeOnTransfer_alwaysFails() public {
        FeeOnTransferToken t = new FeeOnTransferToken();
        SupplyTarget target = new SupplyTarget(address(t));
        t.mint(address(wallet), 1000e18);
        _run(address(t), target);
        // the protocol action never happens; the user only gets the tokens back through the sweep (minus fee)
        assertEq(target.supplied(user), 0, "action failed");
        assertEq(t.balanceOf(user), 990e18);

        // root cause, isolated: router gets 990 but approves/injects 1000 -> target pull reverts
        t.mint(address(this), 1000e18);
        t.approve(address(router), type(uint256).max);
        bytes memory callData = abi.encodeCall(SupplyTarget.supply, (uint256(PLACEHOLDER), user));
        vm.expectRevert();
        router.injectSweepAndCall(address(t), address(target), callData, 4, PLACEHOLDER);
    }
}
