# Lista de chequeo: try-catch

Se activa con: `try |catch`

- [ ] Errores al decodificar el retorno dentro de try NO los atrapa el catch: revierte todo el lote.
- [ ] catch vacío que se traga fallas reales (fondos no entregados que se marcan como entregados).
- [ ] Gas insuficiente a propósito para forzar el catch (63/64).
