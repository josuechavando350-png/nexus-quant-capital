// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.16;

/*
 * Prueba ciega de NEXUS SUPERHUNTER contra Code4rena 2024-01 Canto (LendingLedger).
 * Escrita solo con el README del concurso y el código, sin leer los hallazgos.
 *
 * Sistema real: VotingEscrow + GaugeController + LendingLedger (nada simulado).
 * Propiedades:
 *  - invariant_emission_cap: lo pagado nunca supera lo configurado por bloque
 *    (la "Main invariant" del README).
 *  - invariant_rewards_match_model: lo que el ledger acredita a cada mercado
 *    coincide con un modelo de referencia independiente:
 *    bloques x CANTO por bloque de su época x peso del gauge en ese momento.
 *    Supuesto del modelo: el GaugeController mide en semanas de tiempo (WEEK = 7 days)
 *    y Canto produce un bloque cada ~6 s (README: 100000 bloques ~ 1 semana).
 */

import {Test} from "forge-std/Test.sol";
import {LendingLedger} from "../../LendingLedger.sol";
import {GaugeController} from "../../GaugeController.sol";
import {VotingEscrow} from "../../VotingEscrow.sol";

interface IGauge {
    function gauge_relative_weight_write(address, uint256) external returns (uint256);
}

/// Gauge de pesos fijos (60/40), igual en espíritu al DummyGaugeController de las pruebas del
/// propio proyecto. Sirve para revisar la matemática del ledger aislada de las unidades de tiempo.
contract FixedGauge is IGauge {
    address public m0;
    constructor(address _m0) { m0 = _m0; }
    function gauge_relative_weight_write(address g, uint256) external view returns (uint256) {
        return g == m0 ? 0.6e18 : 0.4e18;
    }
}

contract LedgerHandler is Test {
    uint256 constant EPOCH = 100_000;
    uint256 constant WEEK = 7 days;
    uint256 constant SPB = 6; // segundos por bloque

    LendingLedger public ledger;
    IGauge public gc;
    address[2] public markets;
    address[3] public lenders;

    // Reloj propio del modelo en storage: con via-ir, el compilador puede volver a leer
    // block.number/timestamp después de vm.roll/vm.warp y desfasar el modelo.
    uint256 public clockB;
    uint256 public clockT;
    uint256 public totalClaimed;
    uint256 public maxEmission;
    uint256[2] public expected;
    mapping(uint256 => mapping(uint256 => uint256)) public claimed; // market => lender => CANTO

    constructor(LendingLedger _ledger, IGauge _gc, address[2] memory _markets) {
        ledger = _ledger;
        gc = _gc;
        markets = _markets;
        lenders = [address(0x1001), address(0x1002), address(0x1003)];
        clockB = block.number;
        clockT = block.timestamp;
    }

    // ityfuzz también mueve el reloj del bloque por su cuenta: cada acción se ancla al reloj del modelo.
    modifier pinned() {
        vm.roll(clockB);
        vm.warp(clockT);
        _;
    }

    function deposit(uint8 m, uint8 l, uint96 amount) external pinned {
        uint256 a = bound(uint256(amount), 1e15, 1e24);
        vm.prank(markets[m % 2]);
        ledger.sync_ledger(lenders[l % 3], int256(a));
    }

    function withdraw(uint8 m, uint8 l, uint96 amount) external pinned {
        address market = markets[m % 2];
        address lender = lenders[l % 3];
        (uint256 bal, , ) = ledger.userInfo(market, lender);
        if (bal == 0) return;
        uint256 a = bound(uint256(amount), 1, bal);
        vm.prank(market);
        ledger.sync_ledger(lender, -int256(a));
    }

    function claim(uint8 m, uint8 l) external pinned {
        address lender = lenders[l % 3];
        uint256 before = lender.balance;
        vm.prank(lender);
        ledger.claim(markets[m % 2]);
        uint256 got = lender.balance - before;
        totalClaimed += got;
        claimed[m % 2][l % 3] += got;
    }

    function advance(uint32 blocks) external {
        uint256 n = bound(uint256(blocks), 1, 60_000);
        uint256 b0 = clockB;
        uint256 t0 = clockT;
        clockB = b0 + n;
        clockT = t0 + n * SPB;
        vm.roll(clockB);
        vm.warp(clockT);
        _accrue(b0, t0, n);
        ledger.update_market(markets[0]);
        ledger.update_market(markets[1]);
    }

    // Modelo de referencia: recorre el tramo partiéndolo en cada cambio de época de bloques
    // y en cada cambio de semana de tiempo.
    function _accrue(uint256 b, uint256 t, uint256 n) internal {
        uint256 end = b + n;
        uint256[2] memory supply = [
            ledger.lendingMarketTotalBalance(markets[0]),
            ledger.lendingMarketTotalBalance(markets[1])
        ];
        while (b < end) {
            uint256 nextEpochBlock = (b / EPOCH + 1) * EPOCH;
            uint256 nextWeekTs = (t / WEEK + 1) * WEEK;
            uint256 nextWeekBlock = b + (nextWeekTs - t + SPB - 1) / SPB;
            uint256 segEnd = end;
            if (nextEpochBlock < segEnd) segEnd = nextEpochBlock;
            if (nextWeekBlock < segEnd) segEnd = nextWeekBlock;
            uint256 k = segEnd - b;
            uint256 rate = ledger.cantoPerBlock((b / EPOCH) * EPOCH);
            maxEmission += k * rate;
            for (uint256 m = 0; m < 2; m++) {
                if (supply[m] > 0) {
                    uint256 w = gc.gauge_relative_weight_write(markets[m], t);
                    expected[m] += (k * rate * w) / 1e18;
                }
            }
            b = segEnd;
            t += k * SPB;
        }
    }

    // Lo que el ledger ya le acreditó a un mercado: cobrado + pendiente de cada prestamista.
    function credited(uint256 m) public view returns (uint256 total) {
        address market = markets[m];
        (uint128 acc, , ) = ledger.marketInfo(market);
        for (uint256 l = 0; l < 3; l++) {
            (uint256 amount, int256 debt, ) = ledger.userInfo(market, lenders[l]);
            int256 pending = int256((amount * acc) / 1e18) - debt;
            total += claimed[m][l] + (pending > 0 ? uint256(pending) : 0);
        }
    }
}

