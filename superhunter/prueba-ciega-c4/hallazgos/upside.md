# Upside (Code4rena 2025-05) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 15:52 hora CDMX

Invariantes (forge 3 840 llamadas + ityfuzz 280 s): PASAN
- solvencia USDC y metacoin, reservas nunca bajo INITIAL_LIQUIDITY_RESERVES
- comprar y vender de inmediato nunca da ganancia

Candidatos (revisión manual, sin PoC):
- M? withdrawLiquidity: el temporizador de 14 días nunca se reinicia; después del primer retiro el owner puede retirar sin espera (el README dice que cada retiro requiere el cooldown). Rol de confianza.
- L? Después de withdrawLiquidity (metaCoinReserves = 0) las compras se siguen aceptando y entregan 0 metacoins: el comprador pierde su USDC si no pone minimumOut.
- L? Compras diminutas: la comisión redondea a 0.
- L? Cualquiera puede tokenizar primero una URL ajena y quedarse con las comisiones de deployer.
