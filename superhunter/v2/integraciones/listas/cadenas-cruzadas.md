# Lista de chequeo: cadenas-cruzadas

Se activa con: `bridge|Bridge|crossChain|CrossChain|chainId|block\.chainid|relay|Relay|messenger|Messenger|CCIP|IRouterClient`

- [ ] La misma dirección no es el mismo dueño en otra cadena (billeteras inteligentes, multisigs).
- [ ] Aliasing de direcciones L1→L2 en mensajes de rollups.
- [ ] Mensajes que fallan en destino: ¿se pierden los fondos o se pueden reintentar/reembolsar?
- [ ] Reproducción de mensajes entre cadenas o tras un fork (chainId en la firma).
- [ ] Llamadas arbitrarias del relayer o de datos de puente con fondos del contrato.
