# Prueba ciega: 2025-11-sequence (Code4rena, Sequence Transaction Rails, nov 2025)

## Qué compilé
- Submódulos superficiales: forge-std, openzeppelin-contracts, wallet-contracts-v3, tstorish, erc2470-libs. forge 1.7.1 bajó además lib/contracts (LiFi) y evm-cctp-contracts por foundry.lock (~70 MB).
- `forge build --ast --skip script` (solc 0.8.30, via-ir, perfil del repo): compiló bien en ~1 min. La suite original pasa completa junto con mis pruebas.
- No restauré ni abrí los archivos en cuarentena (v12-findings, discord-export) que aparecen borrados en git status.

## Herramientas
- `correr.sh --sin-compilar`: funcionó. Mapa de 3 contratos y 15 funciones. Detectores:
  - `fondos_ajenos` x2 en depositToIntent*: falso positivo, porque el pull lo protege la firma EIP-712 del user.
  - `llamada_arbitraria` x2 en inject*: real; es la pista que llevó a N-01.
- Listas activadas: permit, tokens-raros, cadenas-cruzadas, nft-callbacks, firmas, try-catch.
- `gen_handler.py`: generó los handlers, pero el de TrailsRouter manda `bytes("")` como calldata y no sirve para este contrato. Escribí los flujos a mano en RouterFlowsFuzz.t.sol.
- Cobertura real (`mapa.py revisar`): 157/165 = **95 %**. Lo que falta son enfoques que no aplican: oraculos/integraciones en `receive()`, y contabilidad/oraculos/economia en `__activateTstore` heredado de Tstorish. No hay oráculos ni dueño en todo el alcance: esos dos enfoques no encontraron nada que revisar.
- Auditoría previa leída: Quantstamp (SEQ-1 a SEQ-5, ya corregidos). Su supuesto operativo dice: "All pulled funds are consumed entirely so that the TrailsRouter does not hold any funds after executions". Este es el riesgo principal contra N-01. El reporte del bot (4naly3er) está vacío.

## Fuzz
- RouterFlowsFuzz: flujos de origen y destino de FLOW.md, cada uno con una billetera nueva (réplica mínima de Sequence v3 `Calls._execute`), shim y router reales y Multicall3 canónico grabado en 0xcA11. Incluye un puente estilo LiFi que reembolsa sobrantes y nativo a msg.sender, y un atacante sin intents.
  - `invariant_tercero_no_gana` y `invariant_router_sin_saldo`: **FALLAN** (confirma N-01).
  - `invariant_fee_no_excede`: pasa.
- EntrypointFuzz: un relayer honesto, más un atacante que altera amount, intentAddress, feeCollector o user, o reutiliza el nonce. `testigo_no_pierde` y `usuario_solo_paga_lo_firmado`: pasan (256 corridas × 500 llamadas).

## Candidatos y veredicto del abogado del diablo
- **N-01 (M, PoC: RouterResidualTheft.t.sol, 6 pruebas pasan).** El shim reenvía con `call`, así que el router corre en su propio contexto y msg.sender de cada subllamada del multicall es el router (las pruebas "PreserveEOAAsSender" no verifican nada).
  - Lo que llega al router se queda ahí: sobrantes y nativo que LiFi devuelve a msg.sender (verificado en lib/contracts: `refundExcessNative(payable(msg.sender))` y `_depositAndSwap(..., payable(msg.sender))`), y la comisión que `pullAndExecute` mete al router en el flujo documentado.
  - No hay manera de sacarlo porque sweep es onlyDelegatecall, y cualquiera lo roba con `execute`/`injectAndCall`, que no tienen guardia.
  - Además, cualquiera puede darse allowance desde el router, o poner allowance de 1 wei de USDT del router al puente y bloquear todos los flujos USDT; el usuario cae a reembolso y aun así paga la comisión.
  - Veredicto: se_queda M. Contradice el invariante del README "any direct call must revert via onlyDelegatecall". Riesgos: el supuesto de Quantstamp citado arriba, y que los sobrantes dependen del backend y de integraciones externas.
- **FoT en injectSweepAndCall** (PoC pasa): inyecta el saldo previo a la transferencia y revierte siempre. No se pierden fondos y el README no declara soporte de FoT. baja_a_L (L-01).
- **Permit front-run en depositToIntentWithPermit** (PoC pasa): se recupera con depositToIntent. baja_a_L (L-02).
- **Sentinel solo por opHash y nunca limpiado**: requiere reusar el payload o tener varias llamadas al shim en un mismo payload. baja_a_L (L-03), sin PoC.
- **Destino sin código cuenta como éxito**: depende de un error del backend. L-04, sin PoC.
- **_sliceCallData**: ~245 gas por byte (2.5M para 10 KB). L-05, gas.
- Descartados:
  - `handleSequenceDelegateCall` no payable: así lo obliga la interfaz de Sequence; diseño.
  - Choque del slot 0 de Tstorish en contexto delegado: la billetera v3 no usa el slot 0.
  - Ataques al EIP-712 del entrypoint: el fuzz no encontró nada.
  - Gas griefing 63/64 del relayer: poco realista.
  - Donar polvo para romper inyecciones de monto exacto: grief, L y por diseño.

## Qué NO revisé
- La billetera Sequence v3 real (auth, Stage1/2, 4337), el backend (Intent Machine) y los facets reales de LiFi o Relay: fuera de alcance. Las PoC usan una réplica de `Calls._execute` y un puente que imita a LiFi.
- No hice pruebas con fork de mainnet ni con el Multicall3 desplegado real; usé una copia fiel de aggregate3Value.
- No abrí los hallazgos V12 ni las notas del concurso 2025-10-sequence.
