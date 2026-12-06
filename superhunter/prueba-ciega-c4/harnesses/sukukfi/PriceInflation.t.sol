// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;
import {console2} from "forge-std/Test.sol";
import {SukukVaultSuite} from "./VaultInvariants.t.sol";

/// Hallazgo candidato: totalAssets() se queda en 0 cuando lo reservado supera el saldo líquido
/// (porque los activos están invertidos). Las acciones ya reservadas salen del supply circulante,
/// pero su valor sigue contado en lo invertido: el precio por acción se infla y el siguiente que
/// redime cobra de más, con dinero que ya estaba reservado para el primero.
contract SukukPriceInflation is SukukVaultSuite {
    address A = address(0xA1);
    address B = address(0xB2);

    function _depositFull(address u, uint256 x) internal {
        vm.prank(u); vault.requestDeposit(x, u, u);
        vm.prank(investmentManager); vault.fulfillDeposit(u, x);
        vm.prank(u); vault.deposit(x, u, u);
    }

    function test_redencion_infla_precio_y_sobrepromete() public {
        _depositFull(A, 1000e18);
        _depositFull(B, 1000e18);
        vm.prank(investmentManager); vault.investAssets(2000e18); // todo invertido

        uint256 sA = shareToken.balanceOf(A);
        vm.prank(A); vault.requestRedeem(sA, A, A);
        vm.prank(investmentManager); uint256 assetsA = vault.fulfillRedeem(A, sA);

        uint256 sB = shareToken.balanceOf(B);
        vm.prank(B); vault.requestRedeem(sB, B, B);
        vm.prank(investmentManager); uint256 assetsB = vault.fulfillRedeem(B, sB);

        uint256 enLaBoveda = asset.balanceOf(address(vault)) + shareToken.getInvestedAssets();
        console2.log("activos totales del sistema", enLaBoveda);
        console2.log("prometido a A", assetsA);
        console2.log("prometido a B", assetsB);
        assertGt(assetsA + assetsB, enLaBoveda, "se promete mas de lo que existe");
    }
}
