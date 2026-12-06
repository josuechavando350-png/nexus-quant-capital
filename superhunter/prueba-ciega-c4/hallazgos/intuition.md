# Intuition (Code4rena 2026-03) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 (ver hora del archivo)

Propiedades de las curvas (forge fuzz, 20 000 corridas cada una, slope 2e18 / offset 5e17): PASAN
- depositar→redimir y acuñar→redimir nunca devuelven más de lo que se puso
- redimir pocas acciones no revierte
FALLA: previewWithdraw(totalAssets) revierte por underflow (divUp contra square con floor) al querer retirar todo.

Candidatos:
- H/M? AtomWallet: validUntil/validAfter se leen del sufijo de la firma pero NO están firmados (el userOpHash de ERC-4337 no incluye userOp.signature). Cualquiera que vea la UserOperation puede quitar la caducidad (dejar 65 bytes) o reescribirla, y la firma sigue válida. PoC: tests/nexus/AtomWalletWindow.t.sol (pasa).
- L? ProgressiveCurve.previewWithdraw revierte al retirar el total de activos (contraejemplo del fuzz). MultiVault no usa previewWithdraw.
- L/M? TrustSwapAndBridgeRouter: deadline = block.timestamp (sin plazo del usuario); la comisión del puente se cotiza con minTrustOut pero se puentea amountOut.
- TrustBonding: sin hallazgo.
