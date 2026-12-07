# 2026-11-plether — notas de la prueba ciega (tercera ronda)

Concurso: Immunefi, Plether en Arbitrum (2–16 nov 2026). Repo `/home/claude/c5/plether`, commit `a82d4fe` (detached, sin traer commits nuevos).
Resultado: **0 H, 0 M reportados.** Ningún candidato sobrevivió al abogado del diablo. Entregué un JSON vacío en lugar de inflarlo.

## Alcance (scope.txt) y criterio
- Archivos: `/home/claude/c5/plether/scope.txt` (copia en `packages/perps/scope.txt` para las herramientas y en `blind3/2026-11-plether/scope.txt`).
- Incluye todo `packages/perps/src/**` (131 archivos: contratos, librerías, routers, sidecars e interfaces), además de `packages/perps-aa/src/PletherVerifyingPaymaster.sol`, `packages/shared/src/libraries/DecimalConstants.sol` e `interfaces/IPyth.sol`, que son las únicas piezas de shared que importa perps.
- Por qué: el README y el pre-audit dicen que el producto activo en Arbitrum es perps. Las implementaciones de spot en mainnet y Sepolia están retiradas. Además, perps sin interfaces suma ~22.2k nSLOC, que cuadra con las ~21.4k líneas del concurso. La auditoría de IA (oct 2026) también tomó los 129 archivos de `packages/perps/src`.
- Fuera de alcance: spot, options, perps-aa-client (TypeScript), tests, scripts, mocks y `lib/`.
- Problemas que ya se conocían, todos leídos por título y algunos a fondo: `audits/plether-ai-audit-report-2026-10-26.pdf` (30 M, 74 L, 6 Info y HIGH-1, rebajado a Info), `scan-...d4541b49.md` (1 M y 12 L), `plether-pre-audit-report.pdf` (SC-H1/H2, SC-M1..M7) y `packages/perps/SECURITY.md` (Known Limitations). El collaborative de Sherlock y el de Cantina 0126 cubren spot (InvarCoin, StakedToken y BasketOracle).

## Qué compilé y qué herramientas funcionaron
- Submódulos con `--depth 1`: forge-std, openzeppelin y morpho-blue (halmos no hizo falta).
- `forge build --root packages/perps --ast --skip test --skip script` con solc 0.8.35 y via-ir tardó 2m48s. Ojo: igual compiló los 237 archivos, incluidos los tests.
- PoC y fuzz en `packages/perps/test/nexus/` heredando `BasePerpTest`. Cada archivo nuevo compila en unos 50 s.
- `correr.sh --sin-compilar` funcionó: 28 contratos y 236 funciones que cambian estado. Detectores: 8 de `tabla_entradas`, 28 de `ajuste_en_vuelo` y 16 de `ajuste_trabable`. Todos los revisé y los descarté: son setters únicos de dueño, gates de config o falsos positivos del fee congelado, que sí se aplica en depósitos porque están diferidos en modo congelado. Se activaron 8 listas (pyth, erc4626, tokens raros, etc.).
- `gen_handler.py TrancheVault` generó 25 acciones, pero no lo usé tal cual porque desplegar el stack requiere el pegamento de BasePerpTest. Escribí el handler a mano: `NexusLpWitness.t.sol`.
- `mapa.py revisar`: **cobertura 670/2596 (26%)**, la real y sin inflar. Marqué solo función×enfoque que de verdad pasé.

## Fuzz
`test/nexus/NexusLpWitness.t.sol`: 3 LPs recorren request, cancel, claim (total o parcial), requestRedeem, requestRedeemFromClaimableDeposit, cancelRedeem, claimRedeem, claimRedeemRefund, warp de hasta 3 h (cruzando fines de semana congelados) y settleLpEpoch permisionless, en senior y junior. El cupón senior está en 0.
Invariantes: el TESTIGO junior no pierde valor, los vaults tienen respaldo de escrow, `pool.totalAssets() >= seniorPrincipal + juniorPrincipal` y los actores no extraen más USDG del que pusieron.
64 runs × 400 de profundidad (25,600 llamadas) y **todo pasa**. Los contadores muestran caminos reales ejecutados: unos 40 depósitos, 20 redenciones y 18 settles por run.

## Candidatos y veredicto del abogado del diablo
- `PletherOracle.updateOrderExecutionPrice` y `updateBatchOrderExecutionPrice` no tienen el chequeo router-only que sí tienen `updatePrice` y `updateLiquidationPrice`. **Se cae**: no escriben estado del oráculo, solo actualizan Pyth (que ya es público) y mueven el ETH del propio llamador. El ETH que se pierde al reusar la caché está documentado en la NatSpec.
- La caché de batch con precio no autenticado (`_canReuseHistoricalBatchBasket`). **Se cae**: el router arma la caché internamente. Además, t1 < t2 < P implica que P también es el primer tick único después de t2, así que la unicidad se conserva.
- Un tercero mete requests en la cola de un controller víctima (`requestDeposit(assets, victim, attacker)` y `requestRedeem(shares, victim, owner)`), lo que rompe `deposit/mint/redeem/withdraw` basados en head y las vistas `maxDeposit/maxRedeem`. **Baja a L y ya es conocido** (LOW-39 y LOW-40 de la auditoría de IA). Sigue habiendo `claimDeposit` y `claimRedeem` por id. No lo reporto.
- Elegir el tick de Pyth en `OrderRouter.settleLpEpoch` / `updateMarkPrice` para fijar el NAV del epoch LP. **Conocido**: HIGH-1 (Info), MED-7 y MED-18.
- Compounding del cupón senior por checkpoints frecuentes, y dust de redención que vuelve al pool sin contabilizarse. **Conocidos** (scan M y L).
- `MarketCalendarLib` (DST de Nueva York, frontera viernes/domingo) lo verifiqué a mano y está correcto. `CfdTreasury` (lock y proposal) también, contra el README.
- `PletherVerifyingPaymaster`: el envelope, la firma EIP-712 (que cubre sender, nonce, callData, gas, ventana y entryPoint) y los perfiles de cuenta no muestran problema.

## Qué NO revisé (honesto)
- `CfdEnginePlanLib` (1678 líneas), `CfdEnginePlanner`, `CfdEngineOpenQuoter`, `CloseAccountingLib`, `OpenAccountingLib`, `PositionRiskAccountingLib` y `SolvencyAccountingLib`: la matemática de open, close, VPI y carry.
- `TerminalNavBookV2` (NAV exacto de LP por curvas) y `HousePoolReconcilePlanLib` / `HousePoolPendingPreviewLib` (waterfall con buckets claimant).
- `CfdEngineSettlementSidecar.executeOpen/executeClose/executeLiquidation` y en MarginClearinghouse `applyOpenCost`, `consumeSettlementLoss`, `consumePnlPledgeLoss` y `applyLiquidationSettlementPlan`.
- `OrderRouterExecutionSidecar` (más allá de la preparación del oráculo), `OrderRecoverySidecar`, `OrderLifecycleBook`, `PositionProtectionBook` (triggers y retries), `EmergencyPauseCoordinator` y los admins con timelock.
- Lentes y vistas (Settlement/Perps/Engine), salvo lo que tocan los caminos de dinero.
- No fuzzeé trading (open/close/liquidación); solo los flujos LP sin posiciones.
