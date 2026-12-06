# Morpheus (Code4rena 2025-08) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 ~16:00 hora CDMX

Sin arnés de fuzzing (proyecto Hardhat con Aave, Chainlink, Uniswap y LayerZero; montar mocks no cabía en el tiempo). Revisión manual guiada por las reglas del README.

Candidatos (sin PoC):
- H/M? Distributor.distributeRewards reparte las recompensas MOR del periodo en proporción al rendimiento medido como balanceOf(token o aToken) − lastUnderlyingBalance. Cualquiera puede donar tokens/aTokens directo al Distributor justo antes de una distribución para inflar el "rendimiento" de un deposit pool donde tiene stake y llevarse una parte desproporcionada del MOR del periodo (la donación se va como yield al L1Sender, pero el MOR capturado puede valer más).
- M? Con estrategia AAVE, el balance de aToken puede quedar 1 wei por debajo de lastUnderlyingBalance tras supply/withdraw (redondeo de Aave); `balance_ - lastUnderlyingBalance` revierte y bloquea stake/withdraw/claim de todo el reward pool hasta que se acumule interés.
- L? DepositPool.migrate exige remainder_ > 0; si el token no generó rendimiento, la migración revierte y stake/withdraw quedan bloqueados (isMigrationOver = false).
- L? Si totalVirtualDeposited = 0, las recompensas del periodo se marcan como distribuidas y nadie las recibe.
