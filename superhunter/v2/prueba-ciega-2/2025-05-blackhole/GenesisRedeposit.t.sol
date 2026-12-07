// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import "./BlackholeBase.sol";
import {GenesisPoolManager} from "contracts/GenesisPoolManager.sol";
import {GenesisPoolFactory} from "contracts/factories/GenesisPoolFactory.sol";
import {AuctionFactory} from "contracts/factories/AuctionFactory.sol";
import {FixedAuction} from "contracts/FixedAuction.sol";
import {GenesisPool} from "contracts/GenesisPool.sol";
import {IGenesisPoolBase} from "contracts/interfaces/IGenesisPoolBase.sol";

/// N-07: GenesisPoolManager.depositNativeToken reutiliza el GenesisPool vivo del token (getGenesisPool) y vuelve a
/// llamar setGenesisPoolInfo, que sobreescribe genesisInfo (incl. fundingToken), las asignaciones y el estado
/// (-> NATIVE_TOKEN_DEPOSITED) aunque ya haya depositos de usuarios. El dueno del token puede hacerlo en cualquier
/// momento antes del lanzamiento: los depositos quedan sin salida (claimDeposits paga en el NUEVO fundingToken).
contract GenesisRedepositTest is BlackholeBase {
    GenesisPoolManager gpm;
    GenesisPoolFactory gpf;
    MockERC20 nativeTok;
    address project = address(0x9A01);
    address user = address(0x5E5);

    function setUp() public {
        _deploy();
        th.whitelistConnector(address(tokB));
        nativeTok = new MockERC20("NAT");

        gpf = new GenesisPoolFactory();
        gpf.initialize(address(th));
        FixedAuction fa = new FixedAuction();
        fa.initialize();
        AuctionFactory af = new AuctionFactory();
        af.initialize(address(fa));
        gpm = new GenesisPoolManager();
        gpm.initialize(address(this), address(0xB0), address(pr), address(gm), address(pf), address(gpf), address(af), address(th));
        gpf.setGenesisManager(address(gpm));
        pf.setGenesisManager(address(gpm));
        gpm.whiteListUserAndToken(project, address(nativeTok));
    }

    function _info(address funding, uint256 start) internal view returns (IGenesisPoolBase.GenesisInfo memory g) {
        g.tokenOwner = project;
        g.nativeToken = address(nativeTok);
        g.fundingToken = funding;
        g.stable = false;
        g.duration = 2 * WEEK;
        g.threshold = 5000;
        g.supplyPercent = 1000;
        g.startPrice = 1;
        g.startTime = start;
    }

    function test_redeposito_resetea_pool_y_congela_depositos() public {
        nativeTok.mint(project, 1_000_001e18);
        vm.startPrank(project);
        nativeTok.approve(address(gpm), type(uint256).max);
        IGenesisPoolBase.TokenAllocation memory al;
        al.proposedNativeAmount = 1_000_000e18;
        al.proposedFundingAmount = 100_000e18;
        address pool = gpm.depositNativeToken(address(nativeTok), 0, _info(address(tokA), block.timestamp), al);
        vm.stopPrank();
        gpm.approveGenesisPool(address(nativeTok));

        // Un usuario aporta 50k tokA (connector) al genesis
        tokA.mint(user, 50_000e18);
        vm.startPrank(user);
        tokA.approve(pool, type(uint256).max);
        gpm.depositToken(pool, 50_000e18);
        vm.stopPrank();
        assertEq(GenesisPool(pool).userDeposits(user), 50_000e18);
        assertEq(uint256(GenesisPool(pool).poolStatus()), uint256(IGenesisPoolBase.PoolStatus.PRE_LISTING));

        // El duenio del proyecto vuelve a llamar depositNativeToken (sigue en whitelist) con otro fundingToken
        IGenesisPoolBase.TokenAllocation memory al2;
        al2.proposedNativeAmount = 1;
        al2.proposedFundingAmount = 1;
        vm.prank(project);
        address pool2 = gpm.depositNativeToken(address(nativeTok), 0, _info(address(tokB), block.timestamp), al2);
        assertEq(pool2, pool, "mismo pool reutilizado");
        assertEq(uint256(GenesisPool(pool).poolStatus()), uint256(IGenesisPoolBase.PoolStatus.NATIVE_TOKEN_DEPOSITED), "estado reseteado");

        // El usuario no puede salir; ni siquiera si la gobernanza rechaza el pool
        vm.prank(user);
        vm.expectRevert(bytes("INS"));
        GenesisPool(pool).claimDeposits();
        gpm.rejectGenesisPool(address(nativeTok));
        vm.prank(user);
        vm.expectRevert(bytes("ERC20: transfer amount exceeds balance")); // paga en tokB, que el pool no tiene
        GenesisPool(pool).claimDeposits();
        assertEq(tokA.balanceOf(pool), 50_000e18, "los 50k tokA quedan congelados");
        assertEq(tokA.balanceOf(user), 0);
    }
}
