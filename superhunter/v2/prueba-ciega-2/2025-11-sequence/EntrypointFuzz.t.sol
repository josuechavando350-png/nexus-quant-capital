// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {TrailsIntentEntrypoint} from "src/TrailsIntentEntrypoint.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";

contract PermitToken is ERC20, ERC20Permit {
    constructor() ERC20("P", "P") ERC20Permit("P") {}

    function mint(address to, uint256 a) external {
        _mint(to, a);
    }
}

contract EPHandler is Test {
    TrailsIntentEntrypoint public ep;
    PermitToken public tok;
    uint256 public userPk = 0xA11CE;
    address public user;
    address public constant TESTIGO = address(0x7E571C0); // approved max, never signs
    address public constant ATACANTE = address(0xA7AC4E7E);
    uint256 public signedOut; // amount+fee the user actually authorised and that executed

    constructor() {
        ep = new TrailsIntentEntrypoint();
        tok = new PermitToken();
        user = vm.addr(userPk);
        tok.mint(user, 1e30);
        tok.mint(TESTIGO, 1e30);
        vm.prank(user);
        tok.approve(address(ep), type(uint256).max);
        vm.prank(TESTIGO);
        tok.approve(address(ep), type(uint256).max);
    }

    function _sig(uint256 amount, address intent, uint256 deadline, uint256 nonce, uint256 fee, address fc)
        internal
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 h = keccak256(
            abi.encode(
                ep.TRAILS_INTENT_TYPEHASH(), user, address(tok), amount, intent, deadline, block.chainid, nonce, fee, fc
            )
        );
        return vm.sign(userPk, keccak256(abi.encodePacked("\x19\x01", ep.DOMAIN_SEPARATOR(), h)));
    }

    /// honest relayer executes a signed intent
    function h_deposito(uint256 sAmt, uint256 sFee) external {
        uint256 amount = 1 + sAmt % 1e24;
        uint256 fee = sFee % 1e22;
        uint256 n = ep.nonces(user);
        (uint8 v, bytes32 r, bytes32 s) = _sig(amount, address(0xBEEF), block.timestamp + 1, n, fee, address(0xFEE));
        ep.depositToIntent(user, address(tok), amount, address(0xBEEF), block.timestamp + 1, n, fee, address(0xFEE), v, r, s);
        signedOut += amount + fee;
    }

    /// attacker replays / tampers a signed intent (other amount, other intent address, other fee, other user)
    function h_atacante(uint256 sAmt, uint256 sFee, uint8 which) external {
        uint256 amount = 1 + sAmt % 1e24;
        uint256 fee = sFee % 1e22;
        uint256 n = ep.nonces(user);
        (uint8 v, bytes32 r, bytes32 s) = _sig(amount, address(0xBEEF), block.timestamp + 1, n, fee, address(0xFEE));
        address u = user;
        address intent = address(0xBEEF);
        address fc = address(0xFEE);
        uint256 nn = n;
        if (which % 5 == 0) amount += 1;
        else if (which % 5 == 1) intent = ATACANTE;
        else if (which % 5 == 2) fc = ATACANTE;
        else if (which % 5 == 3) u = TESTIGO;
        else nn = n == 0 ? 0 : n - 1; // replay old nonce
        if (which % 5 == 4 && n == 0) return;
        vm.prank(ATACANTE);
        try ep.depositToIntent(u, address(tok), amount, intent, block.timestamp + 1, nn, fee, fc, v, r, s) {} catch {}
    }
}

contract EntrypointFuzz is Test {
    EPHandler h;

    function setUp() public {
        h = new EPHandler();
        targetContract(address(h));
    }

    function invariant_testigo_no_pierde() public view {
        assertEq(h.tok().balanceOf(h.TESTIGO()), 1e30);
    }

    function invariant_usuario_solo_paga_lo_firmado() public view {
        assertEq(1e30 - h.tok().balanceOf(h.user()), h.signedOut());
        assertEq(h.tok().balanceOf(h.ATACANTE()), 0);
    }
}
