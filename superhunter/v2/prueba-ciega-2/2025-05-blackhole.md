# 2025-05-blackhole: notas de la prueba ciega (SUPERHUNTER v2)

## Build
- Proyecto Hardhat; compilado con `forge build --ast --contracts contracts --skip test --skip script --offline` (solc 0.8.13, optimizer 10). No hizo falta `--via-ir`.
- Agregué `foundry.toml` (src=contracts, test=test/nexus, remappings @openzeppelin/@cryptoalgebra/hardhat/forge-std, `lint_on_build=false`).
- Dependencias: `npm install --no-save --ignore-scripts` de OZ 4.9.6 (contracts y upgradeable) y @cryptoalgebra/integral-{core,periphery,farming,base-plugin} 1.2.1. npm terminó instalando el package.json completo (617 MB), así que lo recorté a solo esas dependencias más `hardhat/console.sol` (18 MB). forge-std se copió desde otra carpeta local (solo `src`).
- Usa `--offline`: sin eso, forge intenta clonar submódulos de `.gitmodules` y falla.

## Herramientas
- `correr.sh --sin-compilar` funcionó: 49 contratos y 488 funciones que cambian estado. Pistas de los detectores: llamada_arbitraria 13, retorno_ignorado 19, tabla_entradas 2, ajuste_en_vuelo 19, ajuste_trabable 60. Casi todas son ruido: setters de dueño, rutas del router y approves de BLACK, que devuelve bool. Ninguna llevó directo a un hallazgo; `tabla_entradas` (reset/poke sin isWhitelistedNFT) sí me hizo mirar poke, pero lo descarté.
- `gen_handler.py VotingEscrow` funcionó (28 acciones). Casi nunca produce entradas válidas (tokenIds y duraciones al azar), así que el invariante de delegación no se rompió con él. Escribí un handler guiado a mano (`HandlerVEGuiado`).
- `mapa.py revisar`: **cobertura 3166/5368 (59%)**. Ojo: en los contratos marcados "completos" los 11 enfoques se hicieron en una lectura combinada, no en 11 pasadas separadas.

## Fuzz (VotingEscrow)
- Suite con el handler generado (`VEInvariantsSuite`): solvencia del VE, el testigo no pierde, conservación de votos delegados. Las tres pasan (48-64 corridas). La falla inicial del testigo era un error del harness: `deposit_for` de terceros sube el monto del testigo; se cambió a `>=`.
- Suite guiada (`VEGuiadoSuite`): la solvencia (`balance(ve) + smNFTBalance >= supply`) y "poder de voto <= bloqueado" pasan. **La conservación de votos delegados FALLA**: crear, delegar, crear, transferir. Coincide con N-04, que el fuzz encontró por su cuenta.

## Candidatos y veredicto del abogado del diablo
- **N-01 H** (AVM: bribes atrapados en el contrato hijo AutoVotingEscrow). Está en alcance y es código propio de Blackhole. No depende de ningún rol de confianza: la PoC usa contratos reales y la ruta prevista (`GaugeManager.claimBribes` permite al dueño original). Atenuante: si el usuario desactiva el AVM antes de reclamar, cobra bien. Aun así, la ruta normal pierde fondos sin forma de recuperarlos. **Se queda (H; podría bajarse a M).**
- **N-02 M** (`status` del governor nunca se escribe, `nudge` sin efecto). Rompe una función central documentada en el README; no hay pérdida directa de fondos. **Se queda M.**
- **N-03 M** (`block.number` usado como timestamp en el umbral de propose). Hay un rodeo del team (`proposalNumerator=0`) y podría venir heredado del fork. **Se queda M (riesgo de que lo bajen a L).**
- **N-04 M** (borrado de delegaciones). La librería es nueva respecto a Thena. Hay PoC y además lo encontró el fuzz. El impacto es de gobernanza (sin robo directo). **Se queda M.**
- **N-05 M** (rebase con smNFT restado dos veces: rebase subestimado y underflow que hace DoS del minter). La PoC llega con un camino orgánico (split + conversión a smNFT). El Minter es actualizable, así que el DoS es recuperable. **Se queda M.**
- **N-06 M** (`claim_many` no maneja locks del AVM). Cualquiera puede hacer el griefing, pero el monto se limita al rebase pendiente al vencer el lock. Puede juzgarse duplicado temático de N-01, aunque la causa y el arreglo están en otro contrato. **Se queda M.**
- **N-07 M** (re-llamar a `depositNativeToken` resetea un genesis vivo). El dueño del token no está entre los roles de confianza del README. Requiere su acción (maliciosa o por error) y los depósitos quedan congelados para siempre. **Se queda M (riesgo de "actor semi-confiable").**
- Descartados o bajados a L: N-08 a N-12, sin PoC. Otros descartados:
  - Votos rancios por poke restringido: viene heredado de Thena y es por diseño.
  - Distribución en lotes con pesos cambiantes: depende de que el keeper se atrase.
  - DoS de la aprobación del genesis con 1 wei donado al pair: se puede hacer skim.
  - `Pair.mint` sin guarda de genesis: requiere tokens nativos.
  - GaugeCL sin validar el pool: depende de la farming custom de Algebra, que no está en el repo.

## No revisado
- APIHelper/* (todo), RouterV2, GlobalRouter, TradeHelper, CustomPoolDeployer, Thenian, CustomToken/Fan, VeArtProxyUpgradeable, WAVAX, PairFees, `governance/L2Governor.sol` (el archivo aparte; el que usa BlackGovernor es Governor.sol).
- Solo pasada ligera en Pair, PairFactory, TokenHandler, PermissionsRegistry y las factories.
- No probé nada contra Algebra real (core/plugin/farming), así que GaugeCL/GaugeFactoryCL quedan sin PoC.
- No hice fuzz de VoterV3/Bribes/GaugeManager.

## PoCs (test/nexus/ del concurso, copiadas aquí)
AVMBribeLoss, GovernorNudge (N-02 y N-03), DelegationWipe, MinterRebaseSmNFT, ClaimManyAVM, GenesisRedeposit; base común en BlackholeBase.sol (despliegue real, sin mocks de lógica). Las 7 pasan.
