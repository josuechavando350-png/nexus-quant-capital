import json, sys
art_dir, out = sys.argv[1], sys.argv[2]
names = {"FACTORY": "UniswapV3Factory.json", "NPM": "NonfungiblePositionManager.json", "ROUTER02": "SwapRouter02.json"}
lines = ["// SPDX-License-Identifier: MIT", "pragma solidity ^0.8.30;", "",
         "/// @dev Creation bytecode copied verbatim from the official npm artifacts:",
         "///      @uniswap/v3-core@1.0.1, @uniswap/v3-periphery@1.4.4, @uniswap/swap-router-contracts@1.3.1",
         "library UniV3Bytecode {"]
for k, f in names.items():
    b = json.load(open(f"{art_dir}/{f}"))["bytecode"]
    assert "__" not in b, f"unlinked library in {f}"
    lines.append(f'    function {k}() internal pure returns (bytes memory) {{ return hex"{b[2:]}"; }}')
lines.append("}")
open(out, "w").write("\n".join(lines) + "\n")
print("ok")
