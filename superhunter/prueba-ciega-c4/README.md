# Prueba ciega SUPERHUNTER contra 10 concursos de Code4rena

Fecha: 6 de diciembre de 2026.

Objetivo: medir cuántos bugs reales encuentra la cadena completa de SUPERHUNTER en concursos ya cerrados, sin ver la respuesta. La cadena es capa estática, invariantes con el fuzzer de Forge o ityfuzz, y reproducción con prueba de concepto en Foundry.

Regla: los hallazgos de cada concurso se escribieron antes de abrir su reporte oficial (`hallazgos/`). Después se calificaron contra code4rena.com/reports (`RESULTADOS.md`).

Concursos: Merkl, SukukFi, Upside, Intuition, Morpheus, Garden, Monetrix, Brix Money, Megapot y Covenant.

## Resultado en corto

- 29 vulnerabilidades altas o medias en los reportes oficiales.
- 3 aciertos completos, los tres con prueba de concepto funcionando: SukukFi M-03, Intuition M-01 y Garden M-01.
- 2 aciertos parciales: Morpheus M-02 y Megapot M-01.
- 0 de 4 altas.
- Upside y Covenant no tenían altas ni medias, y el fuzz dijo "limpio" en los dos.
- Precisión: con prueba de concepto, 3 de 5 válidos; sin prueba, 2 parciales de 13.

Advertencia: los concursos son anteriores a junio de 2026 y pudieron estar en los datos de entrenamiento del modelo. La cobertura no fue pareja: Megapot quedó sin revisar el BridgeManager ni el settlement, Morpheus y Brix no tienen harness, y de Garden solo se cubrió EVM.

## Qué hay aquí

- `hallazgos/`: lo que se anotó por concurso antes de ver el reporte.
- `RESULTADOS.md`: la calificación.
- `harnesses/`: pruebas de Foundry (invariantes y pruebas de concepto) por concurso. Van dentro del repo del concurso, en `test/nexus/` (en Intuition, `tests/nexus/`).
- `ityfuzz/encender-ityfuzz.sh`: receta probada para compilar ityfuzz con soporte de cheatcodes (commit 35b7f08), más los logs de la corrida en Canto 2024-01.
- `PLAN_SIGUIENTE.md`: cómo subir la detección y cómo medirlo sin hacer trampa.

## Notas para reproducir

- Merkl: quitar las dependencias git de package.json y clonar forge-std v1.9.4 con git.
- SukukFi: el harness despliega con owner = address(this), porque un prank no aplica a CREATE en ityfuzz.
- Upside: usar el `foundry.toml` incluido; el stub de staking necesita `setFeeDestinationAddress`.
- Intuition: `git submodule update --init --depth 1`, y correr con `FOUNDRY_TEST=tests/nexus FOUNDRY_SCRIPT=tests/nexus FOUNDRY_OPTIMIZER=false`.
- Garden: bajar `optimizer_runs` a 1000000 en `evm/foundry.toml`.
- Monetrix: correr con `FOUNDRY_TEST=test/nexus`; la prueba hereda de `C4Submission`.
- Covenant: `git submodule update --init --depth 1`.
- ityfuzz: `ityfuzz evm -m ruta/Archivo.t.sol:Suite -w work -- forge build`. Si el log dice "setUp() failed", toda violación reportada es falsa.

Todo se corrió en local. No se tocó ninguna red principal ni testnet pública.
