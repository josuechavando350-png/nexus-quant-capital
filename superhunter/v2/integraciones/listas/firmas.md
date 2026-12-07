# Lista de chequeo: firmas

Se activa con: `ecrecover|ECDSA|EIP712|_hashTypedDataV4|SignatureChecker|isValidSignature|validUntil|validAfter|nonce`

- [ ] Todo lo que cambia el efecto debe ir dentro del hash firmado (ventanas de validez, destinatario, cadena, contrato).
- [ ] Nonces y reproducción; firmas maleables; ecrecover que devuelve 0.
- [ ] isValidSignature (EIP-1271) de contratos que cambian de dueño.
- [ ] Deadlines faltantes o iguales a block.timestamp.
