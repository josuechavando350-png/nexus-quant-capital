# Lista de chequeo: uniswap

Se activa con: `IUniswapV2|IUniswapV3|ISwapRouter|slot0|IQuoter|IPoolManager|PoolKey|sqrtPriceX96`

- [ ] slot0 como precio: manipulable en el mismo bloque; usar TWAP con ventana suficiente.
- [ ] Swaps sin minAmountOut real o con deadline = block.timestamp.
- [ ] Quoters que tragan reversiones y devuelven 0 (sin protección de slippage aguas abajo).
- [ ] Ticks y rangos en los bordes; liquidez concentrada que sale del rango.
- [ ] v4: hooks, deltas sin saldar, callbacks de unlock.
