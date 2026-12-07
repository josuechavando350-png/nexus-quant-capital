# 2025-08-gte-perps — notas de la prueba ciega

## Qué compilé y cómo
- Submódulos con `git submodule update --init --depth 1` (forge-std, OZ, OZ-upgradeable, solady, permit2). gte-univ2 ya venía.
- `forge build --ast --skip test --skip script`: compiló bien en 17 s (solc 0.8.27, sin via-ir).
- PoC con `forge test --match-path test/nexus/...` (compila solo lo necesario, unos 10 s).

## Herramientas
- `correr.sh --sin-compilar`: funcionó. Mapa de 10 contratos y 172 funciones. Detectores: 2 de retorno_ignorado (approve en Launchpad, ruido porque se trata de un chequeo de sanidad), 1 de tabla_entradas (depositTo sin operador, por diseño), 3 de ajuste_en_vuelo y 6 de ajuste_trabable (ruido). Ningún detector apuntó a los hallazgos reales.
- Listas de chequeo activadas: erc4626 (sí sirvió para GTL), uniswap, tokens-raros, hypercore, nft, firmas, proxies, try-catch.
- `gen_handler.py`: generó HandlerPerpManager (42 acciones, pero casi todas administrativas, porque placeOrder, amend y deleverage llevan structs y quedaron "a mano") y HandlerGTL. Para el fuzz útil escribí un handler propio (`PerpsInvariant.t.sol`) con maker, taker, cancel, leverage, add/removeMargin, mark, funding y liquidate.
- `mapa.py revisar`: cobertura real **73 %** (1374/1892 función×enfoque). Marqué los 11 enfoques solo en las funciones que de verdad recorrí completas. Las funciones heredadas de Solady y OZ (ownership y roles) llevan solo permisos, dueño e inicialización. A los setters de admin les faltan oráculos, integraciones y cadenas.

## Fuzz
- Invariantes: solvencia (suma de libre + valor de cuenta + seguro ≤ saldo USDC), testigo que no pierde y OI long = short.
- La versión literal del README (suma de libre + margen + seguro ≤ saldo) **falla con trading normal**: la ganancia realizada de un maker se paga con la pérdida aún no realizada del otro lado (0.432 USDC en la secuencia mínima). No es un bug: el invariante del README ignora el upnl y el funding perezoso. No lo reporto.
- Con upnl y funding: 500 corridas × 150 de profundidad, unas 225 mil llamadas, sin fallas. Las liquidaciones casi no se ejercitan (hay una prueba aparte, `DebugLiq.t.sol`, que confirma que la ruta funciona).

## Candidatos y veredicto del abogado del diablo
| id | sev | PoC | veredicto |
|---|---|---|---|
| N-01 GTL NAV ignora colateral de órdenes sin posición | H | sí | Se queda. Está en alcance, no depende de un rol malicioso (cotizar es la operación normal de GTL), cualquiera deposita y hay pérdida directa para los LPs (PoC: +200k para el atacante). Podría bajar a M si el juez ve dependencia de lo que haga el operador. |
| N-02 bypass de maxLimitsPerTx entre mercados | M | sí | Se queda como M. El README pide explícitamente este bypass. Requiere límites distintos por mercado (config normal). Riesgo de que lo bajen a L. |
| N-03 backstop revierte si nadie tiene puntos | M | sí | Se queda como M. El libro backstop es abierto, así que un atacante o un maker honesto sin puntos lo bloquea. Mitigable si el admin da puntos o si otros makers se adelantan en precio. Confianza media. |
| N-04 bajar el max leverage no aplica a cuentas con leverage previo | M | sí | Confianza baja. El juez podría verlo como decisión de diseño o QA. Lo dejo porque rompe un control de riesgo del admin con posiciones abiertas. |
| N-05 p1 del mark usa abs(fundingRate) | M | sí | Se queda como M. La manipulación o el error del mark está en alcance. El impacto solo existe cuando p1 es la mediana. |
| N-06 recompensas pagadas al Launchpad al cambiar el stake | M | sí | Se queda. Es pérdida de rendimiento no reclamado (M según la guía). Podría ser H. |
| N-07 par bloqueado cuando totalShares = 0 | M | sí | Se queda. La condición (todos los bonders mueven sus tokens) es plausible; el bloqueo es permanente y no hay salida de admin. |
| N-08 crear el par antes bloquea la graduación | M | sí | Se queda. Una llamada barata y sin permisos basta. Hay mitigación vía upgrade del proxy. |
| N-09 precisión de 1e12 en RewardsTracker | M | sí | Se queda. Con un quote de 6 decimales la pérdida es casi total; con 18 decimales se pierden las fees chicas. |
| N-10 a N-14 | L | no | QA: _swapRemaining cobra a msg.sender, firmas sin dominio, cola O(n) de GTL, último bonder no puede vender todo antes de graduar, mint/burn del par cuentan fees acumuladas. |

Descartados: el invariante del README (ya explicado), el DoS por órdenes expiradas (conocido, S-461), la manipulación del mark vía p2/p3 del libro (plausible, pero sin PoC: no la reporto), _movePop (bug real, pero sin impacto: solo se usa la longitud), la fuga de colateral por redondeo en órdenes (redondea en contra del usuario), las órdenes reduce-only que podrían quedar huérfanas (el link y el unlink son consistentes) y los libros cruzados por el divergence cap (sin pérdida para terceros).

## Lo que NO revisé (o revisé poco)
- La ruta de deleverage (ADL) más allá de la lectura: es un rol de confianza y no la fuzzeé.
- Manipulación del mark price por libro (p2 EMA del basis, p3 impact TWAP) con PoC completa.
- Cuentas cruzadas con varios mercados en el fuzz (el handler solo usa ETH).
- GTL con el operador real abriendo posiciones bajo fuzz (solo la PoC de N-01).
- El router de producción de UniV2 (fuera de alcance). Las PoC del Launchpad usan el MockUniV2Router del repo, y el par de fees se crea con prank del Launchpad sobre la factory real del alcance.

## Entregables
- JSON: /home/claude/nexus-quant-capital/superhunter/v2/marcador/hallazgos/2025-08-gte-perps.json (1 H, 8 M, 5 L; 9 con PoC).
- PoC y harness: /home/claude/blind2/2025-08-gte-perps/ (NexusGTE.t.sol, NexusLaunchpad.t.sol, PerpsInvariant.t.sol, handlers generados, NexusBase.sol, DebugLiq.t.sol, revision.json, mapa.md, detectores.md).
- También quedaron en /home/claude/c4/2025-08-gte-perps/test/nexus/. No hice commit ni push.
