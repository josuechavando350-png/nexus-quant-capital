# Monetrix (Code4rena 2026-04) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 ~16:12 hora CDMX

Candidatos:
- M/H? sUSDM.injectYield sube la tasa de golpe (sin vesting ni retraso). Quien deposita justo antes de la inyección y pide cooldownShares justo después congela su parte del rendimiento sin haber estado expuesto. PoC: test/nexus/YieldSandwich.t.sol — con 1 bloque en staking, el atacante se lleva 5 000 de 10 000 USDM de rendimiento (la mitad, igual que un staker de 30 días).
- Revisado sin hallazgo: compuertas de settleDailyPnL (intervalo, superávit distribuible, tope anual) y la contabilidad de redenciones (el USDM se queda en el vault hasta el claim, no hay doble conteo).
Sin tiempo para: PrecompileReader / ActionEncoder / TokenMath (conversiones de decimales), donde el README pone mucho peso.
