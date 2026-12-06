# Cómo llevar SUPERHUNTER lo más cerca posible de encontrarlo todo

Punto de partida: 3 de 29 completos (10%), 5 de 29 contando parciales, 0 de 4 altas.

No se puede prometer 9 de cada 10. Un reporte de Code4rena es la suma de decenas o cientos de auditores más bots. Lo que sí se puede hacer es construir el sistema para que cada fallo se convierta en una mejora medida, y que ninguna mejora se cuente si no pasa una prueba ciega nueva.

## Por qué se escaparon las 24

- **Cambios del dueño a mitad de un proceso, fondos atorados y funciones que se traban (9).** Merkl M-03, SukukFi M-01, Morpheus M-03 y M-04, Megapot M-03, M-04, M-06, M-07 y M-08. Los harnesses solo tenían usuarios normales.
- **Permisos y entradas alternas (4).** SukukFi H-01, Megapot H-01 y M-02, Brix M-01.
- **Integraciones externas (5).** Morpheus M-01 (heartbeat de Chainlink), Brix M-02 (redondeo de LayerZero) y M-03 (dirección distinta entre cadenas), Monetrix M-01 (precompile de HyperCore), Merkl M-02 (try/catch).
- **Bordes, gas, azar y reglas del negocio (6).** Intuition M-02, Megapot H-02, H-03 y M-05, Merkl M-01, SukukFi M-02.

## Las piezas del sistema completo

**El marcador.** Un banco de concursos cerrados, dividido en dos grupos. Uno para mejorar, donde sí se ven las respuestas. Otro que nunca se abre hasta la medición final. Además, concursos posteriores a junio de 2026, de cualquier plataforma que publique reportes, para que no estén en el entrenamiento del modelo. Se mide recall por severidad y precisión. Una mejora que no sube el número en el grupo cerrado no cuenta.

**Mapa de superficie y cobertura obligatoria.** Antes de buscar nada, listar cada archivo del alcance, cada función externa y quién escribe cada variable de estado. Ninguna función se queda sin pasar por cada enfoque, y el reporte final dice qué se revisó y qué no (lección de Megapot).

**Actores estándar en todo harness.**
- Usuario normal.
- Dueño que mueve cualquier ajuste al azar dentro de sus límites, en cualquier momento.
- Saboteador que dona polvo, deposita para topar límites y adelanta transacciones.
- Atacante con fondos grandes.

**Biblioteca de propiedades que se aplican a cualquier protocolo.**
- Solvencia.
- Siempre se puede retirar y cobrar.
- El dueño siempre puede ajustar.
- Ningún token queda sin dueño.
- Los topes nunca se rebasan.
- Un ciclo atómico no deja ganancia.
- Nadie reduce el saldo de otro sin permiso.

**Fuzz cargado a los bordes.** Segundos exactos de cambio de época, montos de 1 wei y máximos, y parámetros al límite con medición de gas.

**Detectores estáticos propios**, además de Slither:
- funciones que queman o mueven fondos de un `owner` sin revisar `msg.sender` o allowance;
- llamadas externas con destino y datos que pone el usuario;
- retornos de `approve`/`transfer` ignorados;
- setters que cambian algo que un proceso en curso lee después;
- tabla de entradas: cada efecto (mint, stake, retiro) y qué revisa cada camino que llega a él.

**Listas de chequeo por integración**, armadas con hallazgos viejos: Chainlink, Pyth, LayerZero/OFT, Aave, stETH, ERC-4626, Uniswap, Permit2, HyperCore, puentes y billeteras inteligentes. Se activan solas según lo que importe el código.

**Varios revisores independientes.** En vez de una pasada, varias en paralelo y sin compartir contexto, una por enfoque: permisos, dueño, bloqueos, contabilidad y redondeo, oráculos, integraciones, cadenas cruzadas, inicialización, reentrada, economía y MEV, y documentación contra código. Así es como Code4rena encuentra tanto: muchos ojos distintos.

**Puerta de prueba.** Nada se reporta como alta o media sin prueba de concepto en Foundry que pase. Después, un "abogado del diablo" intenta tumbarlo con las reglas del juez: fuera de alcance, dueño de confianza, problema ya conocido o reporte del bot. La severidad se pone por impacto y probabilidad, con la guía de Code4rena.

**El humano al final.** Josue revisa y firma. Nada se manda solo.

## Orden de construcción

- El marcador automático: clonar el concurso, correr, comparar contra el reporte.
- Actores estándar y biblioteca de propiedades (ataca 9 de los 24).
- Detectores estáticos propios (4).
- Mapa de superficie y cobertura obligatoria.
- Listas de chequeo por integración (5).
- Revisores en paralelo y abogado del diablo.
- Prueba ciega nueva con 10 concursos distintos que no se hayan visto.

Meta para entrar a Immunefi: recall cerca de 30% o más, al menos una alta, y precisión de 60% o más con prueba de concepto. Es una meta propuesta, no un dato. En un bounty pagan por un solo bug válido con prueba en un programa en vivo; ahí importa más no mandar basura que encontrarlo todo.
