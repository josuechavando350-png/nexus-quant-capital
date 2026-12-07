// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "src/Float128.sol";
import {Ln} from "src/Ln.sol";

/// Differential runner (NEXUS blind review). Reads "op a b" lines from DIFF_IN, writes one result line per
/// input to DIFF_OUT. Results: "R <uint>" (normal return), "X" (revert), "S" (call returned no data, e.g. stop()).
/// ops: 0 add, 1 sub, 2 mul, 3 div, 4 divL, 5 sqrt, 6 ln, 7 lt, 8 le, 9 gt, 10 ge, 11 eq, 12 toPackedFloat(int,int)
contract DiffRunner is Test {
    using Float128 for packedFloat;

    function doOp(uint op, uint a, uint b) external returns (uint r) {
        packedFloat A = packedFloat.wrap(a);
        packedFloat B = packedFloat.wrap(b);
        if (op == 0) return packedFloat.unwrap(A.add(B));
        if (op == 1) return packedFloat.unwrap(A.sub(B));
        if (op == 2) return packedFloat.unwrap(A.mul(B));
        if (op == 3) return packedFloat.unwrap(A.div(B));
        if (op == 4) return packedFloat.unwrap(A.divL(B));
        if (op == 5) return packedFloat.unwrap(A.sqrt());
        if (op == 6) return packedFloat.unwrap(Ln.ln(A));
        if (op == 7) return A.lt(B) ? 1 : 0;
        if (op == 8) return A.le(B) ? 1 : 0;
        if (op == 9) return A.gt(B) ? 1 : 0;
        if (op == 10) return A.ge(B) ? 1 : 0;
        if (op == 11) return A.eq(B) ? 1 : 0;
        if (op == 12) return packedFloat.unwrap(Float128.toPackedFloat(int(a), int(b)));
        revert("bad op");
    }

    function test_diff_run() public {
        string memory inPath = vm.envString("DIFF_IN");
        string memory outPath = vm.envString("DIFF_OUT");
        while (true) {
            uint fmp;
            assembly {
                fmp := mload(0x40)
            }
            string memory line = vm.readLine(inPath);
            if (bytes(line).length == 0) break;
            string[] memory parts = vm.split(line, " ");
            uint op = vm.parseUint(parts[0]);
            uint a;
            uint b;
            if (op == 12) {
                a = uint(vm.parseInt(parts[1]));
                b = uint(vm.parseInt(parts[2]));
            } else {
                a = vm.parseUint(parts[1]);
                b = vm.parseUint(parts[2]);
            }
            (bool ok, bytes memory ret) = address(this).call(abi.encodeCall(this.doOp, (op, a, b)));
            string memory outLine;
            if (!ok) outLine = "X";
            else if (ret.length < 32) outLine = "S";
            else outLine = string.concat("R ", vm.toString(abi.decode(ret, (uint))));
            vm.writeLine(outPath, outLine);
            assembly {
                mstore(0x40, fmp)
            }
        }
    }
}
