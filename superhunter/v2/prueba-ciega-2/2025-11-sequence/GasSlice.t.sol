// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {TrailsRouter} from "src/TrailsRouter.sol";
import {IMulticall3} from "src/interfaces/IMulticall3.sol";
import {Multicall3Canon} from "test/nexus/NexusSupport.sol";

contract Sink {
    fallback() external payable {}
}

contract GasSliceTest is Test {
    function test_gas_validateRouterCall() public {
        vm.etch(0xcA11bde05977b3631167028862bE2a173976CA11, address(new Multicall3Canon()).code);
        TrailsRouter router = new TrailsRouter();
        Sink sink = new Sink();
        uint256[3] memory sizes = [uint256(1_000), 10_000, 30_000];
        for (uint256 k; k < 3; k++) {
            IMulticall3.Call3Value[] memory mc = new IMulticall3.Call3Value[](1);
            mc[0] = IMulticall3.Call3Value(address(sink), false, 0, new bytes(sizes[k]));
            bytes memory d = abi.encodeCall(IMulticall3.aggregate3Value, (mc));
            uint256 g = gasleft();
            router.execute(d);
            console.log("calldata bytes", d.length, "gas", g - gasleft());
        }
    }
}
