# SukukFi (Code4rena 2025-11) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 15:40 hora CDMX

Capa estática: no aportó (Slither no compila con el forge nuevo; no se insistió por tiempo).
Invariantes (capa de inversión, ERC7575VaultUpgradeable + ShareTokenUpgradeable):
- totales = suma por usuario y la bóveda custodia las acciones que debe: PASA (forge 3 840 llamadas).
- reservas respaldadas: FALLA (forge y ityfuzz, por separado) cuando el investment manager invierte y luego cumple redenciones.

Candidatos:
- H? Inflación del precio por acción y sobre-promesa de activos: si lo reservado para redenciones supera el saldo líquido (activos invertidos), totalAssets() se queda en 0 en vez de restar el faltante; las acciones reservadas salen del supply circulante pero su valor sigue contado en lo invertido. Resultado: el siguiente que redime cobra de más con dinero reservado para otro. PoC: test/nexus/PriceInflation.t.sol — con 2 000 activos en el sistema se prometen 1 000 a A y ~2 000 a B.
- M? WERC7575ShareToken.batchTransfers / rBatchTransfers acreditan a los acreedores sin revisar KYC (rompe la regla #5 del README). Solo lo llama el validator.
- L? redeem(): si claimableRedeemAssets es 0 (por redondeo), borra las acciones reclamables sin quemarlas.
