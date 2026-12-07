// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

// SUPERHUNTER v2 - suite de invariantes para GPV2CompatibleAuction / BaseAuction / PriceManager.
// Reutiliza el despliegue completo de test/poc/C4PoC.t.sol (mocks del concurso, sin fork).
import {C4PoCBase as C4PoC} from "test/nexus/C4PoCBase.sol";
import {GPV2CompatibleAuction} from "src/GPV2CompatibleAuction.sol";
import {BaseAuction} from "src/BaseAuction.sol";
import {PriceManager} from "src/PriceManager.sol";
import {IERC20} from "@openzeppelin/contracts/interfaces/IERC20.sol";
import {GPv2Order} from "@cowprotocol/libraries/GPv2Order.sol";
import {IERC20 as CowIERC20} from "@cowprotocol/interfaces/IERC20.sol";
import {Test} from "forge-std/Test.sol";
import {console2} from "forge-std/console2.sol";

contract CallbackBidder {
  function auctionCallback(address, address assetOut, uint256 amountOut, bytes calldata) external {
    IERC20(assetOut).approve(msg.sender, amountOut);
  }

  function doBid(address auction, address asset, uint256 amount) external {
    GPV2CompatibleAuction(auction).bid(asset, amount, hex"01");
  }
}

contract AuctionHandler is Test {
  GPV2CompatibleAuction public auction;
  address public fa;
  address public link;
  address public weth;
  address public usdc;
  address public reserves;
  address public auctionAdmin;
  address public priceAdmin;
  address public settlement;
  address public relayer;
  address public cowSink = address(0xC0C0);
  bytes32 public wethFeed;
  bytes32 public usdcFeed;
  bytes32 public linkFeed;

  address[3] public eoas = [address(0xB0B0), address(0xB0B1), address(0xA7AC4E7E)];
  CallbackBidder public cb;

  mapping(address => uint256) public minted; // auctioned assets that entered the system
  uint256 public linkPaid; // LINK paid by bidders / CoW
  uint256 public violations;
  string public lastViolation;
  mapping(string => uint256) public exitos;

  uint256 public pWeth = 4_000e18;
  uint256 public pUsdc = 1e18;
  uint256 public pLink = 20e18;

  constructor(
    GPV2CompatibleAuction _auction,
    address _fa,
    address[3] memory toks,
    address[5] memory roles,
    bytes32[3] memory feeds
  ) {
    auction = _auction;
    fa = _fa;
    link = toks[0];
    weth = toks[1];
    usdc = toks[2];
    reserves = roles[0];
    auctionAdmin = roles[1];
    priceAdmin = roles[2];
    settlement = roles[3];
    relayer = roles[4];
    wethFeed = feeds[0];
    usdcFeed = feeds[1];
    linkFeed = feeds[2];
    cb = new CallbackBidder();
  }

  function _asset(uint256 s) internal view returns (address) {
    return s % 2 == 0 ? weth : usdc;
  }

  function _push() internal {
    bytes[] memory reps = new bytes[](3);
    bytes32[3] memory ctx;
    bytes32[] memory rs = new bytes32[](0);
    bytes32[] memory ss = new bytes32[](0);
    PriceManager.ReportV3 memory r;
    r.observationsTimestamp = uint32(block.timestamp);
    r.dataStreamsFeedId = wethFeed;
    r.price = int192(uint192(pWeth));
    reps[0] = abi.encode(ctx, abi.encode(r), rs, ss, bytes32(0));
    r.dataStreamsFeedId = usdcFeed;
    r.price = int192(uint192(pUsdc));
    reps[1] = abi.encode(ctx, abi.encode(r), rs, ss, bytes32(0));
    r.dataStreamsFeedId = linkFeed;
    r.price = int192(uint192(pLink));
    reps[2] = abi.encode(ctx, abi.encode(r), rs, ss, bytes32(0));
    vm.prank(priceAdmin);
    auction.transmit(reps);
  }

  // ---------------------------------------------------------------- acciones
  function h_fees(uint256 sAsset, uint256 sAmt) external {
    address a = _asset(sAsset);
    uint256 amt = a == weth ? bound(sAmt, 0, 200e18) : bound(sAmt, 0, 800_000e6);
    deal(a, fa, IERC20(a).balanceOf(fa) + amt);
    minted[a] += amt;
  }

  function h_upkeep() external {
    vm.startPrank(auctionAdmin);
    try auction.checkUpkeep("") returns (bool need, bytes memory data) {
      if (need) {
        try auction.performUpkeep(data) {
          exitos["performUpkeep"]++;
        } catch {}
      }
    } catch {}
    vm.stopPrank();
  }

  function h_warp(uint256 s) external {
    uint256 dt = bound(s, 1, 2 days);
    if (s % 5 == 0) dt = 1 days; // frontera exacta de duracion
    vm.warp(block.timestamp + dt);
    _push();
  }

  function h_moverPrecio(uint256 s1, uint256 s2) external {
    pWeth = bound(s1, 3_000e18, 5_000e18);
    pLink = bound(s2, 10e18, 30e18);
    _push();
  }

  function h_donar(uint256 sAsset, uint256 sAmt) external {
    address a = _asset(sAsset);
    uint256 amt = a == weth ? bound(sAmt, 0, 5e18) : bound(sAmt, 0, 10_000e6);
    deal(a, address(auction), IERC20(a).balanceOf(address(auction)) + amt);
    minted[a] += amt;
  }

  function _check(address a, uint256 amount, uint256 paid, string memory via) internal {
    (uint256 pin,,) = auction.getAssetPrice(a);
    (uint256 pout,,) = auction.getAssetPrice(link);
    BaseAuction.AssetParams memory p = auction.getAssetParams(a);
    // paid * pout / 1e18 >= amount * pin / 10^d * endMult / 1e18
    uint256 lhs = paid * pout * (10 ** p.decimals);
    uint256 rhs = amount * pin * uint256(p.endingPriceMultiplier) / 1e18;
    if (lhs < rhs) {
      violations++;
      lastViolation = via;
    }
  }

  function h_bid(uint256 sActor, uint256 sAsset, uint256 sAmt, bool conCallback) external {
    address a = _asset(sAsset);
    uint256 bal = IERC20(a).balanceOf(address(auction));
    if (bal == 0) return;
    uint256 amount = sAmt % 4 == 0 ? bal : bound(sAmt, 1, bal);
    uint256 quote = auction.getAssetOutAmount(a, amount, block.timestamp);
    if (quote == 0) return;
    address bidderAddr = conCallback ? address(cb) : eoas[sActor % 3];
    deal(link, bidderAddr, IERC20(link).balanceOf(bidderAddr) + quote);
    uint256 linkBefore = IERC20(link).balanceOf(bidderAddr);
    uint256 aBefore = IERC20(a).balanceOf(bidderAddr);
    bool ok;
    if (conCallback) {
      try cb.doBid(address(auction), a, amount) {
        ok = true;
      } catch {}
    } else {
      vm.startPrank(bidderAddr);
      IERC20(link).approve(address(auction), quote);
      try auction.bid(a, amount, "") {
        ok = true;
      } catch {}
      vm.stopPrank();
    }
    if (!ok) return;
    exitos["bid"]++;
    uint256 paid = linkBefore - IERC20(link).balanceOf(bidderAddr);
    uint256 got = IERC20(a).balanceOf(bidderAddr) - aBefore;
    linkPaid += paid;
    if (got != amount) {
      violations++;
      lastViolation = "bid: monto recibido distinto";
    }
    _check(a, amount, paid, "bid");
  }

  // Simula un settlement de CoW: valida via EIP-1271 y ejecuta un llenado parcial al precio limite.
  function h_cow(uint256 sAsset, uint256 sSell, uint256 sExec) external {
    address a = _asset(sAsset);
    uint256 bal = IERC20(a).balanceOf(address(auction));
    if (bal == 0) return;
    uint256 sellAmount = bound(sSell, 1, bal);
    uint256 buyAmount = auction.getAssetOutAmount(a, sellAmount, block.timestamp);
    if (buyAmount == 0) return;
    GPv2Order.Data memory o = GPv2Order.Data({
      sellToken: CowIERC20(a),
      buyToken: CowIERC20(link),
      receiver: address(auction),
      sellAmount: sellAmount,
      buyAmount: buyAmount,
      validTo: uint32(block.timestamp + 600),
      appData: bytes32(0),
      feeAmount: 0,
      kind: GPv2Order.KIND_SELL,
      partiallyFillable: true,
      sellTokenBalance: GPv2Order.BALANCE_ERC20,
      buyTokenBalance: GPv2Order.BALANCE_ERC20
    });
    bytes32 h = GPv2Order.hash(o, auction.getGPV2Settlement().domainSeparator());
    vm.prank(settlement);
    try auction.isValidSignature(h, abi.encode(o)) returns (bytes4 mv) {
      if (mv != auction.isValidSignature.selector) return;
    } catch {
      return;
    }
    uint256 exec = bound(sExec, 1, sellAmount);
    // ceilDiv como GPv2Settlement
    uint256 out = (exec * buyAmount + sellAmount - 1) / sellAmount;
    vm.prank(relayer);
    try IERC20(a).transferFrom(address(auction), cowSink, exec) {}
    catch {
      return;
    }
    deal(link, address(auction), IERC20(link).balanceOf(address(auction)) + out);
    linkPaid += out;
    exitos["cow"]++;
    _check(a, exec, out, "cow");
  }

  function bidderHoldings(address a) external view returns (uint256 s) {
    for (uint256 i; i < 3; ++i) s += IERC20(a).balanceOf(eoas[i]);
    s += IERC20(a).balanceOf(address(cb));
    s += IERC20(a).balanceOf(cowSink);
  }
}

