// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IDelegatedExtension} from "wallet-contracts-v3/modules/interfaces/IDelegatedExtension.sol";

/// @notice Byte-for-byte logic copy of the canonical Multicall3.aggregate3Value
///         (mds1/multicall, deployed at 0xcA11bde05977b3631167028862bE2a173976CA11).
contract Multicall3Canon {
    struct Call3Value {
        address target;
        bool allowFailure;
        uint256 value;
        bytes callData;
    }

    struct Result {
        bool success;
        bytes returnData;
    }

    function aggregate3Value(Call3Value[] calldata calls) public payable returns (Result[] memory returnData) {
        uint256 valAccumulator;
        uint256 length = calls.length;
        returnData = new Result[](length);
        Call3Value calldata calli;
        for (uint256 i = 0; i < length;) {
            Result memory result = returnData[i];
            calli = calls[i];
            uint256 val = calli.value;
            unchecked {
                valAccumulator += val;
            }
            (result.success, result.returnData) = calli.target.call{value: val}(calli.callData);
            assembly {
                if iszero(or(calldataload(add(calli, 0x20)), mload(result))) {
                    mstore(0x00, 0x08c379a000000000000000000000000000000000000000000000000000000000)
                    mstore(0x04, 0x0000000000000000000000000000000000000000000000000000000000000020)
                    mstore(0x24, 0x0000000000000000000000000000000000000000000000000000000000000017)
                    mstore(0x44, 0x4d756c746963616c6c333a2063616c6c206661696c6564000000000000000000)
                    revert(0x00, 0x84)
                }
            }
            unchecked {
                ++i;
            }
        }
        require(msg.value == valAccumulator, "Multicall3: value mismatch");
    }
}

/// @notice Minimal replica of Sequence v3 `Calls._execute` semantics (wallet-contracts-v3/src/modules/Calls.sol):
///         delegateCall -> handleSequenceDelegateCall(opHash, startingGas, i, numCalls, space, data),
///         onlyFallback skipping, and IGNORE / REVERT / ABORT behaviors. Auth is out of scope and omitted.
contract MiniSequenceWallet {
    uint256 constant IGNORE = 0;
    uint256 constant REVERT = 1;
    uint256 constant ABORT = 2;

    struct Call {
        address to;
        uint256 value;
        bytes data;
        bool delegateCall;
        bool onlyFallback;
        uint256 behaviorOnError;
    }

    event CallSucceeded(bytes32 opHash, uint256 index);
    event CallFailed(bytes32 opHash, uint256 index, bytes returnData);
    event CallSkipped(bytes32 opHash, uint256 index);

    receive() external payable {}

    function execute(bytes32 opHash, Call[] calldata calls) external payable {
        bool errorFlag = false;
        uint256 numCalls = calls.length;
        for (uint256 i = 0; i < numCalls; i++) {
            Call calldata c = calls[i];
            if (c.onlyFallback && !errorFlag) {
                emit CallSkipped(opHash, i);
                continue;
            }
            errorFlag = false;
            bool success;
            bytes memory ret;
            if (c.delegateCall) {
                (success, ret) = c.to.delegatecall(
                    abi.encodeWithSelector(
                        IDelegatedExtension.handleSequenceDelegateCall.selector, opHash, gasleft(), i, numCalls, 0, c.data
                    )
                );
            } else {
                (success, ret) = c.to.call{value: c.value}(c.data);
            }
            if (!success) {
                if (c.behaviorOnError == IGNORE) {
                    errorFlag = true;
                    emit CallFailed(opHash, i, ret);
                    continue;
                }
                if (c.behaviorOnError == REVERT) {
                    assembly {
                        revert(add(ret, 32), mload(ret))
                    }
                }
                break;
            }
            emit CallSucceeded(opHash, i);
        }
    }
}

contract PlainToken is ERC20 {
    constructor(string memory n) ERC20(n, n) {}

    function mint(address to, uint256 amt) external {
        _mint(to, amt);
    }
}

/// @notice Token that charges a 1% fee on every transfer (fee-on-transfer token).
contract FeeOnTransferToken is ERC20 {
    constructor() ERC20("FOT", "FOT") {}

    function mint(address to, uint256 amt) external {
        _mint(to, amt);
    }

    function _update(address from, address to, uint256 value) internal override {
        if (from != address(0) && to != address(0)) {
            uint256 fee = value / 100;
            super._update(from, address(0xFEE), fee);
            super._update(from, to, value - fee);
        } else {
            super._update(from, to, value);
        }
    }
}

/// @notice Stand-in for a LiFi facet `swapAndStartBridgeTokensVia...`: it pulls `amountIn` from msg.sender,
///         "swaps" leaving positive-slippage leftovers, and - exactly like LiFi's
///         `_depositAndSwap(..., payable(msg.sender))` + `refundExcessNative(payable(msg.sender))`
///         (lib/contracts/src/Helpers/SwapperV2.sol, Facets/AcrossFacetV4.sol) - refunds leftovers
///         and excess native to msg.sender.
contract LiFiLikeBridge {
    uint256 public nativeFee;
    uint256 public leftoverBps; // portion of amountIn returned as leftover

    constructor(uint256 _nativeFee, uint256 _leftoverBps) {
        nativeFee = _nativeFee;
        leftoverBps = _leftoverBps;
    }

    function swapAndStartBridgeTokens(address tokenIn, uint256 amountIn, address /*receiverOnDest*/ ) external payable {
        require(msg.value >= nativeFee, "fee");
        IERC20(tokenIn).transferFrom(msg.sender, address(this), amountIn);
        uint256 leftover = amountIn * leftoverBps / 10_000;
        // noLeftovers(_swaps, payable(msg.sender))
        if (leftover > 0) IERC20(tokenIn).transfer(msg.sender, leftover);
        // refundExcessNative(payable(msg.sender))
        if (msg.value > nativeFee) {
            (bool ok,) = payable(msg.sender).call{value: msg.value - nativeFee}("");
            require(ok, "refund");
        }
    }
}

/// @notice Simple destination protocol that pulls `amount` of `token` from msg.sender (Aave-like supply).
contract SupplyTarget {
    IERC20 public immutable token;
    mapping(address => uint256) public supplied;

    constructor(address t) {
        token = IERC20(t);
    }

    function supply(uint256 amount, address onBehalfOf) external {
        token.transferFrom(msg.sender, address(this), amount);
        supplied[onBehalfOf] += amount;
    }
}

/// @notice ERC20 with USDT's approve rule: changing a non-zero allowance to another non-zero value reverts.
contract TetherLikeToken is ERC20 {
    constructor() ERC20("USDT", "USDT") {}

    function mint(address to, uint256 amt) external {
        _mint(to, amt);
    }

    function approve(address spender, uint256 value) public override returns (bool) {
        require(!((value != 0) && (allowance(msg.sender, spender) != 0)), "USDT: approve");
        return super.approve(spender, value);
    }
}
