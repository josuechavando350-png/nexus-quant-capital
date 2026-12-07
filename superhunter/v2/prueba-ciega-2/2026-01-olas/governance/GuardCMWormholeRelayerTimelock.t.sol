// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {Enum} from "@gnosis.pm/safe-contracts/contracts/common/Enum.sol";
import {GuardCM} from "../../contracts/multisigs/GuardCM.sol";
import {ProcessBridgedDataWormhole, WrongSelector} from
    "../../contracts/multisigs/bridge_verifier/ProcessBridgedDataWormhole.sol";
import {WormholeRelayerTimelock} from "../../contracts/bridges/WormholeRelayerTimelock.sol";
import {NotAuthorized} from "../../contracts/multisigs/VerifyData.sol";

interface IWormholeRelayerOriginal {
    function sendPayloadToEvm(
        uint16 targetChain,
        address targetAddress,
        bytes memory payload,
        uint256 receiverValue,
        uint256 gasLimit,
        uint16 refundChain,
        address refundAddress
    ) external payable returns (uint64 sequence);
}

interface ITimelock {
    function schedule(address target, uint256 value, bytes calldata data, bytes32 predecessor, bytes32 salt, uint256 delay)
        external;
}

interface IL2Target {
    function pause() external;
}

interface IWormholeMessengerL2 {
    function changeSourceGovernor(bytes32 newSourceGovernor) external;
}

