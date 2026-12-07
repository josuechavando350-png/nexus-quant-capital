// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

// SUPERHUNTER v2 suite (adapted from harness/Plantilla.t.sol) for TrailsRouter/TrailsRouterShim.
// The generated HandlerTrailsRouter only sends empty calldata, so the realistic flows are written by hand here.
import {Test} from "forge-std/Test.sol";
import {TrailsRouter} from "src/TrailsRouter.sol";
import {TrailsRouterShim} from "src/TrailsRouterShim.sol";
import {IMulticall3} from "src/interfaces/IMulticall3.sol";
import {
    Multicall3Canon, MiniSequenceWallet, PlainToken, LiFiLikeBridge, SupplyTarget
} from "test/nexus/NexusSupport.sol";

contract FlowsHandler is Test {
    bytes32 constant PLACEHOLDER = 0xdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef;
    address constant TESTIGO = address(0x7E571C0); // the end user: never acts, only receives
    address public constant ATACANTE = address(0xA7AC4E7E);

    TrailsRouter public router;
    TrailsRouterShim public shim;
    PlainToken public usdc;
    address public feeCollector = address(0xFEEC);
    SupplyTarget public target;

    uint256 public minted;
    uint256 public quotedFees;
    uint256 public flows;
    uint256 public nonce;
    mapping(string => uint256) public exitos;

    constructor() {
        router = new TrailsRouter();
        shim = new TrailsRouterShim(address(router));
        usdc = new PlainToken("USDC");
        target = new SupplyTarget(address(usdc));
    }

    function _rango(uint256 x, uint256 lo, uint256 hi) internal pure returns (uint256) {
        return lo + (x % (hi - lo + 1));
    }

    /// Origin flow from FLOW.md: [approve router] -> shim(pull*AndExecute(LiFi-like swap+bridge))
    /// -> validateOpHashAndSweep(fee) -> refundAndSweep (onlyFallback).
    function h_origen(uint256 sAmt, uint256 sFee, uint256 sLeft, uint256 sExcess, bool exactPull, bool failBridge)
        external
    {
        uint256 amount = _rango(sAmt, 1e6, 1e12);
        uint256 fee = _rango(sFee, 0, amount / 50);
        uint256 leftBps = _rango(sLeft, 0, 100);
        uint256 nativeFee = 0.001 ether;
        uint256 excess = _rango(sExcess, 0, 0.001 ether);
        LiFiLikeBridge bridge = new LiFiLikeBridge(failBridge ? type(uint128).max : nativeFee, leftBps);

        MiniSequenceWallet w = new MiniSequenceWallet();
        usdc.mint(address(w), amount + fee);
        minted += amount + fee;
        quotedFees += fee;
        vm.deal(address(w), nativeFee + excess);

        IMulticall3.Call3Value[] memory mc = new IMulticall3.Call3Value[](2);
        mc[0] = IMulticall3.Call3Value(
            address(usdc), false, 0, abi.encodeWithSignature("approve(address,uint256)", address(bridge), amount)
        );
        mc[1] = IMulticall3.Call3Value(
            address(bridge),
            false,
            nativeFee + excess,
            abi.encodeCall(LiFiLikeBridge.swapAndStartBridgeTokens, (address(usdc), amount, TESTIGO))
        );
        bytes memory mcData = abi.encodeCall(IMulticall3.aggregate3Value, (mc));
        bytes memory inner = exactPull
            ? abi.encodeCall(TrailsRouter.pullAmountAndExecute, (address(usdc), amount, mcData))
            : abi.encodeCall(TrailsRouter.pullAndExecute, (address(usdc), mcData));

        MiniSequenceWallet.Call[] memory calls = new MiniSequenceWallet.Call[](4);
        calls[0] = MiniSequenceWallet.Call(
            address(usdc), 0, abi.encodeWithSignature("approve(address,uint256)", address(router), amount + fee), false, false, 1
        );
        calls[1] = MiniSequenceWallet.Call(address(shim), 0, abi.encode(inner, nativeFee + excess), true, false, 0);
        calls[2] = MiniSequenceWallet.Call(
            address(router),
            0,
            abi.encodeCall(TrailsRouter.validateOpHashAndSweep, (bytes32(0), address(usdc), feeCollector)),
            true,
            false,
            0
        );
        // refund the deposit (amount); the fee part goes to the collector even on failure (FLOW.md #5)
        calls[3] = MiniSequenceWallet.Call(
            address(router),
            0,
            abi.encodeCall(TrailsRouter.refundAndSweep, (address(usdc), TESTIGO, amount, feeCollector)),
            true,
            true,
            0
        );
        w.execute(keccak256(abi.encode("op", nonce++)), calls);
        flows++;
        exitos["origen"]++;
    }

    /// Destination flow: delegated injectAndCall(supply onBehalfOf TESTIGO) + sweep(TESTIGO) on the main path.
    function h_destino(uint256 sAmt, bool failTarget) external {
        uint256 amount = _rango(sAmt, 1, 1e12);
        MiniSequenceWallet w = new MiniSequenceWallet();
        usdc.mint(address(w), amount);
        minted += amount;
        bytes memory callData = abi.encodeCall(SupplyTarget.supply, (uint256(PLACEHOLDER), TESTIGO));
        address tgt = failTarget ? address(usdc) : address(target); // usdc has no supply() -> reverts
        MiniSequenceWallet.Call[] memory calls = new MiniSequenceWallet.Call[](2);
        calls[0] = MiniSequenceWallet.Call(
            address(router),
            0,
            abi.encodeCall(TrailsRouter.injectAndCall, (address(usdc), tgt, callData, 4, PLACEHOLDER)),
            true,
            false,
            0
        );
        calls[1] = MiniSequenceWallet.Call(
            address(router), 0, abi.encodeCall(TrailsRouter.sweep, (address(usdc), TESTIGO)), true, false, 0
        );
        w.execute(keccak256(abi.encode("dest", nonce++)), calls);
        exitos["destino"]++;
    }

    /// Third party with no stake in any intent.
    function h_atacante(uint256 s) external {
        uint256 bal = usdc.balanceOf(address(router));
        if (s % 2 == 0 && bal > 0) {
            IMulticall3.Call3Value[] memory mc = new IMulticall3.Call3Value[](1);
            mc[0] = IMulticall3.Call3Value(
                address(usdc), false, 0, abi.encodeWithSignature("transfer(address,uint256)", ATACANTE, bal)
            );
            vm.prank(ATACANTE);
            try router.execute(abi.encodeCall(IMulticall3.aggregate3Value, (mc))) {
                exitos["atacante_execute"]++;
            } catch {}
        } else if (address(router).balance > 0) {
            vm.prank(ATACANTE);
            try router.injectAndCall(address(0), ATACANTE, "", 0, bytes32(0)) {
                exitos["atacante_inject"]++;
            } catch {}
        }
    }
}

contract RouterFlowsFuzz is Test {
    FlowsHandler h;

    function setUp() public {
        vm.etch(0xcA11bde05977b3631167028862bE2a173976CA11, address(new Multicall3Canon()).code);
        h = new FlowsHandler();
        targetContract(address(h));
    }

    /// Nobody who is not party to an intent may end up with value from it.
    function invariant_tercero_no_gana() public view {
        assertEq(h.usdc().balanceOf(h.ATACANTE()), 0, "un tercero se llevo tokens de los flujos");
        assertEq(h.ATACANTE().balance, 0, "un tercero se llevo nativo de los flujos");
    }

    /// The router is meant to be stateless: nothing may remain in it after a flow.
    function invariant_router_sin_saldo() public view {
        assertEq(h.usdc().balanceOf(address(h.router())), 0, "quedaron tokens en el router");
        assertEq(address(h.router()).balance, 0, "quedo nativo en el router");
    }

    /// Fees collected never exceed the quoted fees.
    function invariant_fee_no_excede() public view {
        assertLe(h.usdc().balanceOf(h.feeCollector()), h.quotedFees(), "fee mayor a lo cotizado");
    }
}
