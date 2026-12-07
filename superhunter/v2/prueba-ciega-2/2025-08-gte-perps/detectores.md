# Pistas de los detectores propios

Son pistas para revisar, no hallazgos confirmados.

## retorno_ignorado (2)
- [alta] Launchpad.initialize(address,address,address,address,bytes) — approve() sin revisar el retorno; con USDT y tokens que no devuelven bool, falla en silencio o revierte (usar SafeERC20/forceApprove) [contracts/launchpad/Launchpad.sol:185]
- [alta] Launchpad.updateQuoteAsset(address) — approve() sin revisar el retorno; con USDT y tokens que no devuelven bool, falla en silencio o revierte (usar SafeERC20/forceApprove) [contracts/launchpad/Launchpad.sol:386]

## tabla_entradas (1)
- [alta] PerpManager.depositTo(address,uint256) — 'depositfreecollateral' en PerpManager: PerpManager.depositTo llegan sin assertHasRole, que sí revisan PerpManager.deposit [contracts/perps/PerpManager.sol:111]

## ajuste_en_vuelo (3)
- [media] PerpManager.createMarket(bytes32,struct MarketParams) — cambia _getStorage(), que leen amendLimitOrder, amendLimitOrderBackstop, cancelLimitOrders, cancelLimitOrdersBackstop, placeOrder, postLimitOrderBackstop mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [contracts/perps/modules/AdminPanel.sol:145]
- [media] Launchpad.updateInitCodeHash(bytes) — cambia uniV2InitCodeHash, que leen buy mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [contracts/launchpad/Launchpad.sol:396]
- [media] Launchpad.updateLaunchFee(uint256) — cambia launchFee, que leen launch mientras hay procesos abiertos; ¿qué pasa si se cambia a la mitad? [contracts/launchpad/Launchpad.sol:409]

## ajuste_trabable (6)
- [media] Launchpad.updateQuoteAsset(address) — el ajuste revierte según _launches, que los usuarios pueden mover; ¿alguien puede bloquear este ajuste depositando o actuando antes? [contracts/launchpad/Launchpad.sol:383]
- 5 pistas de prioridad baja (ver detectores.json)
