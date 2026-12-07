# 2026-11-plether — pasada 2 (dinero en movimiento: open/close/VPI/carry, NAV de LP, liquidaciones, protección)

Repo `/home/claude/c5/plether`, commit `a82d4fe` (sin fetch/pull, sin commits nuevos). Plataforma Immunefi.
**Resultado: 0 H, 0 M nuevos.** No agregué entradas al JSON (`marcador/hallazgos/2026-11-plether.json` sigue `{"hallazgos": []}`);
ningún candidato sobrevivió al abogado del diablo y no quise inflar.

## Restricciones que pesaron
- La extracción de texto de los PDF de `audits/` (pdftotext) fue **bloqueada por el clasificador de permisos**; no la rodeé.
  El cruce contra problemas conocidos lo hice con las notas de la pasada 1 (`blind3/2026-11-plether.md`, que leyó los títulos)
  y con `packages/perps/SECURITY.md` → "Known Limitations". Un hallazgo que coincida con un MED/LOW de la auditoría de IA podría
  no haberse detectado como conocido; por eso fui más estricto al descartar.
- A mitad de la sesión el directorio de trabajo cambió a una ruta de `/home/claude/c4-cuarentena/...` (prohibida). No leí nada ahí;
  todo lo hice con rutas absolutas fuera de esa carpeta.

## Qué leí completo (código, no solo firmas)
- `CfdEngine.sol` (todas las rutas de dinero: addMargin, settleTraderClaim, creditBounty, absorbReservedExecutionBounty,
  _applyOpen/_applyClose/_applyLiquidation, carry `_realizeCarryFromSettlement`/`_checkpointPositionCarry`, hooks `settlement*`,
  degraded mode, `_payOrRecordTraderClaim`).
- `CfdEngineSettlementSidecar.sol` completo (executeOpen/executeClose/executeLiquidation, top-up de fee, conteo de revenue).
- `libraries/CfdEnginePlanLib.sol` completo (planOpen + buffer, planClose + liberación de pledge que preserva el cap terminal,
  cash sources, rebates, planLiquidation y su reparto), `CloseAccountingLib`, `OpenAccountingLib`, `LiquidationAccountingLib`,
  `PositionRiskAccountingLib`, `CashPriorityLib`, `MarginClearinghouseAccountingLib`, `CfdMath` (PnL exacto, VPI, clamp).
- `TerminalNavBookV2.sol` completo: verifiqué a mano la codificación base + evento sufijo para LONG/SHORT (breakpoint con ceil,
  suma radix ≤ mark, clamp de cap) — correcta.
- `MarginClearinghouse.sol`: buckets, withdraw, consumeSettlementLoss/PnlPledgeLoss/ActionCharge, VPI reserve, liquidación,
  reservas de bounty y FIFO de margen comprometido.
- `PositionProtectionBook.sol` completo; `OrderLifecycleBook` (registro, validateBountyFunding, finalize/_validateTerminalOutcome);
  router: `OrderRouter` (settleOrderFromSidecar, trigger item, liquidaciones), `OrderRouterExecutionSidecar` (execute/batch/item),
  `OrderRecoverySidecar` (expire/clearInvalid/recover), `OrderLiquidationBatchLogic` (commit, trigger, liquidación, LP settle),
  `OrderLiquidationHandler`, `OrderBountyAccounting`, `OrderQueueBook`, `OrderReservationAccounting`.
- `HousePoolReconcilePlanLib`, `HousePoolAccountingLib`, y en HousePool: payOut, recordClaimantInflow, checkpoints de carry,
  `getSettlementFreeAssets`.

## Invariantes y fuzz de trading (nuevo, reusa BasePerpTest)
Archivo: `packages/perps/test/nexus/pasada2/NexusTradeFuzz.t.sol` (copia en `blind3/2026-11-plether/pasada2/`).
Handler a nivel Engine (router con prank): 4 traders + KEEPER (del mismo atacante) abren/aumentan, cierran total o parcial,
addMargin, withdraw, settleTraderClaim, se liquidan entre sí, warp hasta 3 días, checkpoint de carry y (modo móvil) mueven el
precio ±25% por paso. VPI activo (vpiFactor 0.05e18), carry 2000 bps, fee 4 bps, protocolShare 20%.
Invariantes:
1. custodia: `balanceOf(clearinghouse) == Σ settlementBalances` (traders, keeper, treasury);
2. `Σ claims por cuenta == totalTraderClaimBalanceAssets`;
3. pool: `raw >= accountedAssets`;
4. libro terminal == fuerza bruta `Σ min(lpDelta, pledge+claim)` al mark;
5. **nadie gana sin contraparte (precio fijo)**: Σ(wallet + clearinghouse − VPI reserve + claims + uPnL) ≤ depositado;
6. **nadie gana sin contraparte (precio móvil)**: la misma suma con pérdida capada en pledge+claim, menos el delta acumulado
   causado solo por movimientos del mark, ≤ depositado.
