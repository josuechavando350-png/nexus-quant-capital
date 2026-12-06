// SPDX-License-Identifier: MIT
pragma solidity 0.8.29;

/* Propiedades de las curvas (README de Intuition): redondeo conservador en todas las rutas y sin reverts
   en casos de pocas acciones donde el resultado debería ser 0. */

import { Test } from "forge-std/src/Test.sol";
import { ProgressiveCurve } from "src/protocol/curves/ProgressiveCurve.sol";
import { OffsetProgressiveCurve } from "src/protocol/curves/OffsetProgressiveCurve.sol";
import { BaseCurve } from "src/protocol/curves/BaseCurve.sol";
import { ERC1967Proxy } from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract CurveProps is Test {
    BaseCurve[2] curves;

    function setUp() public {
        ProgressiveCurve p = new ProgressiveCurve();
        curves[0] = BaseCurve(address(new ERC1967Proxy(address(p), abi.encodeCall(ProgressiveCurve.initialize, ("P", 2e18)))));
        OffsetProgressiveCurve o = new OffsetProgressiveCurve();
        curves[1] = BaseCurve(address(new ERC1967Proxy(address(o), abi.encodeCall(OffsetProgressiveCurve.initialize, ("O", 2e18, 5e17)))));
    }

    // Estado consistente: los activos son los que cuesta acuñar S acciones desde cero.
    function _state(uint256 c, uint256 S) internal view returns (uint256 A) {
        A = S == 0 ? 0 : curves[c].previewMint(S, 0, 0);
    }

    function testFuzz_deposito_y_redencion_no_regala(uint8 c, uint256 S, uint256 a) public view {
        c = c % 2;
        S = bound(S, 0, 1e30);
        uint256 A = _state(c, S);
        a = bound(a, 1, 1e30);
        uint256 sh = curves[c].previewDeposit(a, A, S);
        if (sh == 0) return;
        uint256 back = curves[c].previewRedeem(sh, S + sh, A + a);
        assertLe(back, a, "depositar y redimir devuelve mas de lo que se puso");
    }

    function testFuzz_acunar_y_redimir_no_regala(uint8 c, uint256 S, uint256 x) public view {
        c = c % 2;
        S = bound(S, 0, 1e30);
        uint256 A = _state(c, S);
        x = bound(x, 1, 1e30);
        uint256 cost = curves[c].previewMint(x, S, A);
        uint256 back = curves[c].previewRedeem(x, S + x, A + cost);
        assertLe(back, cost, "acunar y redimir devuelve mas de lo que costo");
    }

    function testFuzz_redimir_pocas_acciones_no_revierte(uint8 c, uint256 S, uint256 x) public view {
        c = c % 2;
        S = bound(S, 1, 1e30);
        uint256 A = _state(c, S);
        x = bound(x, 1, S);
        curves[c].previewRedeem(x, S, A);
        curves[c].convertToAssets(x, S, A);
    }

    function testFuzz_retirar_no_revierte(uint8 c, uint256 S, uint256 a) public view {
        c = c % 2;
        S = bound(S, 1, 1e30);
        uint256 A = _state(c, S);
        if (A == 0) return;
        a = bound(a, 1, A);
        uint256 sh = curves[c].previewWithdraw(a, A, S);
        assertLe(sh, S, "retirar pide mas acciones de las que existen");
    }
}
