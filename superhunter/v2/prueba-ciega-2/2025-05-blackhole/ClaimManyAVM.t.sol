// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "./BlackholeBase.sol";

/// N-06: RewardsDistributor.claim() resuelve al duenio original si el veNFT vencido esta en el AVM, pero
/// claim_many() no: paga a ve.ownerOf(id) = contrato hijo AutoVotingEscrow, que no puede mover ERC20.
/// claim_many es sin permisos: cualquiera puede mandar el rebase pendiente del usuario a un contrato sin salida.
contract ClaimManyAVMTest is BlackholeBase {
    address alice = address(0xA11CE);
    address griefer = address(0x6121EF);

    function setUp() public {
        _deploy();
        _setupAVMStrategies();
    }

    function test_claim_many_manda_rebase_de_lock_AVM_vencido_al_hijo() public {
        uint256 id = _lock(alice, 1_000_000e18, 3 * WEEK, false);
        vm.roll(block.number + 1);
        vm.startPrank(alice);
        ve.approve(address(avmMgr), id);
        avmMgr.enableAutoVoting(id);
        vm.stopPrank();
        address child = ve.ownerOf(id);

        // pasan epocas con emision (rebase para los lockers) y el lock vence
        for (uint256 i = 0; i < 4; i++) {
            vm.warp(block.timestamp + WEEK);
            vm.roll(block.number + 1000);
            minter.update_period();
        }
        (, uint256 fin,,) = ve.locked(id);
        assertLt(fin, block.timestamp, "lock vencido");
        uint256 pend = rd.claimable(id);
        assertGt(pend, 0, "alice tiene rebase pendiente");

        uint256[] memory ids = new uint256[](1);
        ids[0] = id;
        vm.prank(griefer);
        rd.claim_many(ids);

        assertEq(black.balanceOf(alice), 0, "alice no recibe nada");
        assertEq(black.balanceOf(child), pend, "rebase atrapado en AutoVotingEscrow");
        assertEq(rd.claimable(id), 0);
    }
}