contract RealGaugeSuite is Test {
    uint256 constant EPOCH = 100_000;
    LendingLedger ledger;
    GaugeController gc;
    VotingEscrow ve;
    LedgerHandler handler;

    function setUp() public {
        vm.roll(EPOCH + 7);
        vm.warp(1706140800); // 25 ene 2024, inicio del concurso

        ve = new VotingEscrow("Vote-escrowed CANTO", "veCANTO");
        gc = new GaugeController(address(ve), address(this));
        ledger = new LendingLedger(address(gc), address(this));
        address[2] memory markets = [address(0xA11CE), address(0xB0B)];

        // Gobernanza honesta: dos mercados, recompensas distintas por época y luego terminan.
        uint256[6] memory rates = [uint256(1e13), 3e13, 2e13, 5e13, 4e13, 1e13];
        for (uint256 i = 0; i < 6; i++) ledger.setRewards((i + 1) * EPOCH, (i + 1) * EPOCH, rates[i]);
        for (uint256 i = 0; i < 2; i++) {
            gc.add_gauge(markets[i]);
            ledger.whiteListLendingMarket(markets[i], true);
        }
        vm.deal(address(ledger), 1_000_000 ether);

        // Un votante con veCANTO reparte el peso 60/40.
        address voter = address(0x7070);
        vm.deal(voter, 1_000 ether);
        vm.startPrank(voter);
        ve.createLock{value: 1_000 ether}(1_000 ether);
        gc.vote_for_gauge_weights(markets[0], 6_000);
        gc.vote_for_gauge_weights(markets[1], 4_000);
        vm.stopPrank();

        handler = new LedgerHandler(ledger, IGauge(address(gc)), markets);
        targetContract(address(handler));
    }

    function handler_() internal view returns (LedgerHandler) { return handler; }

    function invariant_emission_cap() public view {
        require(handler.totalClaimed() <= handler.maxEmission(), "pago mas de lo configurado");
    }

    function invariant_rewards_match_model() public view {
        for (uint256 m = 0; m < 2; m++) {
            uint256 exp = handler.expected(m);
            uint256 got = handler.credited(m);
            uint256 tol = exp / 100 + 1e9;
            require(got + tol >= exp && got <= exp + tol, "acreditado distinto al modelo");
        }
    }
}

/// Misma prueba, con el gauge de pesos fijos: aísla la contabilidad del ledger.
contract FixedGaugeSuite is Test {
    function handler_() internal view returns (LedgerHandler) { return handler; }
    uint256 constant EPOCH = 100_000;
    LendingLedger ledger;
    LedgerHandler handler;

    function setUp() public {
        vm.roll(EPOCH + 7);
        vm.warp(1706140800);
        address[2] memory markets = [address(0xA11CE), address(0xB0B)];
        FixedGauge g = new FixedGauge(markets[0]);
        ledger = new LendingLedger(address(g), address(this));
        uint256[6] memory rates = [uint256(1e13), 3e13, 2e13, 5e13, 4e13, 1e13];
        for (uint256 i = 0; i < 6; i++) ledger.setRewards((i + 1) * EPOCH, (i + 1) * EPOCH, rates[i]);
        for (uint256 i = 0; i < 2; i++) ledger.whiteListLendingMarket(markets[i], true);
        vm.deal(address(ledger), 1_000_000 ether);
        handler = new LedgerHandler(ledger, g, markets);
        targetContract(address(handler));
    }

    function invariant_emission_cap() public view {
        require(handler.totalClaimed() <= handler.maxEmission(), "pago mas de lo configurado");
    }

    function invariant_rewards_match_model() public view {
        for (uint256 m = 0; m < 2; m++) {
            uint256 exp = handler.expected(m);
            uint256 got = handler.credited(m);
            uint256 tol = exp / 100 + 1e9;
            require(got + tol >= exp && got <= exp + tol, "acreditado distinto al modelo");
        }
    }
}
