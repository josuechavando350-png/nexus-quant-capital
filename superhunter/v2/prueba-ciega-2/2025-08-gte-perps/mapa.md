# Mapa de superficie

## SimpleBondingCurve (contracts/launchpad/BondingCurves/SimpleBondingCurve.sol)
- `init(bytes)` — onlyLaunchpad; escribe: VIRTUAL_BASE, VIRTUAL_QUOTE; externas: ninguna
- `initializeCurve(address,uint256,uint256)` — onlyLaunchpad; escribe: reserves, supply; externas: ninguna
- `setReserves(address,uint256,uint256)` — onlyLaunchpadOwner; escribe: reserves; externas: owner
- `setVirtualReserves(uint256,uint256)` — onlyLaunchpadOwner; escribe: VIRTUAL_BASE, VIRTUAL_QUOTE; externas: owner
- `buy(address,uint256)` — onlyLaunchpad; escribe: reserves; externas: ninguna
- `sell(address,uint256)` — onlyLaunchpad; escribe: reserves; externas: ninguna

## Distributor (contracts/launchpad/Distributor.sol)
- `initialize(address)` — onlyOwner; escribe: initialized, launchpad; externas: ninguna
- `skimExcessRewards(address,uint256)` — onlyOwnerOrRoles; escribe: nada; externas: ninguna
- `endRewards(contract IGTELaunchpadV2Pair)` — onlyLaunchpad; escribe: nada; externas: endRewardsAccrual
- `createRewardsPair(address,address)` — onlyLaunchpad; escribe: nada; externas: ninguna
- `addRewards(address,address,uint128,uint128)` — sin modificadores; escribe: getRewardPool(), totalPendingRewards; externas: ninguna
- `increaseStake(address,address,uint96)` — onlyLaunchpad; escribe: totalPendingRewards; externas: ninguna
- `decreaseStake(address,address,uint96)` — onlyLaunchpad; escribe: totalPendingRewards; externas: ninguna
- `claimRewards(address)` — sin modificadores; escribe: totalPendingRewards; externas: ninguna
- `grantRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceRoles(uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transferOwnership(address)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: nada; externas: ninguna
- `requestOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `cancelOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `completeOwnershipHandover(address)` — onlyOwner; escribe: nada; externas: ninguna

## LaunchToken (contracts/launchpad/LaunchToken.sol)
- `unlock()` — onlyLaunchpad; escribe: eventNonce, unlocked; externas: ninguna
- `mint(uint256)` — onlyLaunchpad; escribe: bondingShare, eventNonce, totalFeeShare; externas: decreaseStake, endRewards, increaseStake
- `approve(address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transfer(address,uint256)` — sin modificadores; escribe: bondingShare, eventNonce, totalFeeShare; externas: decreaseStake, endRewards, increaseStake
- `transferFrom(address,address,uint256)` — sin modificadores; escribe: bondingShare, eventNonce, totalFeeShare; externas: decreaseStake, endRewards, increaseStake
- `permit(address,address,uint256,uint256,uint8,bytes32,bytes32)` — sin modificadores; escribe: nada; externas: ninguna

## Launchpad (contracts/launchpad/Launchpad.sol)
- `initialize(address,address,address,address,bytes)` — initializer; escribe: currentBondingCurve, currentQuoteAsset, getEventNonceStorage(), launchpadLPVault; externas: approve, init
- `launch(string,string,string)` — nonReentrant; escribe: _launches, getEventNonceStorage(); externas: createRewardsPair, initializeCurve, mint
- `buy(struct ILaunchpad.BuyData)` — nonReentrant, onlyBondingActive, onlySenderOrOperator; escribe: _launches, getEventNonceStorage(); externas: addLiquidity, baseSoldFromCurve, bondingSupply, buy, createPair, getAmountIn, getOperatorRoleApprovals, quoteBoughtByCurve, skim, swapTokensForExactTokens, totalSupply, unlock
- `sell(address,address,address,uint256,uint256)` — nonReentrant, onlyBondingActive, onlySenderOrOperator; escribe: getEventNonceStorage(); externas: baseSoldFromCurve, getOperatorRoleApprovals, quoteBoughtByCurve, sell
- `updateBondingCurve(address)` — onlyOwner; escribe: currentBondingCurve, getEventNonceStorage(); externas: ninguna
- `updateQuoteAsset(address)` — onlyOwner; escribe: currentQuoteAsset, getEventNonceStorage(); externas: approve, decimals
- `updateInitCodeHash(bytes)` — onlyOwner; escribe: uniV2InitCodeHash; externas: ninguna
- `pullFees()` — onlyOwner; escribe: nada; externas: ninguna; llamadas de bajo nivel: 1
- `updateLaunchFee(uint256)` — onlyOwner; escribe: launchFee; externas: ninguna
- `updateLaunchpadLPVault(address)` — onlyOwner; escribe: launchpadLPVault; externas: ninguna
- `increaseStake(address,uint96)` — onlyLaunchAsset; escribe: nada; externas: increaseStake
- `decreaseStake(address,uint96)` — onlyLaunchAsset; escribe: nada; externas: decreaseStake
- `endRewards()` — onlyLaunchAsset; escribe: nada; externas: endRewards
- `transferOwnership(address)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: nada; externas: ninguna
- `requestOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `cancelOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `completeOwnershipHandover(address)` — onlyOwner; escribe: nada; externas: ninguna

## LaunchpadLPVault (contracts/launchpad/LaunchpadLPVault.sol)
- `initialize(address,address)` — initializer; escribe: _getOwnable2StepStorage(), _getOwnableStorage(), launchpad; externas: ninguna
- `fallback()` — sin modificadores; escribe: nada; externas: ninguna
- `transferOwnership(address)` — onlyOwner; escribe: _getOwnable2StepStorage(); externas: ninguna
- `acceptOwnership()` — sin modificadores; escribe: _getOwnable2StepStorage(), _getOwnableStorage(); externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: _getOwnable2StepStorage(), _getOwnableStorage(); externas: ninguna

## GTELaunchpadV2Pair (contracts/launchpad/uniswap/GTELaunchpadV2Pair.sol)
- `initialize(address,address,address,address)` — sin modificadores; escribe: launchpadFeeDistributor, launchpadLp, rewardsPoolActive, token0, token1; externas: ninguna
- `endRewardsAccrual()` — sin modificadores; escribe: accruedLaunchpadFee0, accruedLaunchpadFee1, blockTimestampLast, price0CumulativeLast, price1CumulativeLast, reserve0, reserve1, rewardsPoolActive; externas: addRewards, balanceOf; llamadas de bajo nivel: 1
- `mint(address)` — lock; escribe: accruedLaunchpadFee0, accruedLaunchpadFee1, balanceOf, blockTimestampLast, kLast, price0CumulativeLast, price1CumulativeLast, reserve0, reserve1, totalSupply, unlocked; externas: addRewards, balanceOf, feeTo; llamadas de bajo nivel: 1
- `burn(address)` — lock; escribe: accruedLaunchpadFee0, accruedLaunchpadFee1, balanceOf, blockTimestampLast, kLast, price0CumulativeLast, price1CumulativeLast, reserve0, reserve1, totalSupply, unlocked; externas: addRewards, balanceOf, feeTo; llamadas de bajo nivel: 2
- `swap(uint256,uint256,address,bytes)` — lock; escribe: accruedLaunchpadFee0, accruedLaunchpadFee1, blockTimestampLast, price0CumulativeLast, price1CumulativeLast, reserve0, reserve1, unlocked; externas: addRewards, balanceOf, uniswapV2Call; llamadas de bajo nivel: 2
- `skim(address)` — lock; escribe: unlocked; externas: balanceOf; llamadas de bajo nivel: 1
- `sync()` — lock; escribe: accruedLaunchpadFee0, accruedLaunchpadFee1, blockTimestampLast, price0CumulativeLast, price1CumulativeLast, reserve0, reserve1, unlocked; externas: addRewards, balanceOf; llamadas de bajo nivel: 1
- `approve(address,uint256)` — sin modificadores; escribe: allowance; externas: ninguna
- `transfer(address,uint256)` — sin modificadores; escribe: balanceOf; externas: ninguna
- `transferFrom(address,address,uint256)` — sin modificadores; escribe: allowance, balanceOf; externas: ninguna
- `permit(address,address,uint256,uint256,uint8,bytes32,bytes32)` — sin modificadores; escribe: allowance, nonces; externas: ninguna

## GTELaunchpadV2PairFactory (contracts/launchpad/uniswap/GTELaunchpadV2PairFactory.sol)
- `createPair(address,address)` — sin modificadores; escribe: getPair; externas: initialize, push
- `setFeeTo(address)` — sin modificadores; escribe: feeTo; externas: ninguna
- `setFeeToSetter(address)` — sin modificadores; escribe: feeToSetter; externas: ninguna

## GTL (contracts/perps/GTL.sol)
- `initialize(address)` — initializer; escribe: nada; externas: ninguna
- `queueWithdrawal(uint256)` — sin modificadores; escribe: _queuedShares, _queuedWithdrawal, _withdrawalCounter; externas: ninguna
- `cancelWithdrawal(uint256)` — sin modificadores; escribe: _queuedShares, _queuedWithdrawal, _withdrawalQueue; externas: ninguna
- `processWithdrawals(uint256)` — onlyAdmin; escribe: _queuedShares, _queuedWithdrawal, _withdrawalQueue; externas: getAccountValue, getFreeCollateralBalance, getOrderbookCollateral
- `grantAdminRole(address)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeAdminRole(address)` — onlyOwner; escribe: nada; externas: ninguna
- `approveOperator(address)` — onlyOwner; escribe: nada; externas: approveOperator
- `disapproveOperator(address)` — onlyOwner; escribe: nada; externas: disapproveOperator
- `addSubaccount(uint256)` — onlyPerpManager; escribe: nada; externas: ninguna
- `removeSubaccount(uint256)` — onlyPerpManager; escribe: nada; externas: ninguna
- `grantRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceRoles(uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transferOwnership(address)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: nada; externas: ninguna
- `requestOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `cancelOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `completeOwnershipHandover(address)` — onlyOwner; escribe: nada; externas: ninguna
- `deposit(uint256,address)` — sin modificadores; escribe: nada; externas: getAccountValue, getFreeCollateralBalance, getOrderbookCollateral
- `mint(uint256,address)` — sin modificadores; escribe: nada; externas: getAccountValue, getFreeCollateralBalance, getOrderbookCollateral
- `withdraw(uint256,address,address)` — sin modificadores; escribe: nada; externas: ninguna
- `redeem(uint256,address,address)` — sin modificadores; escribe: nada; externas: getAccountValue, getFreeCollateralBalance, getOrderbookCollateral
- `approve(address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transfer(address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transferFrom(address,address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `permit(address,address,uint256,uint256,uint8,bytes32,bytes32)` — sin modificadores; escribe: nada; externas: ninguna

## PerpManager (contracts/perps/PerpManager.sol)
- `deposit(address,uint256)` — onlySenderOrOperator; escribe: nada; externas: ninguna
- `withdraw(address,uint256)` — onlySenderOrOperator; escribe: nada; externas: ninguna
- `depositTo(address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `depositFromSpot(address,uint256)` — onlySenderOrOperator; escribe: nada; externas: withdrawToPerps
- `withdrawToSpot(address,uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `addMargin(address,uint256,uint256)` — onlySenderOrOperator; escribe: nada; externas: ninguna
- `removeMargin(address,uint256,uint256)` — onlySenderOrOperator; escribe: nada; externas: ninguna
- `setPositionLeverage(bytes32,address,uint256,uint256)` — onlySenderOrOperator; escribe: nada; externas: ninguna
- `placeOrder(address,struct PlaceOrderArgs)` — onlySenderOrOperator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `postLimitOrderBackstop(address,struct PlaceOrderArgs)` — onlySenderOrOperator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `amendLimitOrder(address,struct AmendLimitOrderArgs)` — onlySenderOrOperator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `cancelLimitOrders(bytes32,address,uint256,uint256[])` — onlySenderOrOperator, onlyActiveProtocol; escribe: nada; externas: ninguna
- `amendLimitOrderBackstop(address,struct AmendLimitOrderArgs)` — onlySenderOrOperator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `cancelLimitOrdersBackstop(bytes32,address,uint256,uint256[])` — onlySenderOrOperator, onlyActiveProtocol; escribe: nada; externas: ninguna
- `cancelConditionalOrders(address,uint256[])` — onlySenderOrOperator, onlyActiveProtocol; escribe: loadClearingHouse(); externas: ninguna
- `approveOperator(address,address,uint256)` — onlySenderOrOperatorHub; escribe: _getOperatorStorage(), getEventNonceStorage(); externas: ninguna
- `disapproveOperator(address,address,uint256)` — onlySenderOrOperatorHub; escribe: _getOperatorStorage(), getEventNonceStorage(); externas: ninguna
- `liquidate(bytes32,address,uint256)` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `backstopLiquidate(bytes32,address,uint256)` — onlyBackstopLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `deleverage(bytes32,struct DeleveragePair[])` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `delistClose(bytes32,struct Account[])` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `initialize(address,uint16[],uint16[])` — initializer; escribe: nada; externas: ninguna
- `createMarket(bytes32,struct MarketParams)` — onlyAdmin; escribe: _getStorage(), loadBookSettings(); externas: ninguna
- `setMarkPrice(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `settleFunding(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `setFeeTiers(address[],enum FeeTier[])` — onlyAdmin; escribe: nada; externas: ninguna
- `setLiquidatorPoints(address,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `grantAdmin(address)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeAdmin(address)` — onlyOwner; escribe: nada; externas: ninguna
- `insuranceFundDeposit(uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `insuranceFundWithdraw(uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `placeTwapOrder(address,struct PlaceOrderArgs,struct SignData)` — onlyAdmin, onlyActiveProtocol; escribe: loadClearingHouse(), loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `placeTPSLOrder(address,struct PlaceOrderArgs,struct Condition,struct SignData)` — onlyAdmin, onlyActiveProtocol; escribe: loadClearingHouse(), loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `setTakerFeeRates(uint16[])` — onlyAdmin; escribe: nada; externas: ninguna
- `setMakerFeeRates(uint16[])` — onlyAdmin; escribe: nada; externas: ninguna
- `activateProtocol()` — onlyAdmin; escribe: loadClearingHouse(); externas: ninguna
- `deactivateProtocol()` — onlyAdmin; escribe: loadClearingHouse(); externas: ninguna
- `activateMarket(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `deactivateMarket(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `delistMarket(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `relistMarket(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `enableCrossMargin(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `disableCrossMargin(bytes32)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMaxLeverage(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMinMarginRatio(bytes32,uint256)` — onlyAdmin; escribe: loadMarketSettings(); externas: ninguna
- `setLiquidationFeeRate(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setDivergenceCap(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setReduceOnlyCap(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setPartialLiquidationThreshold(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setPartialLiquidationRate(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setFundingInterval(bytes32,uint256,uint256)` — onlyAdmin; escribe: loadFundingRateSettings(); externas: ninguna
- `setResetIterations(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setFundingClamps(bytes32,uint256,uint256)` — onlyAdmin; escribe: loadFundingRateSettings(); externas: ninguna
- `setInterestRate(bytes32,int256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMaxNumOrders(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMaxLimitsPerTx(bytes32,uint8)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMinLimitOrderAmountInBase(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setTickSize(bytes32,uint256)` — onlyAdmin; escribe: nada; externas: ninguna
- `setMarketSettings(bytes32,struct MarketSettings)` — onlyAdmin; escribe: nada; externas: ninguna
- `setFundingRateSettings(bytes32,struct FundingRateSettings)` — onlyAdmin; escribe: nada; externas: ninguna
- `setBookSettings(bytes32,struct BookSettings)` — onlyAdmin; escribe: loadBookSettings(); externas: ninguna
- `grantRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceRoles(uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transferOwnership(address)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: nada; externas: ninguna
- `requestOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `cancelOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `completeOwnershipHandover(address)` — onlyOwner; escribe: nada; externas: ninguna

## LiquidatorPanel (contracts/perps/modules/LiquidatorPanel.sol)
- `liquidate(bytes32,address,uint256)` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `backstopLiquidate(bytes32,address,uint256)` — onlyBackstopLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `deleverage(bytes32,struct DeleveragePair[])` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `delistClose(bytes32,struct Account[])` — onlyLiquidator, onlyActiveProtocol; escribe: loadMarketMetadata(); externas: addSubaccount, removeSubaccount
- `grantRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `revokeRoles(address,uint256)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceRoles(uint256)` — sin modificadores; escribe: nada; externas: ninguna
- `transferOwnership(address)` — onlyOwner; escribe: nada; externas: ninguna
- `renounceOwnership()` — onlyOwner; escribe: nada; externas: ninguna
- `requestOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `cancelOwnershipHandover()` — sin modificadores; escribe: nada; externas: ninguna
- `completeOwnershipHandover(address)` — onlyOwner; escribe: nada; externas: ninguna
