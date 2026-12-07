# 2025-10-hybra-finance — notas de la prueba ciega

## Qué compilé
- ve33: `npm install --no-save --ignore-scripts` (32 MB) + `forge build --ast` (0.8.13, via_ir; 4 min). Cada recompilación de tests tarda ~3 min.
- cl: `forge build --ast --skip test --skip script` (0.7.6, rápido).
- El testbed oficial (C4PoCTestbed) corre. Tuve que agregar en mi base de PoC lo que hacen los scripts de despliegue y no hace el testbed:
  roles (GOVERNANCE, GENESIS_MANAGER, VOTER_ADMIN), `bribeFactoryV3.initialize`, `toggleSplit(0,true)`,
  `CLFactory.setGaugeManager`, whitelists y `gHybr.setVoter/setTeam`.
- Bug del testbed (no cuenta para premio, se reporta a C4): `CLContractsImporter` escribe `uint80(1) << 176`, que se trunca a 0,
  y deja `NFPM._nextPoolId = 0` → todo `positions()` revierte "ID". Lo corregí con `vm.store` en `NexusBase.t.sol`.

## Herramientas
- `correr.sh` funcionó en ve33 (11 contratos, 181 funciones) y en cl (3 contratos, 38 funciones). Detectores: puro ruido aquí
  (retorno_ignorado sobre HYBR propio, ajuste_en_vuelo/trabable de setters de admin, llamada_arbitraria en HybrSwapper ya whitelisteada). Ningún hallazgo salió de los detectores.
- `gen_handler.py GrowthHYBR` generó un handler (24 acciones) pero metía setters del dueño y renounceOwnership; lo dejé como referencia y escribí handlers a mano con las reglas de la Plantilla.
- Fuzz (`test/nexus/NexusFuzz.t.sol`, 32 runs x 25-30 de profundidad):
  - gHYBR: `invariant_ida_y_vuelta` FALLA en 1 llamada → es N-01 (real). testigo_no_pierde y solvencia pasan (el testigo es el primero y gana con el bug).
  - VotingEscrow (merge/split/permanente/withdraw): supply y permanentLockBalance cuadran; `invariant_poder_total` FALLA con 2 create_lock en el mismo bloque → llevó a N-05 (real, PoC con RewardsDistributor).
- Cobertura real (`mapa.py revisar`): ve33 1413/1991 = 71%; cl 379/418 = 91%; total 1792/2409 ≈ 74%.
  Los setters de admin y funciones heredadas (ERC20/Ownable) solo tienen permisos/dueño/bloqueos/inicialización/docs. En CLPool no re-verifiqué la matemática Uniswap (Tick/Position/SwapMath), asumida igual a Slipstream.

## Candidatos y veredicto del abogado del diablo
Todos los PoC en `ve33/test/nexus/NexusPoC.t.sol` (copiados en `/home/claude/blind2/2025-10-hybra-finance/`), sin mocks de llamadas del protocolo; 6/6 pasan.

- **N-01 H — gHYBR.deposit calcula shares después de sumar el depósito.** Código nuevo de Hybra (no está en Blackhole), no lo menciona PeckShield. Pérdida directa: 2 depósitos iguales → el 2º recupera 660/1000. Sobrevive como H.
- **N-02 H — GaugeCL._claimFees usa balanceOf.** En pool HYBR/X manda todas las emisiones al internal bribe; cualquiera (o el `distributeFees` de rutina) lo dispara; `withdraw` del LP revierte. GaugeCL fue reescrito para pools Slipstream (delta). Riesgo: que Blackhole tuviera lo mismo y lo reconociera (no puedo comprobarlo). Se queda en H.
- **N-04 H — resta checked de rewardGrowthInside que da la vuelta.** GaugeCL es 0.8.13; Slipstream hace esta resta sin chequeo (0.7.6). El PoC usa un historial de precios normal y deja el NFT del LP atorado para siempre. Fuerte. Severidad H porque se congela capital.
- **N-03 M — el rollover entra en la reserva pero no en la tasa.** Comparado con Velodrome (`_amount += rollover` antes de calcular la tasa). Se pierden emisiones, no capital → M.
- **N-05 M — checkpoints en el mismo segundo + búsqueda que toma la primera coincidencia.** La raíz está en `VotingEscrow._checkpoint` (en alcance) y la librería VotingBalanceLogic (fuera de alcance). El impacto pasa por RewardsDistributor (fuera de alcance): el atacante cobra ~100% del rebase semanal teniendo 50%. Riesgo: alcance o que ya se conociera en Blackhole. M.
- **N-06 M (confianza baja) — tope de 10% en CLFactory frente a la comisión anti-MEV de hasta 50% del módulo.** PeckShield 3.8 habla de redondeo del TWAP, no de esto. Requiere que el fee manager use el rango documentado de más de 10%; el juez puede bajarlo a QA.
- Descartados o bajados a L: DoS en la ventana sin votación (L-01); gauge CL con pool falso (L-02, cualquiera ya puede crear un pool real casi vacío); casos de borde e inflación en gHYBR (L-03, el código está en vivo y probablemente ya inicializado); rebase o bribes huérfanos al hacer merge/split/retiro de gHYBR (L-04, el usuario u operador puede reclamar antes; el head de 5 días en prod deja margen); GaugeCL sin emergencyWithdraw (L-05, lo activa un rol de confianza). También descarté: GaugeV2.emergencyWithdraw sin updateReward (fork conocido), pesos vivos en `_updateForAfterDistribution` (Solidly conocido, mitigado por la ventana sin votación), delegación de VotingDelegationLib (PeckShield 3.6 y gobernanza fuera de alcance) y HybrSwapper sin restricción de llamador (sin fondos en riesgo).

## Qué NO revisé o revisé poco
- Matemática interna de CLPool y sus librerías Uniswap (supuesta igual a Slipstream), oráculo Oracle.sol y el flash más allá de las comisiones.
- Bribes.sol, RewardsDistributor.sol, VotingDelegationLib (fuera de alcance; solo como dependencias).
- GaugeV2 solo con pares mock de ThenaFi (no hay pares v2 reales en el testbed); no fuzzeé GaugeManager/VoterV3 (las distribuciones entre épocas las revisé a mano).
- No compilé ni probé el PoC del lado cl (usé el testbed ve33, que importa el bytecode de cl).
