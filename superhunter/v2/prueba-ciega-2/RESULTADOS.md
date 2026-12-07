# Segunda prueba ciega: SUPERHUNTER v2 en 10 concursos que no se habían visto

Fecha: 6 de diciembre de 2026.

Concursos: Forte, Sequence (oct y nov), Chainlink, GTE Perps y Launchpad, Hybra Finance, Olas, Blackhole, Flare y Lido.

## Método

- Cada concurso lo revisó un agente independiente. Siguió `INSTRUCCIONES.md`: sin internet para hallazgos, sin abrir reportes ni archivos de hallazgos (V12, discord), usando las herramientas de v2, con PoC por candidato y abogado del diablo.
- Los reportes oficiales se abrieron solo cuando los 10 concursos ya tenían sus hallazgos escritos.
- El emparejamiento lo hicieron dos personas por separado:
  - `marcador/calif/`, de quien construyó el sistema.
  - `marcador/calif_juez/`, de un juez independiente que no vio el primero.
- Chainlink no se puede calificar: Code4rena dejó sus hallazgos privados para el sponsor. Quedan 9 concursos con 108 vulnerabilidades altas o medias oficiales (31 de ellas altas).

## Resultado

| | Primera ronda (10 concursos de desarrollo) | Segunda ronda (9 cerrados) |
|---|---|---|
| Recall completo | 10% | 20% (21% con el juez) |
| Recall con parciales | 14% | 27% (29% con el juez) |
| Altas encontradas | 0 de 4 | 8 de 31 (9 con el juez) |
| Precisión H/M reclamadas | 22% | 67% |
| Precisión con PoC | 60% (3/5) | 63% (22/35) |

Recall completo por concurso:

| Concurso | Encontradas |
|---|---|
| Forte | 4 de 6 (4 de 5 altas) |
| Hybra | 4 de 10 (la única alta) |
| Sequence oct | 2 de 6 |
| Blackhole | 5 de 24 |
| GTE | 5 de 35 |
| Olas | 2 de 23 |
| Flare | 0 de 4 |

Sequence nov y Lido no tenían altas ni medias. En los dos el sistema reportó una media, que salió falsa.

## Lo que se aprendió

- **Severidad mal calibrada.** 9 vulnerabilidades H/M reales se encontraron pero se reportaron como L, y el abogado del diablo bajó de más:
  - Blackhole H-01 (setRouter invertido), H-02 (createGauge público), M-08 y M-11
  - Olas H-01 y H-05
  - Hybra M-09
  - GTE H-01 y H-05

  Con la severidad correcta, el recall completo habría sido de alrededor de 29%. La regla ya se corrigió en `revisores/abogado_del_diablo.md`.
- **Lo que sí funcionó:**
  - La revisión completa por enfoques.
  - El fuzz con reglas genéricas: el testigo que no pierde, ida y vuelta y poder total. Por sí solo encontró Sequence H-01, Hybra H-01 (y M-08 en parte), Olas H-02 y Blackhole M-14.
  - Las propiedades diferenciales en Forte.
  - La puerta de PoC.
- **Lo que no funcionó:**
  - Los seis detectores propios no aportaron ningún hallazgo en el grupo cerrado: se habían ajustado al grupo de desarrollo.
  - `gen_handler.py` no sirve con structs, firmas ni ids válidos; casi todos los agentes escribieron su handler a mano.
- **Herramientas corregidas después de la prueba:**
  - Carpeta de artefactos según `foundry.toml`.
  - `revision.json` que se fusiona en lugar de quedarse vacío.
  - Contratos abstractos del alcance y vistas opcionales en el mapa.
  - `--sin-dueno` en el generador.
  - Patrón de HyperCore sin falsos disparos.

## Advertencias

- **No es una comparación limpia.** Los concursos son distintos y el proceso también cambió: un agente dedicado por concurso, con más tiempo, contra una pasada rápida en la primera ronda. La mejora es del proceso completo, no solo de las herramientas.
- **Puede haber contaminación.** Todos los concursos son anteriores a junio de 2026 y pudieron estar en el entrenamiento del modelo.
- **Comparación con el reporte oficial.** Un reporte de Code4rena junta lo que encontraron decenas o cientos de personas. Un solo sistema con 20-30% de recall y 2/3 de precisión todavía queda lejos de "9 de cada 10".
