// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.27;

// SUPERHUNTER v2 harness: generated handler (HandlerStage1Module) + structured signature actions.
// TESTIGO rule: the wallet's funds (owned by the *current* config, B) never decrease while only
// non-owners act. The attacker holds the key of config A, which the checkpointer already evicted.
import { Test, Vm } from "forge-std/Test.sol";

import { HandlerStage1Module } from "./HandlerStage1Module.sol";
import { NexusSeqBase, SimpleCheckpointer } from "./NexusSeqBase.sol";

import { Stage1Module } from "src/Stage1Module.sol";
import { Payload } from "src/modules/Payload.sol";

contract HandlerWalletFirmas is HandlerStage1Module {

  uint256 internal evictedPk;
  address internal checkpointer;
  mapping(uint256 => uint256) public exitosPorVariante;

  constructor(address wallet, address dueno, uint256 pk, address ckpt) HandlerStage1Module(wallet, dueno, 3) {
    evictedPk = pk;
    checkpointer = ckpt;
  }

  function _sig(bytes32 digest) internal view returns (bytes memory) {
    (uint8 v, bytes32 r, bytes32 s) = vm.sign(evictedPk, digest);
    return abi.encodePacked(r, bytes32(uint256(s) | (v == 28 ? 1 << 255 : 0)));
  }

  /// The evicted signer tries every encoding variant of a signature over a "drain" payload.
  function h_firmaEvictada(uint256 seed, uint256 sMonto) external {
    bool chained = seed & 1 != 0;
    bool topCk = seed & 2 != 0;
    bool partCk = seed & 4 != 0;
    bool noChainId = seed & 8 != 0;

    uint256 nonce = Stage1Module(payable(objetivo)).readNonce(0);
    uint256 amount = _borde(sMonto, 1, objetivo.balance == 0 ? 1 : objetivo.balance);

    Payload.Decoded memory d;
    d.kind = Payload.KIND_TRANSACTIONS;
    d.calls = new Payload.Call[](1);
    d.calls[0].to = ATACANTE;
    d.calls[0].value = amount;
    d.calls[0].behaviorOnError = 1;
    d.nonce = nonce;
    d.noChainId = noChainId;
    bytes32 opHash = Payload.hashFor(d, objetivo);
    bytes memory tree = abi.encodePacked(uint8(1), _sig(opHash));

    // packed payload: space 0, 32-byte nonce, single call with value
    bytes memory packed =
      abi.encodePacked(uint8(0x01 | (7 << 1) | 0x10), uint56(nonce), uint8(0x42), ATACANTE, amount);
    // note: nonce size 7 bytes (bits 1..3 = 7)

    uint8 nc = noChainId ? 0x02 : 0x00;
    bytes memory sig;
    if (!chained) {
      if (topCk) {
        sig = abi.encodePacked(uint8(0x44 | nc), checkpointer, uint24(0), uint8(1), uint8(1), tree);
      } else {
        sig = abi.encodePacked(uint8(0x04 | nc), uint8(1), uint8(1), tree);
      }
    } else {
      bytes memory part;
      if (!topCk && partCk) {
        part = abi.encodePacked(uint8(0x44 | nc), checkpointer, uint8(1), uint8(1), tree);
      } else {
        part = abi.encodePacked(uint8(0x04 | nc), uint8(1), uint8(1), tree);
      }
      if (topCk) {
        sig = abi.encodePacked(uint8(0x41), checkpointer, uint24(0), uint24(part.length), part);
      } else {
        sig = abi.encodePacked(uint8(0x01), uint24(part.length), part);
      }
    }

    vm.prank(ATACANTE);
    (bool ok,) = objetivo.call(abi.encodeWithSignature("execute(bytes,bytes)", packed, sig));
    if (ok) {
      exitos["firmaEvictada"]++;
      exitosPorVariante[seed & 15]++;
    }
  }

}

contract NexusFuzzWalletFirmas is NexusSeqBase {

  HandlerWalletFirmas h;
  SimpleCheckpointer ckpt;
  Stage1Module wallet;
  uint256 valorInicial;

  function setUp() public {
    _deployCore();
    ckpt = new SimpleCheckpointer();
    Vm.Wallet memory oldKey = vm.createWallet("evicted");
    Vm.Wallet memory newKey = vm.createWallet("current");
    bytes32 imageA = _imageHash(_leafSigner(oldKey.addr, 1), 1, 1, address(ckpt));
    bytes32 imageB = _imageHash(_leafSigner(newKey.addr, 1), 1, 2, address(ckpt));
    wallet = Stage1Module(payable(factory.deploy(address(module), imageA)));
    vm.deal(address(wallet), 10 ether);
    ckpt.announce(address(wallet), imageB, 2);

    h = new HandlerWalletFirmas(address(wallet), address(this), oldKey.privateKey, address(ckpt));
    h.agregarMonto(10 ether);
    valorInicial = address(wallet).balance;
    targetContract(address(h));
  }

  /// TESTIGO: the wallet (controlled by config B) never loses funds to non-owners.
  function invariant_testigo_no_pierde() public view {
    assertGe(address(wallet).balance, valorInicial, "la billetera perdio fondos sin firma de la config vigente");
  }


  /// Deterministic sweep of the 16 encoding variants: only "chained, checkpointer inside the last part,
  /// no checkpointer at top level" (with or without noChainId) gets through.
  function test_barridoVariantes() public {
    for (uint256 v = 0; v < 16; v++) {
      uint256 snap = vm.snapshotState();
      h.h_firmaEvictada(v, 1 ether);
      bool drained = address(wallet).balance < valorInicial;
      bool expected = (v & 1 != 0) && (v & 2 == 0) && (v & 4 != 0);
      assertEq(drained, expected, "variante inesperada");
      vm.revertToState(snap);
    }
  }

}
