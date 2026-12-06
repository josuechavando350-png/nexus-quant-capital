// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.16;
import {console2} from "forge-std/Test.sol";
import {FixedGaugeSuite, LedgerHandler} from "./LedgerInvariant.t.sol";

contract LedgerRepro2 is FixedGaugeSuite {
    function test_repro_borde_de_epoca() public {
        LedgerHandler x = handler_();
        x.advance(60000);
        x.deposit(1, 0, 0);
        x.advance(60000);
        console2.log("tramo de bloques 160007 -> 220007; cruza la epoca en el bloque 200000");
        console2.log("CANTO por bloque epoca 1 y 2", x.ledger().cantoPerBlock(100000), x.ledger().cantoPerBlock(200000));
        console2.log("esperado mercado 1", x.expected(1));
        console2.log("acreditado mercado 1", x.credited(1));
    }
}

contract LedgerRepro3 is FixedGaugeSuite {
    function test_repro_paga_de_mas_cuando_terminan_las_recompensas() public {
        LedgerHandler x = handler_();
        for (uint256 i = 0; i < 9; i++) x.advance(60000);       // bloque 640007, sin depósitos
        x.advance(50000);                                        // bloque 690007 (época 6, la última con recompensas)
        x.deposit(0, 0, type(uint96).max);
        x.advance(60000);                                        // cruza al bloque 700000: la época 7 ya no tiene recompensas
        uint256 antes = address(0x1001).balance;
        x.claim(0, 0);
        console2.log("CANTO por bloque epoca 6 y 7", x.ledger().cantoPerBlock(600000), x.ledger().cantoPerBlock(700000));
        console2.log("debio cobrar (modelo)", x.expected(0));
        console2.log("cobro de verdad", address(0x1001).balance - antes);
    }
}
