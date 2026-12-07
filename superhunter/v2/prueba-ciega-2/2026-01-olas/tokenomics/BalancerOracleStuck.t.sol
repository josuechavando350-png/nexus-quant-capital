// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {ERC20} from "../../lib/solmate/src/tokens/ERC20.sol";
import {BalancerPriceOracle} from "../../contracts/oracles/BalancerPriceOracle.sol";
import {BuyBackBurnerBalancer} from "../../contracts/utils/BuyBackBurnerBalancer.sol";
import {BuyBackBurnerProxy} from "../../contracts/utils/BuyBackBurnerProxy.sol";

contract MockToken2 is ERC20 {
    constructor(string memory n, string memory s) ERC20(n, s, 18) {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

/// @dev View-only stand-in for the Balancer V2 Vault: only getPoolTokens() is used by BalancerPriceOracle.
///      Balances move exactly like a 50/50 pool whose OLAS price trends in the market (no manipulation).
contract VaultPoolTokensStub {
    address[] internal tokens;
    uint256[] internal balances;

    constructor(address t0, address t1) {
        tokens.push(t0);
        tokens.push(t1);
        balances.push(0);
        balances.push(0);
    }

    function setBalances(uint256 b0, uint256 b1) external {
        balances[0] = b0;
        balances[1] = b1;
    }

    function getPoolTokens(bytes32) external view returns (address[] memory, uint256[] memory, uint256) {
        return (tokens, balances, block.number);
    }
}

/// @title PoC: BalancerPriceOracle averages over its whole life (no window). After some months of history, any
///        organic price trend beyond maxSlippage makes updatePrice() fail forever and validatePrice() false forever,
///        permanently bricking BuyBackBurner.buyBack(secondToken, amount) on the Balancer V2 path.
contract BalancerOracleStuckTest is Test {
    MockToken2 internal olas;
    MockToken2 internal weth;
    VaultPoolTokensStub internal vault;
    BalancerPriceOracle internal oracle;
    BuyBackBurnerBalancer internal bbb;

    uint256 internal constant SLIPPAGE = 10; // %
    uint256 internal constant WETH_BAL = 1_000 ether;

    function _setPrice(uint256 olasPerWeth1e18) internal {
        // OLAS balance / WETH balance = price
        vault.setBalances(WETH_BAL, (WETH_BAL * olasPerWeth1e18) / 1e18);
    }

    function setUp() public {
        vm.warp(1_700_000_000);
        olas = new MockToken2("OLAS", "OLAS");
        weth = new MockToken2("WETH", "WETH");
        vault = new VaultPoolTokensStub(address(weth), address(olas));
        _setPrice(1e18 * 10_000); // 10k OLAS per WETH

        oracle = new BalancerPriceOracle(address(olas), address(weth), SLIPPAGE, 900, address(vault), bytes32(uint256(1)));

        BuyBackBurnerBalancer impl = new BuyBackBurnerBalancer(address(0x1001), address(0x1002), address(0x1003), address(0x1004));
        address[] memory accounts = new address[](4);
        accounts[0] = address(olas);
        accounts[1] = address(weth);
        accounts[2] = address(oracle);
        accounts[3] = address(vault);
        bytes memory payload = abi.encode(accounts, bytes32(uint256(1)), SLIPPAGE);
        bbb = BuyBackBurnerBalancer(address(new BuyBackBurnerProxy(address(impl), abi.encodeWithSignature("initialize(bytes)", payload))));

        address[] memory secondTokens = new address[](1);
        secondTokens[0] = address(weth);
        address[] memory oracles = new address[](1);
        oracles[0] = address(oracle);
        bbb.setV2Oracles(secondTokens, oracles);
        weth.mint(address(bbb), 10 ether);
    }

    function testOracleBricksAfterOrganicTrend() public {
        uint256 price = 1e18 * 10_000;
        // Local clock: via-IR caches block.timestamp inside a function
        uint256 t = block.timestamp;

        // 180 days of normal life, price flat, keepers update the oracle every day through BuyBackBurner
        for (uint256 d = 0; d < 180; ++d) {
            t += 1 days;
            vm.warp(t);
            bbb.updateOraclePrice(address(weth));
        }
        vm.warp(t + 1 hours);
        assertTrue(oracle.validatePrice(SLIPPAGE));

        // OLAS price drifts organically by 0.5% per day for 60 days (no attacker, no manipulation)
        uint256 failedUpdates;
        for (uint256 d = 0; d < 60; ++d) {
            t += 1 days;
            vm.warp(t);
            price = (price * 1005) / 1000;
            _setPrice(price);
            try bbb.updateOraclePrice(address(weth)) {}
            catch {
                ++failedUpdates;
            }
        }
        (, , uint256 averagePrice) = oracle.snapshotHistory();
        console.log("spot price       ", price);
        console.log("oracle average   ", averagePrice);
        console.log("failed updates   ", failedUpdates);
        assertGt(failedUpdates, 30);

        // Then the market stays flat at the new level for a whole year: the oracle never recovers
        for (uint256 d = 0; d < 365; ++d) {
            t += 1 days;
            vm.warp(t);
            vm.expectRevert(bytes("Oracle price update failed"));
            bbb.updateOraclePrice(address(weth));
        }
        vm.warp(t + 1 hours);
        assertFalse(oracle.validatePrice(SLIPPAGE));

        // V2 buy back is permanently unusable
        vm.expectRevert(bytes("Before swap slippage limit is breached"));
        bbb.buyBack(address(weth), 0);
    }
}
