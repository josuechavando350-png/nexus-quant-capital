# Tercera prueba ciega: concursos posteriores al corte de entrenamiento (junio de 2026)

Fecha: 6 de diciembre de 2026.

## Por qué solo 3 concursos

Son los únicos concursos EVM cerrados después de junio de 2026 con código y resultados públicos:

- Code4rena cerró en mayo de 2026.
- Sherlock reemplazó sus concursos por Audit Engine.
- CodeHawks estaba en mantenimiento.
- HackenProof no publica hallazgos.

| Concurso | Plataforma y fechas | Verdad oficial |
|---|---|---|
| Firelight | Immunefi, 12–25 ago 2026, ~3k líneas | 184 reportes sin deduplicar, agrupados por causa raíz a partir de los títulos (aproximado): 6 H y 3 M únicos |
| Plether | Immunefi, 2–16 nov 2026, ~21k líneas | Reporte final de Immunefi: 63 únicos; 18 Critical y 10 High (28 H) y 11 M |
| Morpho Midnight | Cantina, 29 may–12 jun 2026, en el borde del corte | Reporte de la competencia: 0 High, 0 Medium, 8 Low |

Mismas reglas que en la segunda ronda: un revisor independiente por concurso, sin internet ni respuestas, PoC y abogado del diablo, con la regla de severidad ya corregida. Plether tuvo dos pasadas por ser grande; la cobertura final fue de 47%.

## Resultado

| | Ronda 1 (dev) | Ronda 2 (cerrado, antes del corte) | Ronda 3 (después del corte) |
|---|---|---|---|
| Recall completo | 10% | 20% | **0%** (0 de 48) |
| Con parciales | 14% | 27% | 1% |
| Altas | 0/4 | 8/31 | 0/34 |
| H/M reclamadas falsas | 13 de 18 | 11 de 35 | 0 de 0 |

- **Morpho Midnight:** el sistema dijo "limpio" y acertó.
- **Firelight:** encontró el bug del rescate (`rescueWithdrawFromBlocklisted`), que en Immunefi fue High con unos 72 reportes. Lo reportó como Low porque "requiere una secuencia del admin". Se escaparon el snapshot del segundo exacto de inicio de periodo (unos 70 reportes) y la capacidad calculada con un snapshot viejo (unos 35).
- **Plether:** 0 de 39 en dos pasadas. Los hallazgos oficiales están en la contabilidad entre tranches y LPs, en órdenes fijadas a un precio que se vuelven opciones gratis y en desbordes de shares. Son las piezas más profundas y menos fuzzeadas.

## Lectura honesta

- **La caída de 20% a 0% es el dato más importante de las tres pruebas.** Sugiere que una parte del resultado de la segunda ronda pudo venir de que esos concursos (y sus reportes, publicados antes de junio de 2026) estaban en el entrenamiento del modelo. No se puede separar del todo de otras dos causas: el código posterior al corte es más grande y más nuevo, y en Plether compitieron 310 investigadores con 1,391 reportes.
- **Los bugs de Firelight no eran raros.** Decenas de personas encontraron cada uno. Que el sistema no los viera, en 3 mil líneas, es una falla real del método.
- **La severidad sigue mal calibrada.** Por tercera vez, un bug real que congela fondos por una acción normal del admin quedó como Low.
- **La precisión sí aguantó.** El sistema no reclamó nada falso. Pero callar no es encontrar.

## Qué cambiar antes de volver a medir

- Regla dura de severidad para Immunefi: si una acción normal de un rol deja fondos de usuarios congelados o perdidos, es High. Se prueba con PoC; no se debate.
- Fuzz cargado a las fronteras reales del protocolo: inicio y fin de periodo, época y vencimiento, leídos del código. Hoy el harness no se engancha solo a esas fronteras.
- Invariantes de "snapshot contra estado actual": capacidad ≤ colateral actual después de pagos, y caps que no se reescriben con el mismo timestamp.
- Más tiempo por concurso. Los revisores terminaron en 15–40 minutos, y un concurso real dura dos semanas.
- Siguiente medición: solo con concursos que cierren después de hoy, en Immunefi y Cantina, a medida que vayan saliendo.
