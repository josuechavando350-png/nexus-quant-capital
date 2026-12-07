# Lista de chequeo: tokens-raros

Se activa con: `IERC20|SafeERC20|transferFrom|\.approve\(`

- [ ] USDT y similares: approve sin retorno bool y que exige poner en 0 antes; usar SafeERC20/forceApprove.
- [ ] Tokens con comisión al transferir: registrar lo recibido, no lo pedido.
- [ ] Tokens con rebase, con listas negras (USDC/USDT) que pueden congelar retiros o liquidaciones.
- [ ] Decimales distintos de 18 (USDC 6, WBTC 8) en conversiones y precios.
- [ ] Tokens con hooks (ERC777) y reentrada; transferencias de 0 que revierten.
