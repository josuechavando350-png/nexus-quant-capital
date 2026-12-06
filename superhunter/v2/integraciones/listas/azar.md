# Lista de chequeo: azar

Se activa con: `VRF|requestRandomWords|fulfillRandomWords|IEntropy|entropy|randomness|prevrandao|blockhash`

- [ ] prevrandao/blockhash/timestamp como azar: manipulables o predecibles.
- [ ] Varias salidas derivadas de la misma semilla que no son independientes (p. ej. bola bonus dentro de las normales).
- [ ] Cambiar el proveedor de azar con solicitudes pendientes; callback que revierte o se queda sin gas.
- [ ] Quién puede pedir azar y cuándo: ¿se puede elegir el momento o reintentar hasta ganar?
