# Lista de chequeo: layerzero

Se activa con: `ILayerZeroEndpoint|OApp|OFT|lzReceive|lzCompose|_lzSend|SendParam|MessagingFee|OFTComposeMsgCodec`

- [ ] Polvo por sharedDecimals: amountLD se trunca; si minAmountLD == amountLD la operación revierte con montos no divisibles.
- [ ] lzReceive/lzCompose que revierte deja el mensaje atascado; ¿hay forma de reintentar o rescatar?
- [ ] Restricciones (blacklist, roles, pausa) aplicadas en la ruta local pero no en la ruta entre cadenas o vía composer.
- [ ] El destinatario en la otra cadena se fija a msg.sender: falla con billeteras inteligentes y multisigs.
- [ ] Peers y enforcedOptions: gas insuficiente en destino, mensajes ordenados vs no ordenados.
- [ ] Reembolso de fees nativos al refundAddress correcto; quote vs envío real.
