// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.16;
import {console2} from "forge-std/Test.sol";
import {RealGaugeSuite, LedgerHandler} from "./LedgerInvariant.t.sol";

/// Secuencia exacta que reportó ityfuzz (gauge real), repetida en Foundry.
contract ItyReplayReal is RealGaugeSuite {
    function test_secuencia_ityfuzz() public {
        LedgerHandler h = handler_();
        h.advance(2961178751);
        h.advance(25600);
        h.advance(16777215);
        h.deposit(130, 0, 0);
        h.deposit(1, 128, 9.1513 ether);
        h.advance(2354831845);
        console2.log("bloque", h.clockB());
        console2.log("mercado 0 esperado / acreditado", h.expected(0), h.credited(0));
        console2.log("mercado 1 esperado / acreditado", h.expected(1), h.credited(1));
        vm.expectRevert(bytes("acreditado distinto al modelo"));
        this.invariant_rewards_match_model();
    }
}

import {FixedGaugeSuite} from "./LedgerInvariant.t.sol";

/// Secuencia exacta que reportó ityfuzz (gauge de pesos fijos), repetida en Foundry.
contract ItyReplayFixed is FixedGaugeSuite {
    function test_secuencia_ityfuzz() public {
        LedgerHandler h = handler_();
        h.advance(2961178751);
        h.advance(2147422939);
        h.deposit(147, 64, 32802);
        h.advance(66853);
        h.advance(66853);
        h.advance(66853);
        console2.log("bloque", h.clockB());
        console2.log("mercado 1 esperado / acreditado", h.expected(1), h.credited(1));
        vm.expectRevert(bytes("acreditado distinto al modelo"));
        this.invariant_rewards_match_model();
    }
}
