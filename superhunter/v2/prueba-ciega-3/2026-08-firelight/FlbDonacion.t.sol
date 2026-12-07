// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SistemaBase} from "./SistemaBase.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";

/// Candidato: cualquiera puede bloquear approveCurrentAssessment donando 1 wei del token del FLB a la billetera
/// del first-loss buffer: _executePayout toma min(pérdida, balanceOf(flb)) sin mirar la allowance.
contract FlbDonacionTest is SistemaBase {
    uint256 id;
    uint256 incId;

    function setUp() public {
        _deploySistema();
        // periodo 1: el curador crea la orden para el periodo 2
        _alInicioDelPeriodo(1, 1 hours);
        id = _crearOrden(100_000e18); // 100k USD de cobertura
        // periodo 2: commit + settle
        _alInicioDelPeriodo(2, 1 hours);
        _commitYSettle(id, 100_000e18);
        // el FLB se fondea y aprueba exactamente su saldo (como el helper fundFlb de los tests del proyecto)
        usdc.mint(flb, 1_000e6);
        vm.prank(flb);
        usdc.approve(address(im), 1_000e6);
        // incidente en el periodo 2 con 5k USD de pérdida evaluada
        vm.warp(block.timestamp + 1 days);
        _px();
        incId = _incidenteListo(uint48(block.timestamp - 1), id, 5_000e18, keccak256("ref-1"));
    }

    function test_control_sinDonacion_pagaFLByVault() public {
        uint256 antes = fxrp.balanceOf(receptor);
        im.approveCurrentAssessment(incId);
        assertEq(usdc.balanceOf(receptor), 1_000e6, "FLB pagado");
        // 4k USD restantes a 2 USD/XRP = 2000 FXRP desde el vault
        assertEq(fxrp.balanceOf(receptor) - antes, 2_000e6, "vault pagado");
        assertFalse(vault.hasActiveIncident(2), "depositos desbloqueados");
    }

    function test_donacionDe1wei_bloqueaElPago() public {
        // el atacante dona 1 wei de USDC a la billetera del FLB
        usdc.mint(atacante, 1);
        vm.prank(atacante);
        usdc.transfer(flb, 1);

        vm.expectRevert(abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(im), 1_000e6, 1_000e6 + 1));
        im.approveCurrentAssessment(incId);

        // mientras tanto los depósitos siguen bloqueados y el incidente sigue abierto
        assertTrue(vault.hasActiveIncident(2));
    }

    function test_flbSinUsar_donacionBloqueaTodosLosPagos() public {
        // variante: el protocolo opera sin FLB (saldo 0, sin allowance). Se vacía el FLB del setUp.
        vm.prank(flb);
        usdc.transfer(address(0xdead), 1_000e6);
        vm.prank(flb);
        usdc.approve(address(im), 0);
        // con saldo 0 el pago va entero al vault
        uint256 snap = vm.snapshotState();
        im.approveCurrentAssessment(incId);
        assertEq(fxrp.balanceOf(receptor), 2_500e6);
        vm.revertToState(snap);
        // 1 wei donado basta para que todo approve revierta
        usdc.mint(atacante, 1);
        vm.prank(atacante);
        usdc.transfer(flb, 1);
        vm.expectRevert(abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(im), 0, 1));
        im.approveCurrentAssessment(incId);
    }

    function test_ventanaExpira_incidenteSinPagar() public {
        usdc.mint(atacante, 1);
        vm.prank(atacante);
        usdc.transfer(flb, 1);
        vm.expectRevert();
        im.approveCurrentAssessment(incId);
        // si nadie sube la allowance antes del fin del periodo 3, el incidente expira sin pago
        _alInicioDelPeriodo(4, 1);
        vm.expectRevert();
        im.approveCurrentAssessment(incId);
    }
}
