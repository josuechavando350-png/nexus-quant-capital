// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "./BlackholeBase.sol";
import {Bribe} from "contracts/Bribes.sol";

/// N-01: los bribes/fees de un veNFT administrado por el AVM se pagan a ve.ownerOf(tokenId), que es el
/// contrato hijo AutoVotingEscrow (no el manager que Bribe compara con `avm`). El hijo no tiene forma de
/// sacar ERC20: el dueño original pierde sus recompensas al reclamarlas por la ruta prevista.
contract AVMBribeLossTest is BlackholeBase {
    address alice = address(0xA11CE);
    address briber = address(0xB21BE);

    function setUp() public {
        _deploy();
        _setupAVMStrategies();
    }

    function test_AVM_bribes_quedan_atrapados_en_AutoVotingEscrow() public {
        uint256 id = _lock(alice, 1_000e18, MAXTIME, false);
        vm.roll(block.number + 1);

        // Alice activa el auto-voto (fuera de la ultima hora)
        vm.startPrank(alice);
        ve.approve(address(avmMgr), id);
        avmMgr.enableAutoVoting(id);
        vm.stopPrank();
        address child = ve.ownerOf(id);
        assertTrue(child != alice && child != address(avmMgr), "el hijo AVM es el duenio");
        assertEq(avmMgr.getOriginalOwner(id), alice);

        // Un briber deposita 100 tokA en el bribe externo de la epoca actual
        tokA.mint(briber, 100e18);
        vm.startPrank(briber);
        tokA.approve(extBribe, 100e18);
        Bribe(extBribe).notifyRewardAmount(address(tokA), 100e18);
        vm.stopPrank();

        // Ultima hora de la epoca: el ejecutor del AVM vota con el lote
        uint256 voteEnd = block.timestamp - (block.timestamp % WEEK) + WEEK - BlackTimeLibrary.NO_VOTING_WINDOW;
        vm.warp(voteEnd + 10);
        vm.roll(block.number + 10);
        avmMgr.performLockAction(0, 0, 1, true);
        assertGt(voter.votes(id, pair), 0, "el AVM voto");

        // Siguiente epoca: Alice reclama sus bribes por la ruta prevista (GaugeManager.claimBribes la permite)
        _toEpochStart(BlackTimeLibrary.NO_VOTING_WINDOW + 10);
        assertEq(Bribe(extBribe).earned(id, address(tokA)), 100e18, "alice gano todo el bribe");

        address[] memory bribes = new address[](1);
        bribes[0] = extBribe;
        address[][] memory tokens = new address[][](1);
        tokens[0] = new address[](1);
        tokens[0][0] = address(tokA);
        vm.prank(alice);
        gm.claimBribes(bribes, tokens, id);

        // Resultado: Alice no recibe nada, el bribe queda en el AutoVotingEscrow (sin funcion para sacarlo)
        assertEq(tokA.balanceOf(alice), 0, "alice no recibio nada");
        assertEq(tokA.balanceOf(child), 100e18, "bribe atrapado en el hijo AVM");
        assertEq(Bribe(extBribe).earned(id, address(tokA)), 0, "ya no se puede volver a reclamar");
    }
}
