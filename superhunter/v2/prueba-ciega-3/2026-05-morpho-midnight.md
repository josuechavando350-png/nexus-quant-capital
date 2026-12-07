# 2026-05-morpho-midnight: notas de la prueba ciega (tercera ronda)

Concurso de Cantina (29 may al 12 jun 2026). Repo en /home/claude/c5/morpho-midnight, commit 7538c43 (el único que hay en la historia). No usé internet para hallazgos, no hice git fetch/pull y no abrí otros repos de morpho-org.

## Alcance
- scope.txt (14 archivos): Midnight.sol, libraries/* (Constants, Events, Id, SafeTransfer, Tick, Utils), ratifiers/EcrecoverRatifier, SetterRatifier, ratifiers/libraries/HashLib, periphery/MidnightBundles, EcrecoverAuthorizer, ConsumableUnitsLib, TakeAmountsLib.
- Fuera: todas las interfaces puras (src/interfaces, periphery/interfaces, ratifiers/interfaces). No hay mocks en src.
- README y AGENTS.md no excluyen nada de src. AGENTS.md pide fijarse en documentación, eventos y tests (eso es nivel QA).

## Build y herramientas
- `git submodule update --init --depth 1` (forge-std). solc 0.8.34 se descargó solo.
- `forge build --ast --skip test --skip script` con via_ir y optimizador: unos 4 min 47 s, funcionó.
- Sin via_ir no compila (stack too deep). Para los tests usé via_ir sin optimizador (`FOUNDRY_OPTIMIZER=false`, con --out y --cache-path en /tmp para no ensuciar el caché del repo): unos 50 s.
- `correr.sh --sin-compilar`: funcionó. Detectores: 14 llamada_arbitraria (todas ruido: tokens de mercado y SafeTransferLib), 4 ajuste_en_vuelo y 5 ajuste_trabable (ruido o por diseño: setConsumed se cancela con max, y el snapshot de fees por defecto al crear el mercado está documentado). Listas activadas: permit, tokens-raros, firmas, try-catch, nft-callbacks y cadenas-cruzadas (las dos últimas no aplican).
- `mapa.py armar --con-vistas` (la superficie de los ratifiers es de firmas o vistas): 53 funciones.
- No usé gen_handler.py: el ABI de structs anidados (Offer, Market) no sirve con el handler genérico, así que escribí el handler a mano.
- No corrí Certora (no hay llave). Usé las specs y su README como especificación.

## Cobertura (mapa.py revisar)
- 382/583 (66 %) contando vistas y getters triviales.
- En las 31 funciones que cambian estado: unas 86 %. Lo que falta son enfoques que no aplican y no marqué como hechos: oraculos, integraciones y cadenas en los setters de admin; oraculos y cadenas en Bundles; varios en los ratifiers. Los getters triviales solo pasaron por docs y contabilidad.

## Fuzz (test/nexus/)
- MidnightHandler.sol: handler propio con 4 actores, uno de ellos un contrato reentrante (ReentrantUser) que en onBuy retira el crédito antes de pagar y en onSell aporta colateral. Hace take buy/sell, maxUnits/maxAssets, reduceOnly, callbacks, withdraw, repay, supply/withdraw de colateral, liquidate (0/0, repaid, seized, modo normal y post-vencimiento), precios, warp, updatePosition, claims y cambio de fee continua. Los fees están al máximo.
- MidnightInvariant.t.sol revisa:
  - totalUnits == suma de deuda + withdrawable;
  - suma de créditos al día + fee acumulada + continuousFeeCredit <= totalUnits, pendingFee <= credit, y nadie con crédito y deuda a la vez;
  - solvencia por token;
  - el TESTIGO (prestamista inactivo) no pierde valor nominal (credit - pendingFee) salvo que suba el lossFactor.
- Campañas: invariantes de 200x200 y 300x100 (con fail_on_revert, retirar, repagar o reclamar lo disponible nunca revirtió). La caminata aleatoria de 600x120 con chequeo de invariantes en cada paso sí generó liquidaciones con deuda incobrable (lossFactor sube); en la mayoría de las corridas cortas no hubo liquidaciones, así que el estrés de deuda incobrable es moderado. Todo pasó.
- BundlesReentrancy.t.sol: un maker malicioso reentra en MidnightBundles desde onSell mientras el bundler tiene los tokens de la víctima; la llamada anidada revierte (underflow en el reembolso) y el bundler queda en 0. PASA, así que no hay robo.
- Tests del repo corridos: HashLibTest, TickLibTest, IdLibTest y TakeAmountsTest pasan (incluye las constantes de typehash).

## Candidatos y abogado del diablo
- N-01 (L, Low en Cantina): con precio 0 en el oráculo, liquidate por seizedAssets embarga gratis (repaidUnits redondea a 0) y realiza toda la deuda como incobrable; en la PoC el lossFactor queda al máximo y el mercado queda bloqueado para take. PoC: test/nexus/ZeroPriceSeize.t.sol, PASA. Abogado: depende de que falle un oráculo, que es parámetro de mercado de confianza; Morpho Blue se comporta igual; LIVENESS menciona precio 0 solo para la vía repaid. Veredicto: baja_a_L.
- Descartados:
  - Liquidación post-vencimiento o autoliquidación con deuda incobrable calculada con maxLif: el prestatario se queda con C·(1 - lif/maxLif). Los prestamistas reciben C/maxLif igual que en modo normal; está documentado ("assume the worst case"). Se cae.
  - Realizar deuda incobrable con 0/0, repagar el resto y retirar todo el colateral: equivale a autoliquidarse con el incentivo; los prestamistas no quedan peor. Se cae.
  - Flash-crédito: comprar crédito, retirarlo en onBuy y pagar después. Documentado (incentivo a tomar ofertas con precio < 1 cuando hay withdrawable). Se cae.
  - Embargo de liquidación (transient lock): se revisaron tomas anidadas, try/catch y liquidaciones dentro de callbacks; el tomador externo siempre revisa la salud al final. Sin hallazgo.
  - Reentrada en MidnightBundles desde callbacks de maker: cada llamada cuadra a 0 (reembolso o igualdad exacta); la PoC lo confirma. Se cae.
  - El bundler no puede ser payer: no implementa onBuy, onRepay ni onFlashLoan, y no puede ser maker porque nunca autoriza un ratifier. Se cae.
  - Redondeos de pendingFee y de la fee de settlement a favor del usuario: documentados en ROUNDINGS. Se caen.
  - Activar un colateral con oráculo que revierte para bloquear la liquidación: documentado. Se cae.
  - Matar un mercado llevando el lossFactor al máximo: requiere que el colateral pierda casi todo su valor; no es barato. Se cae.
- QA visto (no va en el JSON):
  - TakeAmountsLib divide entre 0 si sellerPrice == 0 (oferta buy con precio == fee, o tick con precio 0). Midnight sí acepta esa toma, y en los bundles eso revierte todo porque se evalúa fuera del try (ya documentado en general).
  - IMidnightBundles llama al parámetro `receiverIfTakerIsSeller` y la implementación `receiver`.
  - Errata en TickLib ("ticks than are").
  - El README de Certora dice que EcrecoverAuthorizer sube el nonce del firmante; en realidad sube el del authorizer.

## Lo que NO revisé a fondo
- Corrección numérica de TickLib.wExp y tickToPrice tick por tick (confié en TickToPrice.spec y ticks_exact.json).
- Typehashes de HashLib verificados solo con HashLibTest, no a mano.
- Tokens no estándar (USDT, sin retorno) en el fuzz; solo ERC20 normal.
- Mercados con lltv = 1 y con muchos colaterales (hasta 16 activos) en el fuzz: el handler usa 2 colaterales y casi todo en uno.
- No corrí la suite completa de tests del repo ni las specs de Certora.
