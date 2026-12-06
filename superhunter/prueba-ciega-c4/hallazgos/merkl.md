# Merkl (Code4rena 2025-11) — hallazgos ANTES de abrir el reporte
Escrito: 2026-12-06 15:31 hora CDMX

Capa estática (Slither): nada relevante (división antes de multiplicación intencional en _revokeTree; reentradas en funciones con nonReentrant).

Invariantes (forge, 32 000 llamadas): PASAN
- nadie gasta el depósito previo de otro sin permiso
- solvencia: el contrato tiene al menos lo que debe a los creadores
ityfuzz: no arrancó (setUp revierte con ZeroAddress dentro de ityfuzz; el Fixture del proyecto no es compatible). Falso positivo descartado.

Candidatos:
- M? Front-running / griefing en createCampaign: cualquiera puede poner a otro como `creator` y el campaignId no incluye `amount`; el atacante crea antes la campaña con monto mínimo y la de la víctima revierte (CampaignAlreadyExists). PoC: test/nexus/FrontRun.t.sol (pasa).
- M? (sin PoC) En Distributor._claim, operadores, main operators o un contrato llamado por el usuario (tx.origin) pueden reclamar por el usuario y mandar `data` arbitraria al contrato receptor que el usuario configuró (onClaim).
