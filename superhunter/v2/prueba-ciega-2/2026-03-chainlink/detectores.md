# Pistas de los detectores propios

Son pistas para revisar, no hallazgos confirmados.

## llamada_arbitraria (1)
- [alta] AuctionBidder.auctionCallback(address,address,uint256,bytes) — destino y datos de la llamada salen de parámetros del usuario; revisar qué puede ejecutar el contrato en nombre propio (transferir NFTs, tokens, aprobaciones) [src/Caller.sol:27]

## ajuste_en_vuelo (11)
- [media] GPV2CompatibleAuction.performUpkeep(bytes) — cambia s_auctionStarts, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/BaseAuction.sol:305]
- [media] GPV2CompatibleAuction.setMinBidUsdValue(uint88) — cambia s_minBidUsdValue, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/BaseAuction.sol:466]
- [media] GPV2CompatibleAuction.setAssetOut(address) — cambia s_assetOut, s_assetParams, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/BaseAuction.sol:491]
- [media] GPV2CompatibleAuction.applyAssetParamsUpdates(struct BaseAuction.ApplyAssetParamsUpdate[],address[]) — cambia s_assetParams, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/BaseAuction.sol:582]
- [media] GPV2CompatibleAuction.transmit(bytes[]) — cambia s_dataStreamsPrice, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PriceManager.sol:133]
- [media] GPV2CompatibleAuction.applyFeedInfoUpdates(struct PriceManager.ApplyFeedInfoUpdateParams[],address[]) — cambia s_dataStreamsPrice, s_feedInfo, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PriceManager.sol:193]
- [media] GPV2CompatibleAuction.emergencyPause() — cambia _paused, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PausableWithAccessControl.sol:35]
- [media] GPV2CompatibleAuction.emergencyUnpause() — cambia _paused, que leen bid mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PausableWithAccessControl.sol:48]
- [media] AuctionBidder.setAuction(address) — cambia s_auction, que leen auctionCallback mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/AuctionBidder.sol:140]
- [media] AuctionBidder.emergencyPause() — cambia _paused, que leen auctionCallback mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PausableWithAccessControl.sol:35]
- [media] AuctionBidder.emergencyUnpause() — cambia _paused, que leen auctionCallback mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [src/PausableWithAccessControl.sol:48]
