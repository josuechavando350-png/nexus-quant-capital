# Notas del juez independiente (una línea por emparejamiento no nulo)

## 2025-04-forte
- N-01 -> M-01~: la parte secundaria (resultado de 38 dígitos con exp > -18 queda M no canónico) es la regla de M-01 (aritmética decide L solo por exponente, distinto de toPackedFloat); el defecto principal (72 dígitos sin bandera L en la rama de resta) no está en M-01.
- N-02 -> H-01: misma causa, en la rama L de sqrt se hace rMan/=10 y ++rExp antes de rExp/2.
- N-03 -> H-02: el mismo `if iszero(a) { stop() }` en sqrt.
- N-04 -> H-04~: es el mismo mecanismo (dos codificaciones M/L del mismo valor no se reconocen iguales), pero centrado en le/ge; eq solo aparece de pasada.
- N-05 -> H-03: ln no revisa el signo ni el cero (solo aplica MANTISSA_MASK).

## 2025-10-sequence
- N-01 -> H-01: firma encadenada sin el bit 0x40 arriba; recoverChained pasa checkpointer 0 con _ignoreCheckpointer y nunca se llama snapshotFor.
- N-02 -> [M-01, H-02]: describe por separado las dos causas de hashCallWithReplayProtection: falta la dirección de la billetera (replay entre billeteras, M-01) y no se ata al payload completo (ejecutar solo un prefijo del lote / front-run, H-02).

## 2025-11-sequence
- N-01 -> L-09: los saldos sobrantes en TrailsRouter (reembolsos a msg.sender = router, pullAndExecute) los roba cualquiera con execute público + aggregate3Value.

## 2025-08-gte-perps
- N-01 -> M-12: GTL.orderbookCollateral solo recorre las _subaccounts registradas vía setAssets al abrir posición; el colateral de órdenes sin llenar queda fuera de totalAssets.
- N-04 -> M-13: assertMaxLeverage solo corre en setPositionLeverage; las nuevas aperturas usan el position.leverage guardado aunque se haya bajado maxOpenLeverage.
- N-06 -> M-17: Distributor._distributeAssets paga las recompensas pendientes a msg.sender (Launchpad) en increaseStake/decreaseStake.
- N-07 -> H-07: tras el unlock nunca se llama endRewardsAccrual; con totalShares == 0, addRewards revierte NoSharesToIncentivize y bloquea el par.
- N-08 -> H-08: Launchpad.pairFor usa un salt (token0,token1) distinto del de la factory; con el par ya creado, la graduación usa una dirección sin código y revierte.
- N-09 -> M-16: PRECISION_FACTOR = 1e12 en accQuoteRewardPerShare redondea a 0 con totalShares grandes y las fees quedan atrapadas.
- N-12 -> H-01: la cola de retiros de GTL se recorre/reescribe completa (O(n)); con spam de retiros mínimos se rompen processWithdrawals y cancelWithdrawal.
- N-13 -> H-08~: es el segundo impacto de H-08 (endRewards llama a la dirección de pairFor sin código antes de graduar), pero solo cubre esa parte y mezcla otra causa (par aún no creado).
- N-14 -> [H-05, H-03]: describe por separado mint (balance - reserve cuenta las fees acumuladas como depósito, H-05) y burn (usa el balance completo con las fees, H-03).

## 2025-10-hybra-finance
- N-01 -> H-01: deposit hace deposit_for/create_lock antes de calculateShares, así que totalAssets ya incluye el monto.
- N-02 -> M-06: _claimFees transfiere todo el balanceOf de token0/token1 del gauge en vez de lo cobrado; si el token es el rewardToken, barre las emisiones.
- N-03 -> M-05: notifyRewardAmount suma rollover a la reserva pero rewardRate = rewardAmount / epochTimeRemaining lo ignora.
- N-05 -> M-08~: es el mismo defecto de _checkpoint (agrega un punto nuevo con el mismo timestamp en vez de sobrescribirlo), pero sobre point_history/totalSupplyAtT global; M-08 trata el historial por usuario.
- N-06 -> M-01: CLFactory.getSwapFee descarta las fees del módulo dinámico > 100_000 (10%) y regresa a la fee del tier.
- L-02 -> M-09: _createGauge con gaugeType 1 no verifica que el pool venga de la factory CL.
- L-03 -> M-03~: entre tres casos límite menciona el ataque de inflación del primer depositante vía donación con deposit_for (sin shares mínimas); es solo una parte del hallazgo y la presenta como teórica.

## 2026-01-olas
- N-01 -> H-02: el abi.decode del TWAP sobrescribe centerSqrtPriceX96 (spot), así que instantPrice == twapPrice y la guarda de desviación nunca se activa.
- N-02 -> [M-12, H-11~]: principal: el peso histórico acumulado más el rechazo por maxSlippage dejan updatePrice/validatePrice bloqueados para siempre (M-12); de pasada menciona que updatePrice deja guardado el incremento de cumulativePrice aunque devuelva false (H-11).
- N-04 -> H-01: en validatePrice de UniswapPriceOracle los términos acumulados se cancelan y el "TWAP" sale igual al precio spot.
- N-05 -> H-05: _withdraw copia `balance` a una variable local, hace transferencias nativas en un bucle y escribe al final; una reentrada sobrescribe la actualización.

## 2025-05-blackhole
- N-02 -> M-18: en execute, la variable local `ProposalState status` sombrea la de estado; nudge siempre lee el valor por defecto.
- N-03 -> M-16: _proposal pasa block.number - 1 a getVotes, que espera un timestamp, así que propose nunca alcanza el umbral.
- N-04 -> M-14: moveTokenDelegates filtra por ownerOf(tId) == srcRep, así que una transferencia borra los checkpoints delegados del representante.
- N-05 -> M-01: calculate_rebase resta dos veces lo quemado en smNFT (totalSupply ya no lo incluye y además se resta smNFTBalance).
- N-06 -> M-04: claim_many no hace la búsqueda del dueño original del AVM que sí hace claim(), y paga a ownerOf.
- N-08 -> M-08: el retorno con nombre `rewardRate` de GaugeCL.notifyRewardAmount sombrea la variable de estado.
- N-09 -> H-01: setRouter exige `_router == address(0)` (condición invertida).
- N-10 -> H-02~: es la misma causa raíz (createGauge de GaugeFactoryCL es público, sin control de acceso), pero el impacto que se propone es bloquear el incentivo, no drenar el reward token de 1e10 por llamada.
- N-12 -> [M-20, M-22~]: getsmNFTPastVotes usa el flag isSMNFT actual y no el histórico (M-20, completo); quorum() ignora el parámetro blockTimestamp y usa smNFTBalance actual (coincide en parte con el desajuste de quorum de M-22, aunque el impacto descrito es otro).

## 2025-07-lido-finance
- L-02 -> L-01: processBadPerformanceProof es todo o nada; una sola llave inválida o ya retirada revierte todo el lote.
