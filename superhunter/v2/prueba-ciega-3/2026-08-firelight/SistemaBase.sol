// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// Despliegue de punta a punta con los contratos reales (vault + CoverNFT + CoverOrderAllocator + IncidentManager),
// detrás de proxies ERC1967, como en los fixtures del proyecto pero sin mocks del vault.
import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {FirelightVault} from "../../contracts/core/FirelightVault.sol";
import {CoverNFT} from "../../contracts/core/CoverNFT.sol";
import {CoverOrderAllocator} from "../../contracts/core/CoverOrderAllocator.sol";
import {IncidentManager} from "../../contracts/core/IncidentManager.sol";
import {ICoverOrderAllocator} from "../../contracts/core/interfaces/ICoverOrderAllocator.sol";
import {IIncidentManager} from "../../contracts/core/interfaces/IIncidentManager.sol";
import {IFirelightVault} from "../../contracts/core/interfaces/IFirelightVault.sol";
import {IAggregatorV3} from "../../contracts/core/interfaces/IAggregatorV3.sol";
import {MockERC20} from "../../contracts/test/MockERC20.sol";
import {MockPriceFeed} from "../../contracts/test/MockPriceFeed.sol";

abstract contract SistemaBase is Test {
    uint48 constant DUR = 7 days;
    MockERC20 fxrp; // activo del vault, 6 decimales
    MockERC20 usdc; // token del first-loss buffer y de primas, 6 decimales
    MockPriceFeed feed; // XRP/USD, 8 decimales
    FirelightVault vault;
    CoverNFT nft;
    CoverOrderAllocator alloc;
    IncidentManager im;

    address lp1 = address(0x1111);
    address lp2 = address(0x2222);
    address buyer = address(0xB0B);
    address flb = address(0xF1B); // billetera custodio del first-loss buffer
    address receptor = address(0x9A70); // payoutReceiver de IncidentManager
    address collector = address(0xC011);
    address atacante = address(0xA7AC4E7E);

    bytes32 marketId;
    string constant PROTO = "morpho";
    bytes32 constant MKT = keccak256("market-A");

    function _px() internal {
        feed.setLatestRoundData(1, 2e8, block.timestamp, block.timestamp, 1); // 2 USD por XRP
    }

    function _deploySistema() internal {
        vm.warp(1_800_000_000);
        fxrp = new MockERC20("FXRP", "FXRP", 6);
        usdc = new MockERC20("USDC", "USDC", 6);
        feed = new MockPriceFeed(8, 2e8);

        // Vault
        FirelightVault.InitParams memory p = FirelightVault.InitParams({
            defaultAdmin: address(this),
            limitUpdater: address(this),
            blocklister: address(this),
            pauser: address(this),
            periodConfigurationUpdater: address(this),
            rescuer: address(this),
            depositLimit: 1e30,
            periodConfigurationDuration: DUR
        });
        vault = FirelightVault(
            address(
                new ERC1967Proxy(
                    address(new FirelightVault()),
                    abi.encodeCall(FirelightVault.initialize, (IERC20(address(fxrp)), "fFXRP", "fFXRP", abi.encode(p)))
                )
            )
        );

        // CoverNFT
        nft = CoverNFT(
            address(
                new ERC1967Proxy(
                    address(new CoverNFT()),
                    abi.encodeCall(CoverNFT.initialize, ("Cover", "COV", "", address(this), address(0), address(0), address(0)))
                )
            )
        );

        // CoverOrderAllocator
        ICoverOrderAllocator.InitParams memory ip;
        ip.vault = IFirelightVault(address(vault));
        ip.premiumCollector = collector;
        ip.coverNFT = nft;
        ip.priceFeedAdapter = IAggregatorV3(address(feed));
        ip.maxPriceAge = 1 hours;
        ip.premiumTokens = new address[](1);
        ip.premiumTokens[0] = address(usdc);
        ip.admin = address(this);
        ip.adminRole = address(this);
        ip.curatorRole = address(this);
        ip.allocatorRole = address(this);
        ip.configAdminRole = address(this);
        ip.initialProtocolConcentrations = new ICoverOrderAllocator.ProtocolConcentrationInput[](1);
        ip.initialProtocolConcentrations[0] = ICoverOrderAllocator.ProtocolConcentrationInput(1, PROTO, 10_000);
        ip.newMarkets = new ICoverOrderAllocator.Market[](1);
        ip.newMarkets[0] = ICoverOrderAllocator.Market(1, PROTO, MKT);
        ip.capacityConfig = ICoverOrderAllocator.CapacityConfig({
            minCAR: 12_000,
            firstLossBufferToken: IERC20(address(usdc)),
            firstLossBuffer: flb,
            effectiveLeverage: 24_000,
            minOrderMarketCoverAmount: 1,
            divergenceToleranceBps: 0
        });
        alloc = CoverOrderAllocator(
            address(new ERC1967Proxy(address(new CoverOrderAllocator()), abi.encodeCall(CoverOrderAllocator.initialize, (ip))))
        );
        marketId = keccak256(abi.encode(uint64(1), PROTO, MKT));
        nft.grantRole(nft.MINTER_ROLE(), address(alloc));

        // IncidentManager
        im = IncidentManager(
            address(
                new ERC1967Proxy(
                    address(new IncidentManager()),
                    abi.encodeCall(
                        IncidentManager.initialize,
                        (
                            address(this),
                            address(this),
                            address(this),
                            address(this),
                            address(this),
                            address(this),
                            address(this),
                            address(this),
                            receptor,
                            ICoverOrderAllocator(address(alloc)),
                            IAggregatorV3(address(feed)),
                            1 hours
                        )
                    )
                )
            )
        );

        // Cableado de roles en el vault (lo que haría el despliegue real)
        vault.grantRole(vault.PAYOUT_ROLE(), address(im));
        vault.grantRole(vault.INCIDENT_ROLE(), address(im));
        vault.grantRole(vault.PAYOUT_ALLOWLIST_ROLE(), address(this));
        vault.addToPayoutAllowlist(receptor);

        // LPs depositan en el periodo 0
        _depositar(lp1, 1_000_000e6);
        _depositar(lp2, 1_000_000e6);
        // el comprador tiene USDC para la prima
        usdc.mint(buyer, 1_000_000e6);
        vm.prank(buyer);
        usdc.approve(address(alloc), type(uint256).max);
    }

    function _depositar(address quien, uint256 m) internal {
        fxrp.mint(quien, m);
        vm.startPrank(quien);
        fxrp.approve(address(vault), m);
        vault.deposit(m, quien);
        vm.stopPrank();
    }

    function _alInicioDelPeriodo(uint256 per, uint256 offset) internal {
        IFirelightVault.PeriodConfiguration memory pc = IFirelightVault(address(vault)).periodConfigurationAtNumber(per);
        vm.warp(uint256(pc.epoch) + (per - pc.startingPeriod) * pc.duration + offset);
        _px();
    }

    /// Crea una orden (periodo actual + 1) por `cover` USD canónicos en el único mercado.
    function _crearOrden(uint256 cover) internal returns (uint256 id) {
        ICoverOrderAllocator.MarketAllocationInput[] memory m = new ICoverOrderAllocator.MarketAllocationInput[](1);
        m[0] = ICoverOrderAllocator.MarketAllocationInput(marketId, 500, cover); // 5% anual
        id = alloc.createCoverOrder(buyer, buyer, "beneficiario", address(usdc), m, ICoverOrderAllocator.CoverOrderType.NEW);
    }

    function _asignacion(uint256 cover) internal view returns (ICoverOrderAllocator.MarketCoverAllocation[] memory a) {
        a = new ICoverOrderAllocator.MarketCoverAllocation[](1);
        a[0] = ICoverOrderAllocator.MarketCoverAllocation(marketId, cover);
    }

    /// Árbol de una hoja: root = hoja, prueba vacía.
    function _commitYSettle(uint256 id, uint256 cover) internal {
        ICoverOrderAllocator.MarketCoverAllocation[] memory a = _asignacion(cover);
        bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(id, a))));
        alloc.commitAllocation(vault.currentPeriod(), leaf, cover, cover);
        alloc.settleCoverOrder(id, a, new bytes32[](0));
    }

    /// Incidente capturado en `ts`, con una pérdida evaluada de `loss` USD canónicos para la orden `id`.
    function _incidenteListo(uint48 ts, uint256 id, uint256 loss, bytes32 ref) internal returns (uint256 incId) {
        incId = im.createIncident(ts, "hack", ref);
        im.confirmIncident(incId, "ipfs://reporte");
        IIncidentManager.AssessmentLoss[] memory l = new IIncidentManager.AssessmentLoss[](1);
        l[0] = IIncidentManager.AssessmentLoss(id, marketId, loss);
        im.addAssessmentLosses(incId, l);
        im.submitCurrentAssessment(incId);
    }
}
