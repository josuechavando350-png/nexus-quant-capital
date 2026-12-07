# 2026-08-firelight — notas del revisor (prueba ciega, tercera ronda)

Concurso: Firelight (Immunefi, 12–25 ago 2026). Commit revisado: `42f9ea5` (rama v1_audit_ready), sin fetch/pull.
Alcance en `/home/claude/c5/firelight/scope.txt` (14 rutas: core, oracle, libs, interfaces y los 2 de legacy).

## Qué compilé y cómo
- Deps sin red de npm install: `npm pack` de @openzeppelin/contracts 5.2.0 y contracts-upgradeable 5.4.0 en node_modules;
  `IFlareContractRegistry.sol` de flare-smart-contracts (gitlab, clon temporal borrado); forge-std clonado en lib/.
- `foundry.toml` propio (solc 0.8.28, london, via_ir, src=contracts, test=test/nexus). Sin via-ir da "stack too deep"
  en CoverOrderAllocator. Hay que pasar `--skip "contracts/fasset/**"` (esos archivos piden solc =0.8.23, que no
  está y no son del alcance).
- Para revisar el adaptador FTSO bajé (y borré) flare-smart-contracts-v2 en el commit fijado del package.json:
  `FastUpdater.fetchCurrentFeeds` hace un CALL con valor 0, que sí se permite dentro de STATICCALL. El adaptador funciona.

## Herramientas
- `correr.sh --sin-compilar`: bien. 7 contratos, 114 funciones. Detectores: 9 `ajuste_en_vuelo` (pause, blocklist,
  setActiveIncident) y 10 `ajuste_trabable` (ruido: el reentrancy guard). Ninguno llevó a un hallazgo.
- Listas activadas: chainlink, erc4626, tokens-raros, cadenas-cruzadas (falso positivo por `chainId` en los ids de
  mercado), nft-callbacks, proxies, try-catch (falso positivo por comentarios).
- `gen_handler.py FirelightVault`: generó 25 acciones genéricas; lo cambié por un handler hecho a mano
  (`VaultFuzz.t.sol`) porque el genérico casi no llega a estados útiles (payout con captureTimestamp válido,
  claims de periodos vencidos, avance de tiempo hasta las fronteras de periodo).
- Lo que falló o se negó: no pude abrir los PDF de auditorías previas que están en la historia de git (2025:
  OpenZeppelin y el resumen de la competencia de dic-2025). El clasificador de permisos los bloqueó, así que **no sé
  qué ya era conocido para el vault heredado**. Sí usé los mensajes de commit de `v1_audit_fixes` (M-1, L-1, L-3, L-4,
  I-x), que son conocidos.

## Cobertura real
`mapa.py revisar`: **1089/1254 pares función-enfoque (87 %)**. Las 114 funciones tienen al menos 6 enfoques. Las
funciones propias del alcance pasaron por los 11. Las heredadas de OZ (grantRole/revokeRole/renounceRole,
approve/setApprovalForAll, transferencias ERC721 y las funciones de AccessControlDefaultAdminRules del adaptador)
solo pasaron por permisos, dueño, bloqueos, inicialización, reentrada y docs.
Layout de storage legacy→nuevo comprobado con `forge inspect` (slots 0–13 iguales, 2 mappings nuevos en 14–15 y gap
de 50→48). Las constantes ERC-7201 de los 4 contratos coinciden con la fórmula (`Slots.t.sol`).

## Fuzz
`VaultFuzz.t.sol` es un handler a mano sobre el FirelightVault real detrás de un proxy, con un activo de 6 decimales,
periodos de 1 día, 5 actores y el testigo. Acciones: deposit, mint, redeem, withdraw, claim, transfer, recompensas
(transferencia + checkpoint), payout (captura en el periodo actual o el anterior) y avance de tiempo hacia las
fronteras de periodo. Corrí 200 runs × 120 de profundidad en dos suites: con payout y sin payout.
Invariantes, todos en verde:
- solvencia: saldo ≥ pendingWithdrawAssets;
- la suma de lo reclamable sin cobrar es ≤ pendingWithdrawAssets;
- siempre se puede reclamar un periodo vencido;
- totalAssetsAt(now) == totalAssets();
- el testigo no pierde (solo en la suite sin payout).