Corridas (fail_on_revert=false, todas las acciones con try/catch):
- Fijo: 5 invariantes × 48 runs × 250 (12,000 llamadas c/u) + inv. 5 con 64 × 300 (19,200) → **todo pasa**.
- Móvil: 4 estructurales 48 × 250 + inv. 6 con 24 × 150 y 64 × 300 → **todo pasa**.
- Pool delgado (40k junior): 32 × 200 → pasa, pero casi todas las aperturas fallan por solvencia/skew; **claims y degraded mode
  quedaron sin ejercitar** (límite honesto del harness).
- Liquidaciones exitosas: pocas (0–3 por run). Las aperturas fallan ~30% (skew/solvencia), cierres parciales y totales sí corren.

## Candidatos y veredicto del abogado del diablo
- `_applyClose` pone `unsettledCarryAssets = 0` también en cierres parciales → **se cae**: el planner mete el carry impago en el
  action charge; un parcial con faltante revierte (`PARTIAL_ACTION_CHARGE_UNCOLLECTIBLE`) y si hay rebate VPI el carry se neta
  contra él (si el pool no tiene caja, el rebate se renuncia y el pool igual se queda con el valor).
- DoS de liquidación vía `validateBountyFunding` (locked > settlement o reserva protegida por debajo del piso) → **se cae**: cada
  débito baja su bucket en pareja; `_requireActionReserveDecreaseAboveProtectedFloor` en todas las salidas; invariante 1 lo respalda.
- Extracción de VPI cambiando la profundidad (claims/LP) → **se cae**: clamp por posición `accrual+delta ≥ 0` y reserva = |accrual
  negativo| retenida hasta el clawback (liquidación también la consume); inv. 5 con VPI alto no encontró ganancia.
- Liberación de pledge en cierre parcial perdedor para escapar de pérdidas → **se cae**: `_minimumPartialLossRecovery…` +
  `_limitCloseReleaseByHealth` dejan el delta terminal del LP invariante y el remanente sano (álgebra verificada; inv. 4).
- addMargin en posición muy perdedora justo antes del settle de LP para inflar NAV → **se cae**: es valor cobrable real a mark;
  el pledge no se recupera sin realizar la pérdida; precio simétrico entrada/salida.
- Cierre total voluntario de una posición bajo el agua para evitar el cargo de liquidación (la reserva de liquidación se libera)
  → **se cae / por diseño**: regla 7 del ACCOUNTING_SPEC (transiciones que reducen riesgo no revierten) y el write-off es el mismo.
- Fee de protocolo en aperturas con rebate: si el pool no tiene caja libre, el treasury pierde la parte neteada y el pool luego
  cobra el clawback completo → **L, mala asignación treasury↔LP sin ganancia de usuario**; no lo reporto.
- Selección de ticks/componentes de Pyth para triggers de protección y liquidaciones, y fallas desconocidas que bloquean la cabeza
  del FIFO → **conocidos** (SECURITY.md "live basket component selection" y "Router and keeper limitations"; HIGH-1/MED-7/MED-18
  según la pasada 1).
- Plomería de caja: verifiqué que `recordClaimantInflow(CashArrived)` coincide con los tokens transferidos en open, close y
  liquidación, y que la creación/consumo de claims y la sincronización del libro terminal envuelven todas las mutaciones de
  pledge/claim (incluido el keeper con posición) → sin problema.

## Herramientas
- Compilación incremental con `forge test --root packages/perps` (via-ir, solc 0.8.35): ~80 s el primer archivo nuevo, luego
  segundos. Funcionó.
- `mapa.py revisar`: **cobertura 1214/2596 (47%)** (pasada 1: 670/2596, 26%). Marqué solo función×enfoque realmente recorridos
  (copias antes/después en `blind3/2026-11-plether/pasada2/work/`).
- No usé gen_handler.py: el despliegue necesita el pegamento de BasePerpTest; escribí el handler a mano.

## Qué NO revisé (honesto)
- `CfdOrderPolicyEvaluator`/`Base` (evaluación de límites financieros fijados), `CfdEngineOpenQuoter`, `CfdClosePreview` y todos
  los lenses (vistas): solo lo que tocan las rutas de dinero.
- Fuzz a nivel Router (commit → execute con Pyth mock, bounties de apertura, expiración, risk-off, protección con triggers reales):
  mi harness opera el Engine directamente, así que la cola/bounties/protección solo están revisados a mano.
- `HousePoolPendingPreviewLib` y la parte de waterfall/cupón más allá de `planReconcile` (la pasada 1 cubrió el flujo LP).
- Admins con timelock y `EmergencyPauseCoordinator` (roles de confianza), `PletherOracle` (pasada 1).
- Claims masivos / degraded mode bajo estrés: el fuzz de pool delgado no logró abrir suficientes posiciones.
