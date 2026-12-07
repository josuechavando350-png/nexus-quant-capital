# 2025-10-sequence: notas de la prueba ciega (Sequence, billetera inteligente v3)

## Compilación y herramientas
- forge 1.7.1. `git submodule update --init --depth 1` funcionó. `forge build --ast --skip test --skip script` (via-ir del foundry.toml) tardó unos 19 s y salió bien.
- La suite original casi toda depende del servidor RPC del SDK (PrimitivesRPC), así que no la usé. Las PoC codifican a mano las firmas, payloads y árboles de configuración (test/nexus/NexusSeqBase.sol). Se corren con `FOUNDRY_TEST=test/nexus forge test` para compilar solo lo nuestro.
- correr.sh (--sin-compilar) funcionó:
  - El mapa encontró 12 contratos y 40 funciones que cambian estado.
  - Los detectores no dieron ninguna pista.
  - Listas activadas: firmas, cadenas-cruzadas y nft-callbacks. La de hypercore fue un falso positivo (la disparan "precompile" y "0x08").
- Límite del mapa: solo lista funciones que cambian estado. La superficie real de este concurso es *view* y no aparece: BaseSig.recover, recoverChained y recoverBranch; BaseAuth.signatureValidation e isValidSignature; SessionManager.recoverSapientSignature; SessionSig; PermissionValidator; Recovery.recoverSapientSignatureCompact; Passkeys. Todo eso lo revisé a mano.
- gen_handler.py:
  - Stage1Module salió con 9 acciones, pero todas con bytes vacíos, así que sin firma no sirven.
  - Recovery y SessionManager salieron con 0 acciones (sus funciones usan structs y hay que hacerlas a mano).
  - Le agregué al handler de Stage1Module una acción estructurada de firmas.

## Cobertura
- `mapa.py revisar` da 165/440 (38 %). Solo marqué los enfoques que de verdad apliqué a cada función; los que no aplican quedaron sin marcar. Un primer intento de marcarlo todo fue bloqueado, con razón, y lo corregí.
- Lectura de código: leí completos todos los archivos del alcance, salvo Base64.sol (copia de solady; no lo revisé) y WebAuthn.sol (de este solo verify()).

## Fuzz
- Suite FuzzWalletFirmas.t.sol: el handler generado de Stage1Module más `h_firmaEvictada`. La llave de la config A, ya desalojada por el checkpointer, intenta 16 variantes de codificación: encadenada o no, bit 0x40 arriba o dentro de la parte, y noChainId.
- La regla del testigo es que la billetera no pierde ETH. **La regla falla en pocas llamadas: el fuzz encontró N-01 solo** (semilla 5 = encadenada + checkpointer dentro de la parte).
- Barrido determinista test_barridoVariantes: solo pasan las variantes 5 y 13.
- No hice fuzz de sesiones ni de Recovery; ahí la PoC es manual.

## Candidatos y veredicto del abogado del diablo
- **N-01 (H, la PoC pasa): el checkpointer se salta con firmas encadenadas.** recover solo consulta el snapshot si el byte superior tiene 0x40. En recoverChained, la última parte puede traer su propio checkpointer con `_ignoreCheckpointer = true`.
  - Está en el alcance. No lo cubren las auditorías previas (Consensys, Quantstamp, rotcivegaf).
  - Contradice docs/CHAINED.md y el known issue ("solo son usables las configs no invalidadas por el checkpointer").
  - Requisito: un conjunto de firmantes de una config ya desalojada que llegue al umbral. Ese es justo el modelo de amenaza del checkpointer.
  - Impacto: robo total o toma de la billetera en cadenas no asentadas. **Se queda como H**, aunque un juez podría bajarlo a M por el requisito.
- **N-02 (M, la PoC pasa, 2 pruebas): la firma de cada llamada de sesión no incluye la billetera ni el lote.**
  - Hay reproducción entre billeteras que comparten llave de sesión y se puede truncar el lote adelantándose (tokens robados con un patrón push-then-settle).
  - Rompe el invariante "Domain-Separated Signatures" y la atomicidad.
  - Objeción: depende de llaves de sesión compartidas o de patrones de lote concretos. **Se queda como M.**
  - Junté las dos variantes en un solo hallazgo porque comparten causa raíz (no se firma el payload completo).
- **N-03 (M, la PoC pasa con prueba de control): los límites de sesión se leen para msg.sender (la billetera hija) pero se escriben para la billetera madre** que ejecuta, cuando la hija es firmante sapient anidado (BaseAuth.recoverSapientSignature).
  - El tope acumulado (y el valueLimit) nunca crece.
  - Objeción: requiere una configuración anidada que el README admite pero que quizás el SDK no produce. **Se queda como M, con confianza media-baja.**
- L N-04: behaviorOnError = 3 queda indefinido y se reporta como CallSucceeded.
- L N-05: una parte encadenada anidada evade el orden estricto de checkpoints.
- Descartados:
  - Desbordamiento del peso (ya lo cubre Consensys 6.6).
  - Lecturas fuera de rango en LibBytes y reglas sobre datos dinámicos (Consensys 6.1 y 6.7).
  - Lista negra sin ordenar (rotcivegaf M-01, ya corregida).
  - Proxy y valor (por diseño).
  - Recovery: no encontré forma de saltarse el timelock.
  - Passkeys y P256: correctos según lo leído.
  - 4337: liga userOpHash. Las sesiones rechazan KIND_DIGEST.
  - Attestation sin billetera ni cadena: solo importa si comparten identity signer. Lo dejé fuera del JSON por especulativo.

## Qué NO revisé
- Base64.sol y el interior de WebAuthn.sol más allá de verify().
- El SDK off-chain, Estimator y Simulator (fuera del alcance), y script/.
- El reporte de V12: está prohibido abrirlo. **Advertencia:** según el README, los hallazgos de V12 quedan fuera del alcance, así que no puedo descartar que alguno de N-01, N-02 o N-03 coincida con V12.
- No corrí la suite original (requiere el servidor del SDK).

## Archivos
- PoC y harness: /home/claude/c4/2025-10-sequence/test/nexus/ (copia en /home/claude/blind2/2025-10-sequence/).
- No hice commit ni push.
