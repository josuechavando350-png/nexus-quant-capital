# Lista de chequeo: permit

Se activa con: `permit\(|IERC20Permit|Permit2|ISignatureTransfer|IAllowanceTransfer|DOMAIN_SEPARATOR`

- [ ] Front-run de permit: si alguien usa la firma antes, la llamada que la incluye revierte; envolver en try/catch.
- [ ] Permit2: witness, nonces por bitmap, spender correcto, expiración.
- [ ] Tokens sin permit (DAI tiene firma distinta) y fallback silencioso.
