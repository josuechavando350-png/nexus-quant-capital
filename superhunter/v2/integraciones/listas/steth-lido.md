# Lista de chequeo: steth-lido

Se activa con: `stETH|IStETH|wstETH|IWstETH|Lido|submit\(|getPooledEthByShares`

- [ ] Esquina de 1-2 wei en transferencias de stETH: registrar lo recibido (balance después - antes), no lo pedido.
- [ ] stETH rebasea: saldos guardados se desfasan; usar wstETH o shares.
- [ ] Slashing: el rebase puede ser negativo; restas de rendimiento que asumen que solo sube.
- [ ] Cola de retiros de Lido: NFTs, tiempos y finalización.
