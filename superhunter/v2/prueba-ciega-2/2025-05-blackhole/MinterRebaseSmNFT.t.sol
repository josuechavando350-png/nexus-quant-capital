// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "./BlackholeBase.sol";
import {stdError} from "forge-std/StdError.sol";

/// N-05: MinterUpgradeable.calculate_rebase resta smNFTBalance de un totalSupply que YA no incluye esos tokens
/// (los smNFT queman BLACK). circulatingBlack = total - ve - smNFT queda subestimado: el rebase de los lockers se
/// achica y, cuando lo quemado en smNFT supera al circulante real, la resta hace underflow y update_period()
/// (y con el distributeAll/EpochController) revierte para siempre: se congelan todas las emisiones.
contract MinterRebaseSmNFTTest is BlackholeBase {
    address team = address(0x7EA);
    address u1 = address(0x111);

    function setUp() public {
        _deploy();
    }

    function _rebaseCorrecto(uint256 weeklyMint) internal view returns (uint256) {
        // misma formula, pero con el supply "virtual" consistente: total + smNFT + bono (lo que el codigo pone en veBlackSupply)
        uint256 sm = ve.smNFTBalance();
        uint256 bonus = ve.calculate_sm_nft_bonus(sm);
        uint256 veBlack = black.balanceOf(address(ve)) + sm + bonus;
        uint256 supply = black.totalSupply() + sm + bonus;
        uint256 circ = supply - veBlack; // = totalSupply - balanceOf(ve)
        return ((weeklyMint * circ) / supply) * circ / (2 * supply);
    }

    function test_rebase_subestimado_y_luego_DoS_de_emisiones() public {
        // Equipo quema 120M en Supermassive NFTs; usuarios bloquean 200M normales. 500M iniciales.
        _lock(team, 120_000_000e18, MAXTIME, true);
        uint256 big = _lock(u1, 200_000_000e18, MAXTIME, false);

        uint256 w = minter.weekly();
        uint256 real = minter.calculate_rebase(w);
        uint256 correcto = _rebaseCorrecto(w);
        emit log_named_uint("rebase del codigo", real);
        emit log_named_uint("rebase consistente", correcto);
        assertLt(real * 5, correcto, "el rebase queda < 20% de lo debido");

        // Un usuario convierte 100M de su lock normal a smNFT (camino normal: increase_unlock_time(..., true))
        // Partimos el lock para convertir solo una parte: usamos split habilitado por el team.
        ve.toggleSplit(address(0), true);
        vm.roll(block.number + 1);
        vm.prank(u1);
        (, uint256 part) = ve.split(big, 100_000_000e18);
        vm.prank(u1);
        ve.increase_unlock_time(part, MAXTIME, true);

        // Lo quemado en smNFT (220M) supera al circulante real (180M): update_period revierte por underflow
        assertGt(ve.smNFTBalance(), black.totalSupply() - black.balanceOf(address(ve)));
        vm.warp(block.timestamp + WEEK);
        vm.expectRevert(stdError.arithmeticError);
        minter.update_period();

        vm.expectRevert(stdError.arithmeticError);
        gm.distributeAll();
    }
}