A mano también comprobé la aritmética de payout: el reparto proporcional y el ajuste por desborde no pueden
desbordarse, y la suma de los claims de un bucket es ≤ withdrawAssets aun con S > A tras un recorte.
El sistema completo (vault + CoverNFT + CoverOrderAllocator + IncidentManager reales, `SistemaBase.sol`) se probó
de punta a punta: orden → commit → settle → incidente → pago FLB + vault. Los tests del proyecto solo usan mocks del
vault para estas integraciones.

## Candidatos y veredicto del abogado del diablo
- **N-01 Donación de 1 wei al FLB bloquea approveCurrentAssessment** (PoC: FlbDonacion.t.sol, 4 tests, uno de
  control). Está en el alcance y lo dispara cualquiera. Depende de que el custodio del FLB apruebe menos que
  su saldo más las donaciones; el helper `fundFlb` del propio proyecto aprueba exacto, y el FLB sin usar (saldo 0)
  también cae. El comentario del código ya declara la allowance como supuesto de confianza y el custodio lo arregla
  aprobando max. Veredicto: **baja_a_L**. Es borderline M (griefing en Immunefi), pero lo más probable es que
  triage lo cierre como mala configuración.
- **N-02 Cobertura retroactiva dentro del periodo** (PoC: CandidatosL.t.sol). El commit y el settle ocurren después
  de iniciado P, y la pérdida de un hack anterior a la liquidación se paga. El equipo sí evita la retroactividad
  entre periodos ("no hindsight settlement"), no dentro del periodo. Las pérdidas las evalúa el curador (rol de
  confianza). Veredicto: **baja_a_L** (diseño/especificación).
- **N-03 Rescate + desbloqueo atrapa un retiro nuevo** (PoC: CandidatosL.t.sol). Congelamiento permanente, pero
  requiere la secuencia admin bloquear → rescatar un periodo abierto → desbloquear en el mismo periodo. El código es
  idéntico en el vault legacy y probablemente es conocido. Veredicto: **baja_a_L**.
- **N-04 FXRP con comisión de transferencia** (sin PoC). Depende de la gobernanza de Flare y existe igual en el vault
  desplegado. Veredicto: **baja_a_L**.
- Descartados (se caen):
  - Sándwich de recompensas: el retiro diferido de 1 a 2 periodos con exposición elimina la ganancia.
  - Capacidad con un snapshot que no refleja payouts del mismo periodo: el asignador es de confianza y está
    documentado.
  - El tope de payout por llamada no es acumulativo: documentado ("responsibility of the curator").
  - Bajar una concentración a mitad de periodo: documentado.
  - El batch settle se puede trabar con un comprador que revierte en onERC721Received o revoca su allowance:
    griefing de gas trivial, porque se reintenta sin esa orden.
  - initializeV2 público: no tiene impacto.
  - Escapar del payout retirando antes: imposible. Los buckets c+1 y c+2 siguen expuestos y el bucket c no lo
    estaba.
  - Adaptador FTSO bajo STATICCALL: funciona con fee 0.
- Docs (informativos, no reportados):
  - `redeem` dice "next period", pero se puede reclamar en p+2.
  - ICoverOrderAllocator paso 4 dice `vault.totalAssets()`, pero on-chain se usa `totalAssetsAt(currentPeriodStart())`.
  - `coverNFT()` dice "set in constructor".
  - `getEffectiveCapacityConfig()` dice "Current", pero devuelve la de current+1.

**Resultado: 0 H/M que sobrevivan; 4 L (3 con PoC).**

## Lo que NO revisé o revisé poco
- Las auditorías previas en PDF (bloqueadas): no puedo descartar que N-03 y N-04 ya sean conocidos.
- El motor off-chain de matching (TypeScript) y los test vectors JSON: fuera del alcance on-chain.
- La implementación de FAsset (contracts/fasset): solo leí transfer/transferFrom para el tema de la comisión.
- No hice fuzz de CoverOrderAllocator ni de IncidentManager, que son casi todo funciones de rol. Los cubrí con
  revisión manual y los tests de integración.
- No corrí la suite hardhat del proyecto.
