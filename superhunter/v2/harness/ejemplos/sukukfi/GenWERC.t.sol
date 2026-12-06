// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Validación del generador de SUPERHUNTER v2: handler generado + regla genérica del TESTIGO.
// El setUp es lo único escrito a mano: despliega el protocolo y le da al testigo una posición normal.
import {Test} from "forge-std/Test.sol";
import {HandlerWERC7575Vault} from "./HandlerWERC7575Vault.sol";
import {WERC7575ShareToken} from "../../src/WERC7575ShareToken.sol";
import {WERC7575Vault} from "../../src/WERC7575Vault.sol";
import {ERC20Faucet} from "../../src/ERC20Faucet.sol";

contract GenWERCSuite is Test {
    WERC7575ShareToken share;
    WERC7575Vault vault;
    ERC20Faucet token;
    HandlerWERC7575Vault h;
    address constant TESTIGO = address(0x7E571C0);
    uint256 valorInicial;

    function setUp() public {
        uint256 pk = 0xA11CE;
        token = new ERC20Faucet("T", "T", 1e30);
        share = new WERC7575ShareToken("S", "S");
        vault = new WERC7575Vault(address(token), share);
        share.registerVault(address(token), address(vault));
        share.setKycAdmin(address(this));
        share.setValidator(vm.addr(pk));
        h = new HandlerWERC7575Vault(address(vault), address(this), 3);
        // todos los actores con KYC, saldo y aprobación (uso normal del protocolo)
        address[6] memory todos = [address(0xB0B0), address(0xB0B1), address(0xB0B2), address(0x5AB07EAD0), address(0xA7AC4E7E), TESTIGO];
        for (uint256 i = 0; i < todos.length; i++) {
            share.setKycVerified(todos[i], true);
            token.transfer(todos[i], 1e24);
            vm.prank(todos[i]);
            token.approve(address(vault), type(uint256).max);
        }
        // el testigo deposita y tiene su autorización propia de retiro firmada por el validador (flujo normal)
        vm.prank(TESTIGO);
        vault.deposit(1000e18, TESTIGO);
        bytes32 st = keccak256(abi.encode(keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                                          TESTIGO, TESTIGO, type(uint256).max, share.nonces(TESTIGO), block.timestamp + 365 days));
        bytes32 dig = keccak256(abi.encodePacked("\x19\x01", share.DOMAIN_SEPARATOR(), st));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, dig);
        share.permit(TESTIGO, TESTIGO, type(uint256).max, block.timestamp + 365 days, v, r, s);
        h.agregarMonto(1000e18);
        valorInicial = vault.convertToAssets(share.balanceOf(TESTIGO));
        targetContract(address(h));
    }

    /// Regla genérica: el testigo nunca actúa, así que su valor no puede bajar.
    function invariant_testigo_no_pierde() public view {
        assertGe(vault.convertToAssets(share.balanceOf(TESTIGO)) + 1, valorInicial, "el testigo perdio sin actuar");
    }
}
