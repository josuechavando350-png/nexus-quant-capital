// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "./BlackholeBase.sol";
import {BlackGovernor} from "contracts/BlackGovernor.sol";
import {IBlackHoleVotes} from "contracts/interfaces/IBlackHoleVotes.sol";
import {IGovernor} from "@openzeppelin/contracts/governance/IGovernor.sol";

/// N-02: L2Governor declara `ProposalState public status` pero nunca la escribe (execute usa una variable local
///       con el mismo nombre). MinterUpgradeable.nudge() lee governor.status(): siempre Pending -> la tasa de
///       emision de cola nunca sube ni baja por votacion.
/// N-03: _proposal() compara getVotes(proposer, block.number - 1) (un NUMERO DE BLOQUE usado como timestamp)
///       contra el umbral: en Avalanche el poder de voto "en 1971" es 0 y propose() siempre revierte.
contract GovernorNudgeTest is BlackholeBase {
    BlackGovernor gov;
    address whale = address(0x3A1E);

    function setUp() public {
        _deploy();
        gov = new BlackGovernor(IBlackHoleVotes(address(ve)), address(minter));
        gm.setBlackGovernor(address(gov));
    }

    function _toTail() internal {
        for (uint256 i = 0; i < 80 && minter.weekly() >= minter.TAIL_START(); i++) {
            vm.warp(block.timestamp + WEEK);
            vm.roll(block.number + 1000);
            minter.update_period();
        }
        assertLt(minter.weekly(), minter.TAIL_START(), "ya en emisiones de cola");
    }

    function _args() internal view returns (address[] memory t, uint256[] memory v, bytes[] memory c) {
        t = new address[](1);
        t[0] = address(minter);
        v = new uint256[](1);
        c = new bytes[](1);
        c[0] = abi.encodeWithSignature("nudge()");
    }

    function test_N03_propose_siempre_revierte_por_bloque_como_timestamp() public {
        _lock(whale, 10_000_000e18, MAXTIME, true); // 10M en smNFT: muy por encima del umbral de 0.2%
        _toTail();
        vm.warp(block.timestamp + 10);
        vm.roll(block.number + 10);
        assertGt(gov.getVotes(whale, block.timestamp - 1), gov.proposalThreshold(), "tiene poder de sobra (por timestamp)");
        assertEq(gov.getVotes(whale, block.number - 1), 0, "por numero de bloque su poder es 0");
        (address[] memory t, uint256[] memory v, bytes[] memory c) = _args();
        vm.prank(whale);
        vm.expectRevert("Governor: proposer votes below proposal threshold");
        gov.propose(t, v, c, "subir emisiones");
    }

    function test_N02_status_nunca_se_escribe_nudge_ignora_resultado() public {
        _lock(whale, 10_000_000e18, MAXTIME, true);
        _toTail();
        gov.setProposalNumerator(0); // rodeo para N-03, solo asi se puede proponer
        vm.warp(block.timestamp + 10);
        vm.roll(block.number + 10);
        uint256 tProp = block.timestamp;

        (address[] memory t, uint256[] memory v, bytes[] memory c) = _args();
        vm.prank(whale);
        uint256 pid = gov.propose(t, v, c, "subir emisiones");

        vm.warp(block.timestamp + 3 minutes);
        vm.roll(block.number + 10);
        vm.prank(whale);
        gov.castVote(pid, 1); // a favor, 100% del poder smNFT

        vm.warp(block.timestamp + 31 minutes);
        vm.roll(block.number + 10);
        assertEq(uint256(gov.state(pid)), uint256(IGovernor.ProposalState.Succeeded), "propuesta aprobada");

        bytes32 epochHash = bytes32(tProp - (tProp % WEEK) + WEEK);
        gov.execute(t, v, c, epochHash);

        // El governor nunca guardo el resultado y el minter aplica la tasa neutra
        assertEq(uint256(gov.status()), 0, "status sigue en Pending");
        assertEq(minter.tailEmissionRate(), 10_000, "nudge no subio la tasa (deberia ser 10_100)");

        uint256 weeklyAntes = minter.weekly();
        vm.warp(block.timestamp + WEEK);
        minter.update_period();
        assertEq(minter.weekly(), weeklyAntes, "la emision no subio 1% pese a la votacion");
    }
}
