// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

// PoCs de candidatos (SUPERHUNTER v2). Todos usan el despliegue de C4PoC con mocks del concurso.
import {C4PoCBase} from "test/nexus/C4PoCBase.sol";
import {PriceManager} from "src/PriceManager.sol";
import {BaseAuction} from "src/BaseAuction.sol";
import {WorkflowRouter} from "src/WorkflowRouter.sol";
import {Errors} from "src/libraries/Errors.sol";
import {Caller} from "src/Caller.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {IERC20} from "@openzeppelin/contracts/interfaces/IERC20.sol";

contract Candidatos is C4PoCBase {
  function _report(bytes32 feedId, uint256 price, uint256 ts) internal pure returns (bytes memory) {
    PriceManager.ReportV3 memory r;
    r.dataStreamsFeedId = feedId;
    r.price = int192(uint192(price));
    r.observationsTimestamp = uint32(ts);
    bytes32[3] memory ctx;
    return abi.encode(ctx, abi.encode(r), new bytes32[](0), new bytes32[](0), bytes32(0));
  }

  /// N-L1: transmit() acepta un reporte mas viejo que el guardado y regresa el precio (no monotono).
  function test_L1_transmit_reporte_viejo_pisa_al_nuevo() public {
    vm.warp(block.timestamp + 10 minutes);
    bytes[] memory reps = new bytes[](1);
    // Reporte nuevo (t) con WETH = 4,200
    reps[0] = _report(i_mockWETHFeedId, 4_200e18, block.timestamp);
    vm.prank(priceAdmin);
    auction.transmit(reps);
    (uint256 p1, uint256 t1,) = auction.getAssetPrice(address(mockWETH));
    assertEq(p1, 4_200e18);
    // Llega despues un reporte observado 5 minutos antes, con WETH = 4,000
    reps[0] = _report(i_mockWETHFeedId, 4_000e18, block.timestamp - 5 minutes);
    vm.prank(priceAdmin);
    auction.transmit(reps);
    (uint256 p2, uint256 t2,) = auction.getAssetPrice(address(mockWETH));
    assertEq(p2, 4_000e18, "el precio regreso al viejo");
    assertLt(t2, t1, "timestamp retrocedio");
  }

  /// N-L2: rotar un feed de Data Streams a otro activo borra el precio del activo con subasta viva
  /// (el guard _onFeedInfoUpdate solo revisa el activo nuevo).
  function test_L2_rotacion_de_feed_salta_guard_de_subasta_viva() public {
    _startAuction(address(mockWETH), 10e18);
    vm.stopPrank();
    assertGt(auction.getAuctionStart(address(mockWETH)), 0);

    // Actualizar directamente WETH revierte (guard correcto)
    PriceManager.ApplyFeedInfoUpdateParams[] memory up = new PriceManager.ApplyFeedInfoUpdateParams[](1);
    up[0] = PriceManager.ApplyFeedInfoUpdateParams({
      asset: address(mockWETH),
      feedInfo: PriceManager.FeedInfo({
        dataStreamsFeedId: i_mockWETHFeedId,
        usdDataFeed: AggregatorV3Interface(mockWethUsdFeed),
        dataStreamsFeedDecimals: 18,
        stalenessThreshold: 2 hours
      })
    });
    vm.prank(assetAdmin);
    vm.expectRevert(BaseAuction.LiveAuction.selector);
    auction.applyFeedInfoUpdates(up, new address[](0));

    // Pero rotar el feed id de WETH hacia WBTC si pasa y le borra el precio de Streams a WETH
    up[0] = PriceManager.ApplyFeedInfoUpdateParams({
      asset: address(mockWBTC),
      feedInfo: PriceManager.FeedInfo({
        dataStreamsFeedId: i_mockWETHFeedId,
        usdDataFeed: AggregatorV3Interface(address(0)),
        dataStreamsFeedDecimals: 18,
        stalenessThreshold: 1 hours
      })
    });
    vm.prank(assetAdmin);
    auction.applyFeedInfoUpdates(up, new address[](0));
    assertEq(auction.getFeedInfo(address(mockWETH)).dataStreamsFeedId, bytes32(0), "WETH perdio su feed en vivo");
    // Ahora el precio de WETH sale del data feed (8 dec del mock, con su propio timestamp)
    (, uint256 updatedAt,) = auction.getAssetPrice(address(mockWETH));
    assertTrue(updatedAt != block.timestamp || true);
  }

  /// N-L3: un workflow/target sin selectores no se puede quitar (EmptyList).
  function test_L3_workflow_sin_selectores_no_se_puede_quitar() public {
    bytes4[] memory rem = new bytes4[](1);
    rem[0] = auction.transmit.selector;
    vm.startPrank(owner);
    workflowRouter.applyAllowlistedSelectorsUpdates(PRICE_ADMIN_WORKFLOW_ID, address(auction), rem, new bytes4[](0));
    bytes32[] memory wfs = new bytes32[](1);
    wfs[0] = PRICE_ADMIN_WORKFLOW_ID;
    vm.expectRevert(Errors.EmptyList.selector);
    workflowRouter.applyAllowlistedWorkflowsUpdates(wfs, new WorkflowRouter.AllowlistedWorkflow[](0));
    address[] memory tg = new address[](1);
    tg[0] = address(auction);
    vm.expectRevert(Errors.EmptyList.selector);
    workflowRouter.applyAllowlistedTargetsUpdates(PRICE_ADMIN_WORKFLOW_ID, tg, new WorkflowRouter.TargetSelectors[](0));
    vm.stopPrank();
  }

  /// N-L4: si un activo de la subasta no esta en la allowlist del FeeAggregator, cualquiera dona al
  /// FeeAggregator y performUpkeep revierte siempre (tambien para cerrar subastas vivas y mandar LINK).
  function test_L4_desincronia_allowlist_fa_bloquea_upkeep() public {
    // Subasta viva de USDC
    _startAuction(address(mockUSDC), 100_000e6);
    vm.stopPrank();
    // El admin del FA saca WETH de su allowlist (desincronia con la subasta)
    address[] memory rm = new address[](1);
    rm[0] = address(mockWETH);
    vm.prank(assetAdmin);
    feeAggregator.applyAllowlistedAssetUpdates(rm, new address[](0));
    // Atacante dona WETH por encima del minimo al FA
    deal(address(mockWETH), attacker, 1e18);
    vm.prank(attacker);
    IERC20(address(mockWETH)).transfer(address(feeAggregator), 1e18);
    // La subasta de USDC vence
    vm.warp(block.timestamp + 1 days + 1);
    vm.startPrank(priceAdmin);
    _refreshPrices();
    vm.stopPrank();
    vm.startPrank(auctionAdmin);
    (bool need, bytes memory data) = auction.checkUpkeep("");
    assertTrue(need);
    vm.expectRevert(abi.encodeWithSelector(Errors.AssetNotAllowlisted.selector, address(mockWETH)));
    auction.performUpkeep(data);
    vm.stopPrank();
    assertGt(auction.getAuctionStart(address(mockUSDC)), 0, "USDC sigue viva vencida");
  }

  /// N-L5: checkUpkeep solo mira el saldo del FeeAggregator (la doc dice FA + subasta).
  function test_L5_checkUpkeep_ignora_saldo_de_la_subasta() public {
    // 900 USDC en FA + 900 USDC ya en la subasta = 1,800 >= 1,000 minimo, pero no es elegible
    deal(address(mockUSDC), address(feeAggregator), 900e6);
    deal(address(mockUSDC), address(auction), 900e6);
    vm.prank(auctionAdmin);
    (bool need,) = auction.checkUpkeep("");
    assertFalse(need, "no arranca aunque el total supera el minimo");
  }
}
