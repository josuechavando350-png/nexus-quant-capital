# Lista de chequeo: hypercore

Se activa con: `0x0000000000000000000000000000000000000800|CoreWriter|HyperCore|L1Read|spotBalance|perpPosition|hyperliquid|Hyperliquid`

- [ ] Lecturas de precompiles: decodificar todos los campos (supply y borrow, margen, deuda) y no solo uno.
- [ ] Las acciones de CoreWriter se ejecutan después y pueden fallar en silencio: no asumir el resultado en la misma transacción.
- [ ] Cuenta del vault que todavía no existe en HyperCore; TIF de órdenes; exponentes de notional extremos.
