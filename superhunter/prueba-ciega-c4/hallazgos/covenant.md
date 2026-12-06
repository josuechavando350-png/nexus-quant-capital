# Covenant (Code4rena 2025-10) — hallazgos ANTES de abrir el reporte
Fuzz: ciclo atómico mint → swap → redeem → swaps a base, 64 corridas x 40 pasos (2,560 llamadas): nunca sacó más base de la que metió (PASS). Harness test/nexus/RoundTrip.t.sol.
Revisión manual: Covenant.sol completo, CovenantCurator, adaptadores Chainlink/Pyth/Cross, cálculo de estado y caps de LatentSwapLogic. Sin revisar a fondo: LatentMath, _calcSwap.

Candidatos (sin PoC):
- M? Oráculo pull (Pyth): quien llama decide si empuja una actualización y cuándo. En un multicall puede acuñar con el precio guardado, actualizar a uno más nuevo y redimir: arbitraje sin riesgo contra el mercado dentro de la ventana de maxStaleness.
- M? CovenantCurator con resolvedVaults valúa con IERC4626.convertToAssets (precio spot del vault, manipulable por donación).
- M? El interés de la deuda sigue corriendo mientras el mercado está pausado (elapsedTime incluye la pausa, hasta un debtDuration completo); los tenedores de apalancamiento no pueden salir y pagan.
- L? _checkRedeemCap no aplica si se redime todo el suministro (redeemAmount >= supply).
- L? El +1 probabilístico de comisión usa prevrandao/timestamp: manipulable por el constructor del bloque.
- L? CrossAdapter._updatePriceFeeds no valida la dirección base/quote.
