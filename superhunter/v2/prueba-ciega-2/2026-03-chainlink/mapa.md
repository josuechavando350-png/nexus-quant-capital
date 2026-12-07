# Mapa de superficie

## AuctionBidder (src/AuctionBidder.sol)
- `bid(address,uint256,struct Caller.Call[])` — whenNotPaused, onlyRole; escribe: nada; externas: balanceOf, bid, getAssetOut, getAssetOutAmount; llamadas de bajo nivel: 2
- `auctionCallback(address,address,uint256,bytes)` — whenNotPaused; escribe: nada; externas: ninguna; llamadas de bajo nivel: 3
- `withdraw(struct Common.AssetAmount[],address)` — onlyRole; escribe: nada; externas: ninguna; llamadas de bajo nivel: 1
- `setAuction(address)` — onlyRole; escribe: s_auction; externas: supportsInterface
- `setReceiver(address)` — onlyRole; escribe: s_receiver; externas: ninguna
- `emergencyPause()` — onlyRole; escribe: _paused; externas: ninguna
- `emergencyUnpause()` — onlyRole; escribe: _paused; externas: ninguna
- `grantRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `revokeRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `renounceRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `beginDefaultAdminTransfer(address)` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `cancelDefaultAdminTransfer()` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `acceptDefaultAdminTransfer()` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `changeDefaultAdminDelay(uint48)` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna
- `rollbackDefaultAdminDelay()` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna

## GPV2CompatibleAuction (src/GPV2CompatibleAuction.sol)
- `invalidateOrders(bytes[])` — onlyRole; escribe: nada; externas: invalidateOrder
- `performUpkeep(bytes)` — whenNotPaused, whenAssetOutConfigured, onlyRole; escribe: s_auctionStarts; externas: balanceOf, decimals, latestRoundData, transferForSwap; llamadas de bajo nivel: 2
- `bid(address,uint256,bytes)` — whenNotPaused; escribe: s_entered; externas: auctionCallback, balanceOf, decimals, latestRoundData; llamadas de bajo nivel: 1
- `setMinBidUsdValue(uint88)` — onlyRole; escribe: s_minBidUsdValue; externas: ninguna
- `setAssetOut(address)` — onlyRole; escribe: s_assetOut, s_assetParams; externas: ninguna
- `setAssetOutReceiver(address)` — onlyRole; escribe: s_assetOutReceiver; externas: ninguna
- `setFeeAggregator(address)` — onlyRole; escribe: s_feeAggregator; externas: supportsInterface
- `applyAssetParamsUpdates(struct BaseAuction.ApplyAssetParamsUpdate[],address[])` — whenNotPaused, onlyRole; escribe: s_assetParams; externas: decimals
- `transmit(bytes[])` — onlyRole; escribe: s_dataStreamsPrice; externas: verifyBulk
- `applyFeedInfoUpdates(struct PriceManager.ApplyFeedInfoUpdateParams[],address[])` — onlyRole; escribe: s_dataStreamsFeedIdToAsset, s_dataStreamsPrice, s_feedInfo; externas: ninguna
- `emergencyWithdraw(address,struct Common.AssetAmount[])` — whenPaused, onlyRole; escribe: nada; externas: ninguna; llamadas de bajo nivel: 1
- `emergencyWithdrawNative(address payable,uint256)` — whenPaused, onlyRole; escribe: nada; externas: ninguna; llamadas de bajo nivel: 1
- `emergencyPause()` — onlyRole; escribe: _paused; externas: ninguna
- `emergencyUnpause()` — onlyRole; escribe: _paused; externas: ninguna
- `grantRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `revokeRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `renounceRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `beginDefaultAdminTransfer(address)` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `cancelDefaultAdminTransfer()` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `acceptDefaultAdminTransfer()` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `changeDefaultAdminDelay(uint48)` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna
- `rollbackDefaultAdminDelay()` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna

## WorkflowRouter (src/WorkflowRouter.sol)
- `onReport(bytes,bytes)` — whenNotPaused, onlyRole; escribe: nada; externas: ninguna; llamadas de bajo nivel: 1
- `applyAllowlistedWorkflowsUpdates(bytes32[],struct WorkflowRouter.AllowlistedWorkflow[])` — onlyRole; escribe: nada; externas: ninguna
- `applyAllowlistedTargetsUpdates(bytes32,address[],struct WorkflowRouter.TargetSelectors[])` — onlyRole; escribe: nada; externas: ninguna
- `applyAllowlistedSelectorsUpdates(bytes32,address,bytes4[],bytes4[])` — onlyRole; escribe: nada; externas: ninguna
- `emergencyPause()` — onlyRole; escribe: _paused; externas: ninguna
- `emergencyUnpause()` — onlyRole; escribe: _paused; externas: ninguna
- `grantRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `revokeRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _roles; externas: ninguna
- `renounceRole(bytes32,address)` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `beginDefaultAdminTransfer(address)` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `cancelDefaultAdminTransfer()` — onlyRole; escribe: _pendingDefaultAdmin, _pendingDefaultAdminSchedule; externas: ninguna
- `acceptDefaultAdminTransfer()` — sin modificadores; escribe: _currentDefaultAdmin, _pendingDefaultAdmin, _pendingDefaultAdminSchedule, _roles; externas: ninguna
- `changeDefaultAdminDelay(uint48)` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna
- `rollbackDefaultAdminDelay()` — onlyRole; escribe: _currentDelay, _pendingDelay, _pendingDelaySchedule; externas: ninguna
