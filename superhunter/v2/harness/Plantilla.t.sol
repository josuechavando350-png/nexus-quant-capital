// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Plantilla de SUPERHUNTER v2. Copiar a test/nexus/ junto con el handler generado:
//   python3 superhunter/v2/harness/gen_handler.py <proyecto> <Contrato>
// Solo el setUp y los "hooks" son a mano. Las reglas de abajo aplican a casi cualquier protocolo.
import {Test} from "forge-std/Test.sol";
// import {HandlerMiContrato} from "./HandlerMiContrato.sol";

contract PlantillaSuite is Test {
    address constant TESTIGO = address(0x7E571C0); // nunca actúa
    // HandlerMiContrato h;
    uint256 valorTestigoInicial;

    function setUp() public {
        // 1. Desplegar el protocolo como en sus propios tests, con address(this) como dueño
        //    (en ityfuzz el prank no aplica a CREATE).
        // 2. h = new HandlerMiContrato(address(objetivo), address(this), 3);
        // 3. Dar a TODOS los actores (0xB0B0.., 0x5AB07EAD0, 0xA7AC4E7E y TESTIGO) saldo, aprobaciones, KYC o roles de usuario.
        // 4. Darle al TESTIGO una posición normal (depósito, stake, boletos) y registrar montos: h.agregarMonto(x).
        // 5. valorTestigoInicial = _valorTestigo(); targetContract(address(h));
    }

    /// Hook: valor total del testigo (saldo + acciones convertidas + lo que pueda reclamar).
    function _valorTestigo() internal view returns (uint256) {
        return 0;
    }

    /// Hook: lo que el protocolo tiene y lo que debe.
    function _tieneYDebe() internal view returns (uint256 tiene, uint256 debe) {
        return (0, 0);
    }

    /// Nadie puede reducir el valor de quien no hace nada (permisos, dilución, robo de posiciones).
    function invariant_testigo_no_pierde() public view {
        assertGe(_valorTestigo() + 1, valorTestigoInicial, "el testigo perdio sin actuar");
    }

    /// Solvencia: lo que tiene alcanza para lo que debe.
    function invariant_solvencia() public view {
        (uint256 tiene, uint256 debe) = _tieneYDebe();
        assertGe(tiene, debe, "insolvente");
    }

    // Más reglas por protocolo (copiar y adaptar):
    // - siempre se puede salir:   assertTrue(h.sePuede(TESTIGO, objetivo, abi.encodeWithSignature("withdraw(...)", ...)))
    // - el dueño siempre ajusta:  assertTrue(h.sePuede(DUENO, objetivo, abi.encodeWithSignature("setCap(uint256)", nuevo)))
    // - ningún token sin dueño:   saldo del contrato == suma de lo que se le debe a cada quien (+ comisiones)
    // - topes:                    valor <= tope en cada paso, también en settlement
    // - ida y vuelta:             depositar y retirar en el mismo bloque nunca da ganancia
}
