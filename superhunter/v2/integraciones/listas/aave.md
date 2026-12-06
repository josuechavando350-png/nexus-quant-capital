# Lista de chequeo: aave

Se activa con: `IPool\b|IPoolAddressesProvider|aToken|IAToken|supply\(|getReserveData|IAaveOracle`

- [ ] Redondeo de aTokens (1-2 wei): balanceOf después de supply puede ser menor que lo registrado; restas que se desbordan.
- [ ] Cambiar la dirección del Pool: revocar aprobaciones viejas, dar nuevas, migrar posiciones.
- [ ] Reservas pausadas o congeladas, supply caps alcanzados, liquidez insuficiente para retirar: ¿se traba el protocolo?
- [ ] Rendimiento calculado con balanceOf (manipulable por donación) vs contabilidad interna.
- [ ] eMode, LTV y umbral de liquidación cambian por gobernanza.