contract AuctionInvariants is C4PoC {
  AuctionHandler h;

  function setUp() public override {
    super.setUp();
    h = new AuctionHandler(
      auction,
      address(feeAggregator),
      [address(mockLINK), address(mockWETH), address(mockUSDC)],
      [reserves, auctionAdmin, priceAdmin, address(mockGPV2Settlement), gpV2VaultRelayer],
      [i_mockWETHFeedId, i_mockUSDCFeedId, i_mockLINKFeedId]
    );
    vm.startPrank(owner);
    auction.grantRole(keccak256("PRICE_ADMIN_ROLE"), address(h));
    vm.stopPrank();
    targetContract(address(h));
    bytes4[] memory sel = new bytes4[](7);
    sel[0] = AuctionHandler.h_fees.selector;
    sel[1] = AuctionHandler.h_upkeep.selector;
    sel[2] = AuctionHandler.h_warp.selector;
    sel[3] = AuctionHandler.h_moverPrecio.selector;
    sel[4] = AuctionHandler.h_donar.selector;
    sel[5] = AuctionHandler.h_bid.selector;
    sel[6] = AuctionHandler.h_cow.selector;
    targetSelector(FuzzSelector({addr: address(h), selectors: sel}));
  }

  function afterInvariant() public view {
    console2.log("bids ok", h.exitos("bid"));
    console2.log("cow ok", h.exitos("cow"));
    console2.log("performUpkeep ok", h.exitos("performUpkeep"));
  }

  /// Ningun llenado (bid o CoW) paga menos que el precio del oraculo con el descuento maximo.
  function invariant_precio_tope_descuento() public view {
    assertEq(h.violations(), 0, h.lastViolation());
  }

  /// Conservacion: ningun activo subastado aparece ni desaparece.
  function invariant_conservacion() public view {
    address[2] memory as_ = [address(mockWETH), address(mockUSDC)];
    for (uint256 i; i < 2; ++i) {
      address a = as_[i];
      uint256 total = IERC20(a).balanceOf(address(feeAggregator)) + IERC20(a).balanceOf(address(auction))
        + h.bidderHoldings(a);
      assertEq(total, h.minted(a), "conservacion");
    }
  }

  /// Todo el LINK pagado termina en la reserva o sigue en la subasta.
  function invariant_link_llega_a_reserva() public view {
    assertEq(
      IERC20(address(mockLINK)).balanceOf(reserves) + IERC20(address(mockLINK)).balanceOf(address(auction)),
      h.linkPaid(),
      "LINK"
    );
  }

  /// Siempre se pueden cerrar las subastas vencidas y no queda activo subastado en la subasta.
  function invariant_siempre_se_cierra() public {
    uint256 snap = vm.snapshotState();
    vm.warp(block.timestamp + 2 days);
    _refreshPrices();
    vm.stopPrank();
    vm.startPrank(auctionAdmin);
    (bool need, bytes memory data) = auction.checkUpkeep("");
    if (need) auction.performUpkeep(data);
    vm.stopPrank();
    // tras cerrar, ninguna subasta queda viva vencida
    assertEq(auction.getAuctionStart(address(mockWETH)) == 0 || block.timestamp - auction.getAuctionStart(address(mockWETH)) <= 1 days, true, "weth viva vencida");
    assertEq(auction.getAuctionStart(address(mockUSDC)) == 0 || block.timestamp - auction.getAuctionStart(address(mockUSDC)) <= 1 days, true, "usdc viva vencida");
    vm.revertToState(snap);
  }
}
