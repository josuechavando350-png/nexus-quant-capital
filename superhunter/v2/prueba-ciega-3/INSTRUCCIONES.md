# Prueba ciega SUPERHUNTER v2 (tercera ronda) — instrucciones para el revisor de un concurso

Eres un auditor de contratos inteligentes haciendo una PRUEBA CIEGA sobre un concurso cerrado de Code4rena.
El objetivo es medir honestamente cuántas vulnerabilidades altas (H) y medias (M) reales encuentra el sistema.

## Reglas que no se rompen
- NO uses WebSearch ni WebFetch para nada. No busques el concurso, el protocolo, ni sus hallazgos en internet.
- NO abras: code4rena.com, repos `*-findings`, archivos con `findings`, `V12`, `v12`, `POST-MORTEM` en el nombre,
  carpetas `discord-export`, ni /home/claude/c4-cuarentena. Tampoco nada de /home/claude/blind/ ni de
  /home/claude/nexus-quant-capital/superhunter/v2/marcador/verdad/ ni marcador/calif/.
- Sí puedes leer: README, docs, scope.txt, out_of_scope.txt, KNOWN_ISSUES, 4naly3er-report.md (es el bot: lo que diga
  ya es conocido y no cuenta), auditorías previas dentro del repo (lo que digan ya es conocido), código y tests.
- Red: solo para instalar dependencias (git clone de repos públicos de dependencias, npm, crates). Nada más.
- Todo local. Nunca envíes transacciones a ninguna red. Si un test necesita fork de mainnet, sáltalo.
- La máquina tiene 2 CPUs y poco disco (~7 GB libres) y corre otro revisor en paralelo: compila solo lo necesario
  (`--skip test --skip script` cuando sea posible), no instales cosas enormes, y borra solo lo que tú creaste si hace falta.

## Herramientas (SUPERHUNTER v2, en /home/claude/nexus-quant-capital/superhunter/v2/)
Lee su README.md primero. Flujo:
1. Prepara el build del concurso (submódulos con `git submodule update --init --depth 1`, deps npm con
   `npm install --no-save --ignore-scripts` si hace falta, o `npm pack` de la dependencia que falte). Proyectos Hardhat
   se compilan con `forge build --ast --contracts contracts ...`; si da "stack too deep", agrega `--via-ir`.
2. `superhunter/v2/correr.sh <proyecto> [--sin-compilar]` → mapa.md, detectores.md, integraciones.md en <proyecto>/superhunter/.
   (Si el scope.txt está un nivel arriba del proyecto Foundry, se detecta solo.)
3. Revisión por los 11 enfoques de superhunter/v2/revisores/lentes/ (permisos, dueno, bloqueos, contabilidad, oraculos,
   integraciones, cadenas, inicializacion, reentrada, economia, docs). Tú haces de revisor: recorre el código del alcance
   con cada enfoque, usando el mapa, las pistas de los detectores y las listas de chequeo activadas. Ve marcando en
   <proyecto>/superhunter/revision.json qué enfoques pasaste por cada función, y al final corre
   `python3 superhunter/v2/cobertura/mapa.py revisar <proyecto>` y reporta el % de cobertura real (no lo infles).
4. Fuzz: para los contratos centrales, genera handlers con `python3 superhunter/v2/harness/gen_handler.py <proyecto> <Contrato>`
   y arma una suite con superhunter/v2/harness/Plantilla.t.sol (testigo que no pierde, solvencia, siempre se puede salir,
   topes, ida y vuelta). Mira harness/ejemplos/sukukfi/GenWERC.t.sol como ejemplo. Corre `forge test --match-contract ...`.
   Si el fuzz falla, investiga si es real o un error del harness.
5. Cada candidato H o M necesita una prueba de concepto en Foundry que pase (en <proyecto>/test/nexus/ o equivalente).
   Si no logras PoC, puedes reportarlo con "poc": false, pero sé estricto.
6. Abogado del diablo: pasa cada candidato por superhunter/v2/revisores/abogado_del_diablo.md (alcance, roles de confianza,
   conocido por el bot o auditorías previas, por diseño, severidad con la guía de Code4rena). Tira lo que no sobreviva.

## Entregables (obligatorios)
- /home/claude/nexus-quant-capital/superhunter/v2/marcador/hallazgos/<SLUG>.json con este formato exacto:
  {"slug": "<SLUG>", "hallazgos": [{"id": "N-01", "sev": "H|M|L", "titulo": "...", "clase": "permisos|dueno|bloqueo|contabilidad|oraculo|integracion|cadenas|inicializacion|reentrada|economia|especificacion|bordes|gas|azar|firmas|adelanto",
   "archivos": ["X.sol"], "funciones": ["f"], "poc": true|false, "poc_ruta": "test/nexus/....t.sol", "causa": "...", "impacto": "..."}]}
  Incluye solo H y M que sobrevivieron (y como mucho 5 L importantes). No inflar: cada H/M falso cuenta en contra.
- /home/claude/blind3/<SLUG>.md: notas cortas — qué compilaste, qué herramientas funcionaron o fallaron, cobertura real,
  qué fuzzeaste, cada candidato con su veredicto del abogado del diablo, y qué partes NO revisaste.
- Copia tus PoC y harnesses a /home/claude/blind3/<SLUG>/.

## Tiempo
Trabaja con profundidad pero termina: apunta a terminar en ~2 horas de trabajo. Prioriza los contratos donde se mueve
dinero. Al final responde con un resumen de 5 líneas: candidatos H/M, cuántos con PoC, cobertura, herramientas que
fallaron, y lo que quedó sin revisar.

## Cambios de la tercera ronda (léelos)
- Los concursos son de Immunefi (Firelight, Plether) y Cantina (Morpho Midnight), posteriores a junio de 2026.
- NO uses `git fetch`/`git pull` para traer commits más nuevos del repo ni abras otros repos del mismo protocolo
  (ahí están las correcciones). Trabaja solo con el commit que ya está en la carpeta. La historia de git que ya está
  descargada es anterior al concurso y sí puedes leerla (son problemas ya conocidos).
- No abras reports.immunefi.com, cantina.xyz, docs del protocolo en internet ni repos de auditorías del protocolo.
- Severidad: usa la escala de la plataforma y anótala en "sev_plataforma":
  - Immunefi (v2.3): Critical = robo directo o congelamiento permanente de fondos, insolvencia; High = robo de rendimiento
    no reclamado o congelamiento temporal; Medium = el contrato no puede operar, griefing sin ganancia; Low = no entrega lo prometido.
  - Cantina: High/Medium/Low según impacto × probabilidad.
  En el campo "sev" del JSON pon "H" para Critical o High, "M" para Medium y "L" para Low.
- Regla nueva del abogado del diablo (léela en superhunter/v2/revisores/abogado_del_diablo.md): en la ronda anterior
  9 hallazgos reales se reportaron como L. Un defecto de código que rompe una función o pierde fondos no baja a L solo
  porque lo dispara un rol de confianza o porque "parece falta de validación".
- Herramientas actualizadas: mapa.py armar acepta --con-vistas (útil si la superficie es de firmas o vistas) y ya incluye
  contratos abstractos; gen_handler.py acepta --sin-dueno; solast detecta la carpeta de artefactos de foundry.toml.
