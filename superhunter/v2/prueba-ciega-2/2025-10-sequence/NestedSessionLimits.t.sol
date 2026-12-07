// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.27;

import { NexusSeqBase } from "./NexusSeqBase.sol";
import { Vm } from "forge-std/Test.sol";

import { Stage1Module } from "src/Stage1Module.sol";
import { SessionErrors, SessionManager } from "src/extensions/sessions/SessionManager.sol";
import {
  ParameterOperation, ParameterRule, Permission, UsageLimit
} from "src/extensions/sessions/explicit/Permission.sol";
import { Payload } from "src/modules/Payload.sol";
import { MockERC20 } from "test/mocks/MockERC20.sol";

/// @notice Candidate: SessionManager identifies the wallet as `msg.sender`. When the wallet that owns the
/// session configuration (C) is a nested sapient signer of another wallet (P) -- the path implemented by
/// BaseAuth.recoverSapientSignature -- the limits are READ for C but the mandatory incrementUsageLimit call
/// is EXECUTED (and stored) by P. The cumulative limit therefore never accumulates.
contract NexusNestedSessionLimitsTest is NexusSeqBase {

  SessionManager sessionManager;
  MockERC20 token;
  Vm.Wallet sk;
  Vm.Wallet ownerC;
  address identity = makeAddr("identity");
  address thief = makeAddr("thief");

  Stage1Module child;
  Stage1Module parent;
  bytes cfg;
  Permission perm;

  function setUp() public {
    _deployCore();
    sessionManager = new SessionManager();
    token = new MockERC20();
    sk = vm.createWallet("session-key");
    ownerC = vm.createWallet("owner-child");

    // permission: token.transfer(*, amount) with cumulative amount <= 100
    ParameterRule[] memory rules = new ParameterRule[](1);
    rules[0] = ParameterRule({
      cumulative: true,
      operation: ParameterOperation.LESS_THAN_OR_EQUAL,
      value: bytes32(uint256(100 ether)),
      offset: 36,
      mask: bytes32(type(uint256).max)
    });
    perm.target = address(token);
    perm.rules.push(rules[0]);

    bytes memory permNode = abi.encodePacked(
      uint8(0x00),
      sk.addr,
      uint256(0),
      uint256(0),
      uint64(0),
      uint8(1),
      address(token),
      uint8(1),
      uint8((uint8(ParameterOperation.LESS_THAN_OR_EQUAL) << 1) | 1),
      bytes32(uint256(100 ether)),
      uint256(36),
      bytes32(type(uint256).max)
    );
    cfg = abi.encodePacked(permNode, uint8(0x40), identity);
    bytes32 sessImage = _h(keccak256(permNode), keccak256(abi.encodePacked(uint8(4), identity)));

    // child wallet C: sessions + owner
    bytes32 rootC = _h(_leafSapient(address(sessionManager), 1, sessImage), _leafSigner(ownerC.addr, 1));
    child = Stage1Module(payable(factory.deploy(address(module), _imageHash(rootC, 1, 0, address(0)))));

    // parent wallet P: controlled by C as a (full payload) sapient signer -> BaseAuth.recoverSapientSignature
    bytes32 rootP = _leafSapient(address(child), 1, bytes32(uint256(1)));
    parent = Stage1Module(payable(factory.deploy(address(module), _imageHash(rootP, 1, 0, address(0)))));

    token.transfer(address(parent), 1000 ether);
  }

  function _callHash(Payload.Decoded memory d, uint256 idx) internal view returns (bytes32) {
    return keccak256(abi.encodePacked(block.chainid, d.space, d.nonce, idx, Payload.hashCall(d.calls[idx])));
  }

  function _spend100(uint8 nonce) internal {
    _spend(nonce, 100 ether, true);
  }

  function _spend(uint8 nonce, uint256 expectedUsage, bool viaParent) internal {
    bytes32 usageHash = keccak256(abi.encode(sk.addr, perm, uint256(0)));
    UsageLimit[] memory lim = new UsageLimit[](1);
    // the session manager reads the usage of the CHILD (always 0), so it always expects "100"
    lim[0] = UsageLimit({ usageHash: usageHash, usageAmount: expectedUsage });

    Payload.Decoded memory d;
    d.kind = Payload.KIND_TRANSACTIONS;
    d.nonce = nonce;
    d.calls = new Payload.Call[](2);
    d.calls[0].to = address(sessionManager);
    d.calls[0].data = abi.encodeWithSelector(sessionManager.incrementUsageLimit.selector, lim);
    d.calls[0].behaviorOnError = 1;
    d.calls[1].to = address(token);
    d.calls[1].data = abi.encodeWithSelector(MockERC20.transfer.selector, thief, 100 ether);
    d.calls[1].behaviorOnError = 1;

    bytes memory sessionSig = abi.encodePacked(
      uint24(cfg.length), cfg, uint8(0), uint8(0), _sign(sk, _callHash(d, 0)), uint8(0), _sign(sk, _callHash(d, 1))
    );
    bytes memory sigC = abi.encodePacked(
      uint8(0x00), uint8(1), _sapientPart(address(sessionManager), 1, sessionSig), _addressPart(ownerC.addr, 1)
    );
    bytes memory sigP = abi.encodePacked(uint8(0x00), uint8(1), _sapientPart(address(child), 1, sigC));

    bytes memory packed = abi.encodePacked(
      uint8(0x03),
      nonce,
      uint8(2),
      uint8(0x44),
      address(sessionManager),
      uint24(d.calls[0].data.length),
      d.calls[0].data,
      uint8(0x44),
      address(token),
      uint24(d.calls[1].data.length),
      d.calls[1].data
    );
    if (viaParent) {
      parent.execute(packed, sigP);
    } else {
      child.execute(packed, sigC);
    }
  }

  /// Control: the same session used directly on the child is capped at 100 in total.
  function test_control_directSession_limitEnforced() public {
    token.transfer(address(child), 1000 ether);
    _spend(0, 100 ether, false);
    // second spend would need usage 200 > 100: rejected with any increment value
    vm.expectRevert(SessionErrors.InvalidPermission.selector);
    _spend(1, 200 ether, false);
    vm.expectRevert(SessionErrors.InvalidPermission.selector);
    _spend(1, 100 ether, false);
    assertEq(token.balanceOf(thief), 100 ether);
  }

  function test_nestedSession_cumulativeLimitNeverAccumulates() public {
    _spend100(0);
    _spend100(1);
    _spend100(2);
    _spend100(3);
    assertEq(token.balanceOf(thief), 400 ether, "cumulative limit of 100 bypassed");
    // usage is recorded under the parent, but read under the child
    bytes32 usageHash = keccak256(abi.encode(sk.addr, perm, uint256(0)));
    assertEq(sessionManager.getLimitUsage(address(parent), usageHash), 100 ether);
    assertEq(sessionManager.getLimitUsage(address(child), usageHash), 0);
  }

}