/// @title PoC: GuardCM's Wormhole verifier cannot parse calls to the in-scope WormholeRelayerTimelock
///        (selector sendPayloadToEvm(uint16,address,bytes,uint256,uint256,address)), so once the Celo
///        WormholeMessenger source governor is switched to WormholeRelayerTimelock (proposal_09), the guard either
///        blocks every Celo operation of the community multisig, or, if the mediator is whitelisted as a plain
///        target, lets the CM send ANY payload to Celo with no L2 verification at all.
contract GuardCMWormholeRelayerTimelockTest is Test {
    uint256 internal constant CELO_CHAIN_ID = 42220;
    uint16 internal constant CELO_WORMHOLE_ID = 14;

    address internal timelock = makeAddr("timelock");
    address internal cm = makeAddr("communityMultisig");
    address internal governor = makeAddr("governor");
    address internal wormholeMessengerCelo = makeAddr("wormholeMessengerCelo");
    address internal celoStakingTarget = makeAddr("celoStakingTarget");
    address internal wormholeRelayer = makeAddr("wormholeRelayer");

    GuardCM internal guard;
    ProcessBridgedDataWormhole internal verifier;
    WormholeRelayerTimelock internal relayerTimelock;

    function setUp() public {
        guard = new GuardCM(timelock, cm, governor);
        verifier = new ProcessBridgedDataWormhole();
        relayerTimelock = new WormholeRelayerTimelock(timelock, makeAddr("core"), wormholeRelayer, makeAddr("wtt"), 2);
    }

    function _l2Data(address target, bytes memory payload) internal pure returns (bytes memory) {
        return abi.encodePacked(target, uint96(0), uint32(payload.length), payload);
    }

    function _schedule(address target, bytes memory callData) internal pure returns (bytes memory) {
        return abi.encodeCall(ITimelock.schedule, (target, 0, callData, bytes32(0), bytes32(0), 0));
    }

    function _check(bytes memory scheduleData) internal {
        guard.checkTransaction(timelock, 0, scheduleData, Enum.Operation.Call, 0, 0, 0, address(0), payable(address(0)),
            "", address(0));
    }

    /// @dev Config A: WormholeRelayerTimelock registered as the L1 bridge mediator with the Wormhole verifier.
    ///      A fully authorized Celo operation is rejected.
    function testAuthorizedCeloOpBlockedThroughRelayerTimelock() public {
        address[] memory a1 = new address[](1);
        address[] memory a2 = new address[](1);
        address[] memory a3 = new address[](1);
        uint256[] memory c = new uint256[](1);
        a1[0] = address(relayerTimelock);
        a2[0] = address(verifier);
        a3[0] = wormholeMessengerCelo;
        c[0] = CELO_CHAIN_ID;
        // also register the original Wormhole relayer as mediator to show the same op is fine there
        vm.startPrank(timelock);
        guard.setBridgeMediatorL1BridgeParams(a1, a2, c, a3);
        a1[0] = wormholeRelayer;
        guard.setBridgeMediatorL1BridgeParams(a1, a2, c, a3);
        // DAO authorizes CM to call pause() on a Celo staking target
        bytes4[] memory s = new bytes4[](1);
        bool[] memory st = new bool[](1);
        a1[0] = celoStakingTarget;
        s[0] = IL2Target.pause.selector;
        st[0] = true;
        guard.setTargetSelectorChainIds(a1, s, c, st);
        vm.stopPrank();

        bytes memory l2Data = _l2Data(celoStakingTarget, abi.encodeCall(IL2Target.pause, ()));

        // Through the legacy WormholeRelayer path the authorized op passes the guard
        bytes memory legacyCall = abi.encodeCall(IWormholeRelayerOriginal.sendPayloadToEvm,
            (CELO_WORMHOLE_ID, wormholeMessengerCelo, l2Data, 0, 2_000_000, CELO_WORMHOLE_ID, wormholeMessengerCelo));
        _check(_schedule(wormholeRelayer, legacyCall));

        // Through WormholeRelayerTimelock (the only path accepted by WormholeMessenger after the source governor
        // switch) the very same authorized op is rejected
        bytes memory newCall = abi.encodeCall(WormholeRelayerTimelock.sendPayloadToEvm,
            (CELO_WORMHOLE_ID, wormholeMessengerCelo, l2Data, 0, 2_000_000, cm));
        vm.expectRevert(abi.encodeWithSelector(WrongSelector.selector,
            WormholeRelayerTimelock.sendPayloadToEvm.selector, CELO_CHAIN_ID));
        _check(_schedule(address(relayerTimelock), newCall));
    }

    /// @dev Config B: the only way to let CM use WormholeRelayerTimelock is to whitelist it as a plain L1 target,
    ///      and then the L2 payload is not verified at all: CM can e.g. hijack the Celo WormholeMessenger.
    function testPlainWhitelistLetsCMSendUnverifiedCeloPayload() public {
        address[] memory a1 = new address[](1);
        bytes4[] memory s = new bytes4[](1);
        uint256[] memory c = new uint256[](1);
        bool[] memory st = new bool[](1);
        a1[0] = address(relayerTimelock);
        s[0] = WormholeRelayerTimelock.sendPayloadToEvm.selector;
        c[0] = block.chainid;
        st[0] = true;
        vm.prank(timelock);
        guard.setTargetSelectorChainIds(a1, s, c, st);

        // Payload never authorized for CM on Celo: change the L2 messenger source governor to an attacker
        bytes memory evil = _l2Data(wormholeMessengerCelo,
            abi.encodeCall(IWormholeMessengerL2.changeSourceGovernor, (bytes32(uint256(uint160(cm))))));
        bytes memory newCall = abi.encodeCall(WormholeRelayerTimelock.sendPayloadToEvm,
            (CELO_WORMHOLE_ID, wormholeMessengerCelo, evil, 0, 2_000_000, cm));

        // Passes the guard: nothing inside the bridged payload is checked
        _check(_schedule(address(relayerTimelock), newCall));

        // whereas a direct (non bridged) unauthorized call is rejected, showing the guard is otherwise active
        vm.expectRevert(abi.encodeWithSelector(NotAuthorized.selector, celoStakingTarget, IL2Target.pause.selector,
            block.chainid));
        _check(_schedule(celoStakingTarget, abi.encodeCall(IL2Target.pause, ())));
    }
}
