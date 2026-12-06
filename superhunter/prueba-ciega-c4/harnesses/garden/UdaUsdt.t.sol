// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {Test} from "forge-std/Test.sol";
import {HTLC} from "../../src/swap/HTLC.sol";
import {HTLCRegistry} from "../../src/swap/HTLCRegistry.sol";

/// Token tipo USDT: approve/transfer no devuelven bool.
contract NoReturnToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    function mint(address to, uint256 a) external { balanceOf[to] += a; }
    function approve(address s, uint256 a) external { allowance[msg.sender][s] = a; }
    function transfer(address to, uint256 a) external { balanceOf[msg.sender] -= a; balanceOf[to] += a; }
    function transferFrom(address f, address to, uint256 a) external { allowance[f][msg.sender] -= a; balanceOf[f] -= a; balanceOf[to] += a; }
}

/// Hallazgo candidato: UniqueDepositAddress.initialize usa IERC20.approve (espera bool). Con un token tipo USDT
/// la creación revierte entera; el dinero ya depositado en la dirección predicha queda sin código ni forma de recuperarlo.
contract UdaUsdtPoC is Test {
    function test_deposito_usdt_queda_atrapado() public {
        NoReturnToken usdt = new NoReturnToken();
        HTLC htlc = new HTLC();
        htlc.initialise(address(usdt));
        HTLCRegistry reg = new HTLCRegistry(address(this));
        reg.addHTLC(address(htlc));
        address refund = address(0xBEEF);
        address redeemer = address(0xCAFE);
        address uda = reg.getERC20Address(address(htlc), refund, redeemer, 100, bytes32(uint256(7)), 1000e6, "");
        usdt.mint(uda, 1000e6); // el usuario deposita como indica Garden
        vm.expectRevert();
        reg.createERC20SwapAddress(address(htlc), refund, redeemer, 100, bytes32(uint256(7)), 1000e6, "");
        assertEq(uda.code.length, 0, "no hay contrato en la direccion: nadie puede mover esos fondos");
        assertEq(usdt.balanceOf(uda), 1000e6);
    }
}
