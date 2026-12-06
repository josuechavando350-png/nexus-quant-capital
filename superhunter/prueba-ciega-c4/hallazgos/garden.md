# Garden (Code4rena 2025-11) — hallazgos ANTES de abrir el reporte (solo la parte EVM)
Escrito: 2026-12-06 ~16:05 hora CDMX

Candidatos:
- M/H? UniqueDepositAddress.initialize usa IERC20.approve (espera bool). Con un token tipo USDT la creación del UDA revierte completa y el dinero ya depositado en la dirección predicha queda en una dirección sin código: nadie lo puede recuperar. PoC: evm/test/nexus/UdaUsdt.t.sol (pasa).
- M? NativeHTLC / ArbNativeHTLC pagan con .transfer (2 300 de gas) en redeem, refund e instantRefund; si redeemer o initiator es una wallet de contrato, el pago revierte y los fondos quedan bloqueados. UDA.recover() nativo igual.
- M? HTLCRegistry no fija implNativeUDA en el constructor; mientras sea 0, getNativeAddress/createNativeSwapAddress apuntan a un clon de address(0): el nativo depositado ahí queda atrapado (initialize no hace nada).
- L? HTLC.initialise() sin control de acceso (se puede ganar la inicialización).
- L? createERC20SwapAddress no aplica safeParams (lo detiene el HTLC después).
Solana, Starknet y Sui: no revisados (la cadena es solo para Solidity).
