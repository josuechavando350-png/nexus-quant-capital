# Lista de chequeo: nft-callbacks

Se activa con: `ERC721|IERC721|safeTransferFrom|onERC721Received|ERC1155|onERC1155Received|_safeMint`

- [ ] safeMint/safeTransfer llaman al receptor: reentrada antes de actualizar estado.
- [ ] El receptor puede revertir a propósito para bloquear liquidaciones o sorteos.
- [ ] Aprobaciones de operadores (setApprovalForAll) que un contrato del protocolo tiene sobre NFTs de usuarios.
