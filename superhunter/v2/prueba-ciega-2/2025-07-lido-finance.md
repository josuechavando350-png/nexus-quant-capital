# 2025-07-lido-finance (CSM v2) — notas de la prueba ciega

## Build
- Deps: `@openzeppelin/contracts@5.0.2` y `contracts-upgradeable@5.0.2` con npm en carpeta temporal, `forge-std v1.9.6` y `ds-test` clonados (sin .git) a `node_modules/` (5 MB). Sin `@lodestar/types` ni el resto del package.json.
- `forge build --ast --skip test --skip script` con forge 1.7.1 / solc 0.8.24: OK en 37 s. Artifacts en `out/` (no hizo falta symlink).
- Tests de fork (test/fork/*, PoC.t.sol oficial) no se corrieron: necesitan RPC de mainnet.

## Herramientas
- `correr.sh --sin-compilar`: OK. 16 contratos, 218 funciones que cambian estado.
- Detectores: 4 retorno_ignorado (stETH/wstETH revierten, ya en el bot L-9), 3 tabla_entradas (depositStETH/WstETH publicos son top-ups intencionales; burner sin rol = onlyModule), 10 ajuste_en_vuelo y 5 ajuste_trabable (todos setters de gobernanza / StakingRouter de confianza). Ninguno se convirtio en hallazgo.
- Listas activadas: steth-lido, permit, tokens-raros, nft-callbacks, firmas, proxies, try-catch. Revisadas: redondeo de shares (colchon de 10 wei cubre), permit protegido contra front-run (chequea allowance antes), proxies con _disableInitializers.
- gen_handler.py no se uso para CSModule (argumentos con llaves/firmas); handler escrito a mano.

## Cobertura real
- `mapa.py revisar`: 2142/2398 pares (89%). 160/218 funciones con los 11 enfoques (73%).
- Completas: CSAccounting (+CSBondCore/Curve/Lock), CSModule (+QueueLib, NOAddresses, SigningKeys), CSFeeDistributor, CSFeeOracle, CSStrikes, CSEjector, CSExitPenalties, CSVerifier, PermissionlessGate, VettedGate, VettedGateFactory.
- Parciales: HashConsensus (6/11, codigo estandar de Lido, solo skim), CSParametersRegistry (7/11, setters de admin), OssifiableProxy (5/11).

## Fuzz
- Stack real (CSModule + CSAccounting + CSParametersRegistry + CSExitPenalties + CSFeeDistributor + PermissionlessGate) sobre los mocks de Lido del repo: `test/nexus/NexusStack.sol`, `test/nexus/InvariantCSM.t.sol`.
- Handler con 17 acciones (crear NO, agregar/quitar llaves, depositos, retiros, claims stETH/wstETH/unstETH, top-up, EL stealing report/cancel/settle/compensate, clean, migrate, curva, target limit, unvet, rebase +/-, warp).
- Reglas: testigo (NO 0) no pierde shares; solvencia (suma de bondShares == totalBondShares <= shares de stETH); cola (enqueued == llaves en lotes, enqueued >= depositable, contadores globales); tope de claim (tras claim exitoso bono + 10 wei >= requerido).
- 300 runs x 120 de profundidad (36k llamadas): 4/4 pasan. Sin violaciones.

## Candidatos y abogado del diablo
- **N-01 (M, PoC ok)** — v2 ignora `_isValidatorSlashed` heredado de v1: un validador slasheado y reportado en v1 (v1 ya quemo INITIAL_SLASHING_PENALTY = 1 ETH) cuyo retiro se reporta tras el upgrade vuelve a pagar `32 ETH - amount` completo -> 1 ETH extra por validador. PoC: `test/nexus/PoC_V1SlashedDoublePenalty.t.sol` (simula el estado de v1 con vm.store + penalize de 1 ETH; total quemado 2.1 ETH vs perdida real 1.1 ETH).
  - Abogado: en alcance (CSModule), no esta en el bot ni en known issues, no depende de rol malicioso. Riesgo: la logica de v1 (sumar INITIAL_SLASHING_PENALTY al retiro si ya estaba marcado) la infiero del ABI v1 en `artifacts/hoodi/ics/abi/csm_abi.json` (`submitWithdrawal(...,bool isSlashed)`, `isValidatorSlashed`, `submitInitialSlashing`, `INITIAL_SLASHING_PENALTY`) y del rol RESET_BOND_CURVE_ROLE que revoca el voto; no tengo el fuente v1. Ventana temporal limitada (~36 dias antes del upgrade) y requiere slashings reales. Veredicto: se_queda como M, con riesgo de bajar a L por probabilidad.
- **L-01** pullFeeRewards sin whenResumed (claims si lo tienen). Baja a L: depende de arbol de oraculo malo (supuesto de confianza).
- **L-02** processBadPerformanceProof todo-o-nada; una llave ya retirada revierte el lote. L: solo gas/griefing del reportero.
- Descartados:
  - migrateToPriorityQueue sin control de acceso puede quemar la migracion unica cuando depositable=0: escribi PoC y fallo — obtainDepositData vacia los lotes viejos y el NO vuelve a encolar en prioridad solo. Se cae.
  - Spam de lotes vacios para DoS de obtainDepositData: no se pueden crear lotes nuevos sin limpiar (enqueuedCount cuenta los viejos) y cada remocion cobra keyRemovalCharge. Por diseno.
  - verifierV2 con FIRST_SUPPORTED_SLOT = Electra: retiros pre-Electra no reportados antes del cambio de verificador quedan sin prueba posible. Config de scripts (fuera de alcance) y muy improbable. No se reporta.
  - Redondeos de stETH/wstETH en deposit/claim: maximo 2-4 wei, cubiertos por el colchon de 10 wei. Fuzz lo confirma.
  - Curvas de bono (_getKeysCountByBondAmount): verificado a mano con curvas crecientes y decrecientes; correcto.

## Lo que NO revise a fondo
- HashConsensus y BaseOracle (codigo estandar de Lido): solo control de acceso, quorum y flujo de consenso.
- SSZ.sol / GIndex.sol / CSVerifier: revise la logica de verificacion y GIs por fork, pero no recalcule gindices de Electra ni probe con fixtures reales.
- CSParametersRegistry: solo setters/getters de admin, sin ataques economicos sobre los parametros.
- Nada de tests de fork ni del PoC oficial con RPC.
