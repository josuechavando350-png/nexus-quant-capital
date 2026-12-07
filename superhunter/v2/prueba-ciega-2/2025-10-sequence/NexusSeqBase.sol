// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.27;

import { Test, Vm } from "forge-std/Test.sol";

import { Factory } from "src/Factory.sol";
import { Stage1Module } from "src/Stage1Module.sol";
import { Payload } from "src/modules/Payload.sol";
import { ICheckpointer, Snapshot } from "src/modules/interfaces/ICheckpointer.sol";

/// @notice Minimal checkpointer used only by the PoCs (there is no checkpointer implementation in scope).
/// It simply reports, for each wallet, the latest configuration of the state channel.
contract SimpleCheckpointer is ICheckpointer {

  mapping(address => Snapshot) internal snaps;

  function announce(address wallet, bytes32 imageHash, uint256 checkpoint) external {
    snaps[wallet] = Snapshot(imageHash, checkpoint);
  }

  function snapshotFor(address wallet, bytes calldata) external view returns (Snapshot memory) {
    return snaps[wallet];
  }

}

/// @notice Hand-written encoders for the Sequence v3 signature / payload formats (no RPC server needed).
abstract contract NexusSeqBase is Test {

  Factory internal factory;
  Stage1Module internal module;

  function _deployCore() internal {
    factory = new Factory();
    module = new Stage1Module(address(factory), address(0));
  }

  // ---------------- config tree ----------------

  function _leafSigner(address a, uint256 w) internal pure returns (bytes32) {
    return keccak256(abi.encodePacked("Sequence signer:\n", a, w));
  }

  function _leafSapient(address a, uint256 w, bytes32 ih) internal pure returns (bytes32) {
    return keccak256(abi.encodePacked("Sequence sapient config:\n", a, w, ih));
  }

  function _h(bytes32 a, bytes32 b) internal pure returns (bytes32) {
    return keccak256(abi.encodePacked(a, b));
  }

  function _imageHash(
    bytes32 root,
    uint256 threshold,
    uint256 checkpoint,
    address checkpointer
  ) internal pure returns (bytes32) {
    return _h(_h(_h(root, bytes32(threshold)), bytes32(checkpoint)), bytes32(uint256(uint160(checkpointer))));
  }

  // ---------------- signature parts ----------------

  function _sign(Vm.Wallet memory w, bytes32 digest) internal pure returns (bytes memory) {
    (uint8 v, bytes32 r, bytes32 s) = vm.sign(w.privateKey, digest);
    uint256 yParity = v == 28 ? 1 << 255 : 0;
    return abi.encodePacked(r, bytes32(uint256(s) | yParity));
  }

  /// FLAG_SIGNATURE_HASH leaf with an inline weight (1..15)
  function _ecdsaPart(Vm.Wallet memory w, uint8 weight, bytes32 opHash) internal pure returns (bytes memory) {
    return abi.encodePacked(uint8(weight), _sign(w, opHash));
  }

  /// FLAG_ADDRESS leaf (no signature) with an inline weight (1..15)
  function _addressPart(address a, uint8 weight) internal pure returns (bytes memory) {
    return abi.encodePacked(uint8(0x10 | weight), a);
  }

  /// FLAG_SIGNATURE_SAPIENT leaf, weight 1..3, 3-byte signature size
  function _sapientPart(address a, uint8 weight, bytes memory sig) internal pure returns (bytes memory) {
    return abi.encodePacked(uint8(0x90 | (3 << 2) | weight), a, uint24(sig.length), sig);
  }

  // ---------------- packed payloads ----------------

  /// Packs a single call payload in space 0 with a 1-byte nonce
  function _packSingle(Payload.Call memory c, uint8 nonce) internal pure returns (bytes memory) {
    uint8 gflag = 0x01 | (1 << 1) | 0x10; // space 0, nonce size 1, single call
    uint8 cflag = uint8(c.behaviorOnError << 6);
    bytes memory body;
    if (c.value != 0) {
      cflag |= 0x02;
    }
    if (c.data.length != 0) {
      cflag |= 0x04;
    }
    body = abi.encodePacked(cflag, c.to);
    if (c.value != 0) {
      body = abi.encodePacked(body, c.value);
    }
    if (c.data.length != 0) {
      body = abi.encodePacked(body, uint24(c.data.length), c.data);
    }
    return abi.encodePacked(gflag, nonce, body);
  }

  function _decodedSingle(Payload.Call memory c, uint256 nonce) internal pure returns (Payload.Decoded memory d) {
    d.kind = Payload.KIND_TRANSACTIONS;
    d.calls = new Payload.Call[](1);
    d.calls[0] = c;
    d.space = 0;
    d.nonce = nonce;
  }

}
