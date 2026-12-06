# Brix Money / iTRY (Code4rena 2025-11) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 ~16:20 hora CDMX

Sin arnés de fuzzing (LayerZero + composer crosschain; no cabía en el tiempo). Revisión manual contra las reglas del README.

Candidatos (sin PoC):
- M? iTry y iTryTokenOFT en WHITELIST_ENABLED: el minter puede acuñar a direcciones NO whitelisted y quemar de direcciones NO whitelisted (solo revisa blacklist). El README dice que en ese estado solo los whitelisted pueden recibir y quemar.
- M? StakediTryCrosschain: los cooldowns iniciados por el composer para un `redeemer` comparten el mapping `cooldowns` con los usuarios locales; un unstake crosschain para la dirección X retira también el cooldown local de X (y la misma dirección en otra cadena no siempre es del mismo dueño).
- L? StakediTryFastRedeem._redeemWithFee: feeShares se redondea hacia arriba y netAssets se calcula a la tasa vieja; redondeo a favor del usuario por 1 wei.
- iTryIssuer (acuñación sin respaldo): revisado mint/redeem/yield; la contabilidad de custodia y emisión cuadra, sin hallazgo.
