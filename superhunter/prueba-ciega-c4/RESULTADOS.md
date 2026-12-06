# Prueba ciega SUPERHUNTER — 10 concursos Code4rena (calificada contra reportes oficiales)
Hallazgos escritos ANTES de abrir cada reporte. Oficiales: 29 H/M (4 H, 25 M).

Aciertos completos (3, todos con PoC):
- SukukFi M-03 (precio corrompido por max(0) cuando lo reservado supera el saldo) — PoC + ityfuzz
- Intuition M-01 (validUntil/validAfter sin firmar) — PoC
- Garden M-01 (approve sin revisar el retorno, USDT bloqueado en UDA) — PoC
Parciales (2, sin PoC): Morpheus M-02 (saldo registrado vs real → underflow; yo lo vi en aToken, ellos en stETH); Megapot M-01 (parámetros globales cambiados a mitad del sorteo; yo lo vi en el reembolso).
Highs: 0 de 4 (SukukFi H-01 falta de autorización en withdraw/redeem; Megapot H-01 llamada arbitraria en BridgeManager, H-02 gas, H-03 tope de LP).
Concursos limpios (0 H/M): Upside y Covenant — el fuzz dijo "limpio" en ambos y acertó.

Recall: 3/29 completos (10%), 5/29 con parciales (17%).
Precisión a nivel M+: 5 válidos/parciales de 18 reclamados (28%). Con PoC: 3 de 5 (60%). Sin PoC: 2 parciales de 13.
Fallos de cobertura: Megapot sin revisar BridgeManager ni settlement; Morpheus y Brix sin harness; Garden solo EVM.
