# 2026-03-chainlink (Chainlink Payment Abstraction V2) — notas de la prueba ciega

## Build
- `pnpm install --ignore-scripts --frozen-lockfile` falló a la mitad (403 en un tarball de GitHub, `matter-labs/era-contracts`, que es transitivo de @chainlink/contracts). El store `.pnpm` sí quedó bajado.
- Se armaron a mano los symlinks de nivel superior en `node_modules/` (@chainlink/contracts 1.5.0, contracts-ccip 1.6.4, @openzeppelin/contracts 5.0.2, solady 0.1.26, @uniswap/*). forge-std se trajo con `git fetch --depth 1` del commit fijado (1801b05).
- `forge build --ast`: 147 archivos compilados con solc 0.8.26, sin via-ir. Suite del repo sin fork: 269/269 pasan. Los tests de fork se saltaron (sin RPC, por regla).
- No hay 4naly3er (es un placeholder). No abrí los hallazgos de V12 que enlaza el README.

## Herramientas
- `correr.sh --sin-compilar`: funcionó. Mapa de 3 contratos y 51 funciones (incluye las heredadas de OZ y de EmergencyWithdrawer, que están fuera del alcance).
- Detectores: 1 `llamada_arbitraria` (AuctionBidder.auctionCallback → Caller._multiCall). Es por diseño: tiene rol y `msg.sender == s_auction && from == this`. 11 `ajuste_en_vuelo`, casi todos ruido: los setters que importan ya revisan `_whenNoLiveAuctions`/`LiveAuction`. Esa pista sí llevó a N-02 (la rotación de feed se salta el guard).
- Listas activadas: chainlink, tokens-raros, cadenas-cruzadas, nft-callbacks (falso positivo por safeTransferFrom de ERC20) y firmas (EIP-1271).
- `gen_handler.py GPV2CompatibleAuction` generó un handler genérico de roles y ajustes, poco útil aquí. Lo reemplacé por un handler a mano del ciclo de subasta.

## Cobertura (mapa.py revisar)
- **Total: 337/561 (60%)**.
- Las 19 funciones del alcance que cambian estado (AuctionBidder 5, GPV2CompatibleAuction/BaseAuction/PriceManager 10, WorkflowRouter 4) pasaron por los 11 enfoques: 209/209.
- Las 32 heredadas fuera del alcance (AccessControlDefaultAdminRules, pausa, emergencyWithdraw) solo tuvieron revisión ligera (permisos, dueño, bloqueos, reentrada).
- Revisé a fondo las vistas que no aparecen en el mapa: checkUpkeep, isValidSignature, getAssetOutAmount, _getAssetOutAmount y _getAssetPrice.

## Fuzz
`test/nexus/AuctionInvariants.t.sol`, con un handler propio sobre el despliegue de C4PoC. Acciones: fees al FA, upkeep, warp, movimiento de precios, donaciones, bid directo (EOA y con callback) y un settlement CoW simulado (isValidSignature + transferFrom del relayer + pago con ceilDiv).
- Invariantes: (1) ningún llenado paga menos que oráculo × endingPriceMultiplier, ni por bid ni por CoW; (2) conservación de WETH/USDC; (3) todo el LINK pagado termina en la reserva o en la subasta; (4) siempre se pueden cerrar las subastas vencidas.
- 256 corridas × 100 llamadas: todas pasan.

## Candidatos y veredicto del abogado del diablo
| id | candidato | veredicto |
|---|---|---|
| N-01 | transmit no es monótono: un reporte viejo pisa al nuevo | baja_a_L: PRICE_ADMIN/forwarder/DON son de confianza; acotado por el umbral de staleness, que el diseño ya acepta |
| N-02 | rotar el feed id saca el precio de un activo con subasta viva (el guard solo revisa el activo destino) | baja_a_L: solo ASSET_ADMIN (Timelock); el precio cae al data feed obligatorio |
| N-03 | allowlist auction/FA desincronizada + donación → performUpkeep revierte siempre | baja_a_L: la doc lista la sincronización de allowlists como validación off-chain del admin |
| N-04 | checkUpkeep ignora el saldo de la subasta (la spec dice FA + subasta); minAuctionSizeUsd documentado en "feed decimals" pero usado con 18 | L (especificación) |
| N-05 | un workflow/target sin selectores no se puede quitar del router | L: solo admin, hay rodeo |

Descartados sin PoC (sin impacto o por diseño):
- La reentrada bid↔CoW: isValidSignature revisa s_entered y no se puede reentrar bid.
- Los redondeos: todos a favor del protocolo, y el fuzz lo confirmó.
- Las órdenes CoW de llenado parcial: el límite ceilDiv mantiene el precio.
- La captura de bits sucios del selector en onReport: limpio, los tests pasan.
- El barrido del inventario de LINK del AuctionBidder hacia el receiver: por diseño, va a la propia reserva.
- Un solo umbral de staleness para Streams y data feed: es configuración del admin.
- latestRoundData con respuesta negativa tumba checkUpkeep: irreal; el worker puede forzar el cierre.
- Lo conocido (donaciones durante la subasta, órdenes CoW con cantidades viejas).

**Resultado: 0 H, 0 M. Se reportan 5 L, todas con PoC** (`test/nexus/Candidatos.t.sol`, 5/5 pasan).

## Lo que NO revisé o revisé poco
- Fuera del alcance: FeeAggregator (solo transferForSwap y la allowlist), EmergencyWithdrawer, NativeTokenReceiver y el vendor de CoW (solo GPv2Order.hash y sus constantes).
- Sin fork: no probé contra el GPv2Settlement real ni el VerifierProxy real (el mock no cobra fees ni verifica). Supuse la semántica de GPv2Settlement.computeTradeExecution de memoria.
- No fuzzeé el AuctionBidder ni el WorkflowRouter; solo hubo revisión manual y PoC de N-05.

## Archivos
- PoC y harness: `/home/claude/blind2/2026-03-chainlink/` (AuctionInvariants.t.sol, Candidatos.t.sol, C4PoCBase.sol = copia de C4PoC con `setUp` virtual), más revision.json, mapa.md y detectores.md.
- En el concurso: `test/nexus/`, `superhunter/` y los symlinks agregados en `node_modules/`.
