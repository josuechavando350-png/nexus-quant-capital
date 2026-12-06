// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

/* Prueba ciega NEXUS SUPERHUNTER — Merkl (Code4rena 2025-11).
   Reglas del README que se prueban:
   - Nadie usa el depósito previo de otro sin permiso (allowance).
   - El contrato siempre tiene al menos lo que debe a los creadores. */

import { Test } from "forge-std/Test.sol";
import { Fixture } from "../Fixture.t.sol";
import { CampaignParameters } from "../../contracts/struct/CampaignParameters.sol";
import { DistributionCreatorWithDistributions } from "../../contracts/DistributionCreatorWithDistributions.sol";
import { MockTokenPermit } from "../../contracts/mock/MockTokenPermit.sol";

contract PreDepositHandler is Test {
    DistributionCreatorWithDistributions public c;
    MockTokenPermit public t;
    address[3] public actors;
    mapping(address => uint256) public dep;
    mapping(address => uint256) public wd;
    mapping(address => uint256) public ownSpend;
    mapping(address => uint256) public opSpend;
    mapping(address => uint256) public granted;
    uint32 nonce;

    constructor(DistributionCreatorWithDistributions _c, MockTokenPermit _t, address[3] memory _a) {
        c = _c; t = _t; actors = _a;
    }

    function deposit(uint8 i, uint96 amt) external {
        address a = actors[i % 3];
        uint256 x = bound(amt, 1, t.balanceOf(a) / 4 + 1);
        vm.prank(a);
        c.increaseTokenBalance(a, address(t), x);
        dep[a] += x;
    }

    function withdraw(uint8 i, uint96 amt) external {
        address a = actors[i % 3];
        uint256 bal = c.creatorBalance(a, address(t));
        if (bal == 0) return;
        uint256 x = bound(amt, 1, bal);
        vm.prank(a);
        c.decreaseTokenBalance(a, address(t), a, x);
        wd[a] += x;
    }

    function allow(uint8 i, uint8 j, uint96 amt) external {
        address a = actors[i % 3];
        address b = actors[j % 3];
        if (a == b) return;
        uint256 x = bound(amt, 1, 1e24);
        vm.prank(a);
        c.increaseTokenAllowance(a, b, address(t), x);
        granted[a] += x;
    }

    function create(uint8 i, uint8 who, uint96 amt, uint32 dur) external {
        address caller = actors[i % 3];
        address cr = who % 4 == 3 ? address(0) : actors[who % 4];
        address effective = cr == address(0) ? caller : cr;
        uint256 x = bound(amt, 1e12, 1e22);
        uint32 d = uint32(bound(dur, 3600, 30 days));
        CampaignParameters memory p = CampaignParameters({
            campaignId: bytes32(0), creator: cr, rewardToken: address(t), amount: x,
            campaignType: 1, startTimestamp: uint32(block.timestamp + 1), duration: d,
            campaignData: abi.encode(++nonce)
        });
        uint256 before = c.creatorBalance(effective, address(t));
        vm.prank(caller);
        try c.createCampaign(p) {} catch { return; }
        uint256 afterB = c.creatorBalance(effective, address(t));
        if (afterB < before) {
            if (effective == caller) ownSpend[effective] += before - afterB;
            else opSpend[effective] += before - afterB;
        }
    }
}

contract PreDepositSuite is Fixture {
    PreDepositHandler h;
    address eve = address(0xE7E);

    function setUp() public override {
        super.setUp();
        vm.startPrank(guardian);
        address[] memory tokens = new address[](1);
        uint256[] memory amounts = new uint256[](1);
        tokens[0] = address(angle);
        amounts[0] = 1e8;
        creator.setRewardTokenMinAmounts(tokens, amounts);
        creator.toggleSigningWhitelist(alice);
        creator.toggleSigningWhitelist(charlie);
        creator.toggleSigningWhitelist(eve);
        vm.stopPrank();
        address[3] memory a = [alice, charlie, eve];
        for (uint256 k; k < 3; k++) {
            angle.mint(a[k], 1e26);
            vm.prank(a[k]);
            angle.approve(address(creator), type(uint256).max);
        }
        h = new PreDepositHandler(creator, angle, a);
        targetContract(address(h));
    }

    function invariant_nadie_gasta_deposito_ajeno_sin_permiso() public view {
        address[3] memory a = [alice, charlie, eve];
        for (uint256 k; k < 3; k++) {
            require(h.opSpend(a[k]) <= h.granted(a[k]), "gasto ajeno sin permiso");
            require(
                creator.creatorBalance(a[k], address(angle)) ==
                    h.dep(a[k]) - h.wd(a[k]) - h.ownSpend(a[k]) - h.opSpend(a[k]),
                "saldo de creador descuadrado"
            );
        }
    }

    function invariant_solvencia() public view {
        uint256 sum = creator.creatorBalance(alice, address(angle)) + creator.creatorBalance(charlie, address(angle)) +
            creator.creatorBalance(eve, address(angle));
        require(angle.balanceOf(address(creator)) >= sum, "insolvente");
    }
}
