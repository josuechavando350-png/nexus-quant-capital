// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.27;
import "./PerpsInvariant.t.sol";
contract DebugLiq is PerpsInvariant {
    function test_dbgliq() external {
        h.h_leverage(0, 49);           // a1 50x
        h.h_maker(1, 1, 0, 2999);      // a2 sells 3 ETH near mark
        h.h_taker(0, 0, 999, 1);       // a1 buys 1 ETH
        emit log_named_uint("a1 pos", perpManager.getPosition(ETH, actores[0], 1).amount);
        h.h_mark(0 + 900);             // -9%
        emit log_named_uint("liquidatable", perpManager.isLiquidatable(actores[0], 1) ? 1 : 0);
        h.h_liquidate(0);
        emit log_named_uint("liq ok", h.exitos("liq"));
        emit log_named_uint("a1 pos after", perpManager.getPosition(ETH, actores[0], 1).amount);
    }
}
