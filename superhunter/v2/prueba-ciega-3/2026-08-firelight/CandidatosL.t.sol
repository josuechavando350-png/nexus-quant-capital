// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SistemaBase} from "./SistemaBase.sol";
import {FirelightVault} from "../../contracts/core/FirelightVault.sol";

/// Candidatos de severidad baja, con los contratos reales.
contract CandidatosLTest is SistemaBase {
    function setUp() public {
        _deploySistema();
    }

    /// L: la cobertura del periodo P se liquida (y se cobra la prima) DESPUÉS de que empezó P, y aun así cubre
    /// incidentes capturados en P antes de la liquidación: nada en settle ni en addAssessmentLosses compara
    /// el momento de captura con el de liquidación.
    function test_coberturaRetroactivaDentroDelPeriodo() public {
        _alInicioDelPeriodo(1, 1 hours);
        uint256 id = _crearOrden(100_000e18);
        // periodo 2: el hack ocurre a la hora 1
        _alInicioDelPeriodo(2, 1 hours);
        uint48 tsHack = uint48(block.timestamp);
        // la liquidación ocurre 10 horas después del hack (p. ej. commit + gracia)
        vm.warp(block.timestamp + 10 hours);
        _px();
        uint256 primaAntes = usdc.balanceOf(buyer);
        _commitYSettle(id, 100_000e18);
        assertGt(primaAntes - usdc.balanceOf(buyer), 0, "prima cobrada tras el hack");
        // el incidente con captura ANTERIOR a la compra se acepta y se paga desde el vault
        uint256 incId = _incidenteListo(tsHack, id, 50_000e18, keccak256("hack-previo"));
        im.approveCurrentAssessment(incId);
        assertEq(fxrp.balanceOf(receptor), 25_000e6, "el vault pago un siniestro anterior a la poliza");
    }

    /// L: rescueWithdrawFromBlocklisted marca isWithdrawClaimed[periodo][from] = true para un periodo que aún
    /// recibe solicitudes; si la cuenta se desbloquea y vuelve a pedir retiro en ese mismo periodo, sus activos
    /// quedan atrapados para siempre (claim revierte AlreadyClaimedPeriod y el rescate también).
    function test_rescateYDesbloqueo_atrapaRetiroNuevo() public {
        _alInicioDelPeriodo(1, 1 hours);
        uint256 per = vault.currentPeriod() + 1;
        vm.prank(lp1);
        vault.redeem(100e6, lp1, lp1);
        vault.addToBlocklist(lp1);
        uint256[] memory ps = new uint256[](1);
        ps[0] = per;
        vault.rescueWithdrawFromBlocklisted(lp1, address(0xCAFE), ps);
        vault.removeFromBlocklist(lp1);
        // mismo periodo: lp1 vuelve a pedir retiro
        vm.prank(lp1);
        vault.redeem(500_000e6, lp1, lp1);
        assertGt(vault.withdrawalsOf(per, lp1), 0);
        _alInicioDelPeriodo(per + 1, 1);
        vm.prank(lp1);
        vm.expectRevert(abi.encodeWithSelector(FirelightVault.AlreadyClaimedPeriod.selector, per));
        vault.claimWithdraw(per);
        // ni bloqueando de nuevo se puede rescatar
        vault.addToBlocklist(lp1);
        vm.expectRevert(abi.encodeWithSelector(FirelightVault.AlreadyClaimedPeriod.selector, per));
        vault.rescueWithdrawFromBlocklisted(lp1, address(0xCAFE), ps);
    }
}
