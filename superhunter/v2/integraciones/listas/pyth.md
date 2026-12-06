# Lista de chequeo: pyth

Se activa con: `IPyth|PythStructs|getPriceUnsafe|getPriceNoOlderThan|updatePriceFeeds|PythOracle`

- [ ] Oráculo pull: el usuario elige cuándo y con qué precio actualizar; ¿puede operar con el precio guardado y actualizar en la misma transacción?
- [ ] Revisar conf (intervalo de confianza), expo (exponente negativo y rangos) y publishTime (staleness y precios del futuro).
- [ ] getPriceUnsafe sin chequeo de staleness; vistas previas que aceptan precios más viejos que la operación real.
- [ ] Pago del fee de actualización: msg.value exacto, sobrantes, reembolsos y multicall.
- [ ] Pyth Entropy: números de secuencia por proveedor; cambiar de proveedor con solicitudes pendientes.
