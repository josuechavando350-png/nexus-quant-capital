# SUPERHUNTER v2

Herramientas que salieron de la primera prueba ciega (`../prueba-ciega-c4/`). Cada pieza ataca una causa de lo que se escapó.

## Uso rápido

```bash
superhunter/v2/correr.sh <proyecto>            # compila, mapa, detectores, listas de chequeo
superhunter/v2/correr.sh <proyecto> --seco     # además deja los prompts de los revisores en <proyecto>/superhunter/prompts/
superhunter/v2/correr.sh <proyecto> --revisores openai   # con OPENAI_API_KEY en el entorno
```

Todo queda en `<proyecto>/superhunter/`.

## Piezas

- **`marcador/`**: el marcador.
  - `bench.json` tiene el grupo de desarrollo (10 concursos ya vistos) y el grupo cerrado (10 que no se abren hasta calificar).
  - `score.py calificar dev|cerrado` da recall por severidad, altas encontradas y precisión, con y sin prueba de concepto.
  - El emparejamiento hallazgo ↔ oficial va en `calif/<slug>.json`; `score.py sugerir <slug>` propone candidatos.
- **`solast.py`**: índice del AST de `forge build --ast`. Resuelve herencia y overrides, sigue llamadas internas y punteros `storage`. No depende de Slither.
- **`cobertura/mapa.py`**: lista cada función que cambia estado, con sus guardias, qué escribe y qué llama.
  - `armar` genera el mapa y `revision.json`.
  - `revisar` falla si alguna función no pasó por los 11 enfoques.
- **`detectores/detectores.py`**: seis detectores. `test_detectores.py` los prueba con casos sintéticos (7/7).

  | Detector | Qué busca | Validado en |
  |---|---|---|
  | `fondos_ajenos` | `owner`/`from` que llega a burn o transfer sin relacionarse con `msg.sender` | SukukFi H-01 |
  | `llamada_arbitraria` | destino y datos de una llamada de bajo nivel puestos por el usuario | Megapot H-01 |
  | `retorno_ignorado` | approve, transfer o transferFrom sin revisar el retorno | Garden M-01 |
  | `tabla_entradas` | el mismo efecto alcanzado por caminos con guardias distintas | Brix M-01 |
  | `ajuste_en_vuelo` | un setter del dueño cambia algo que un proceso abierto lee | Megapot M-01, M-06, M-07 y M-08 |
  | `ajuste_trabable` | un setter revierte según un valor que mueven los usuarios | Megapot M-03 |

- **`harness/`**:
  - `NexusBase.sol`: actores estándar (usuarios, dueño, saboteador, atacante y un TESTIGO que nunca actúa), montos con sentido, reloj con sesgo a fronteras, y `sePuede` para reglas de "siempre se puede".
  - `gen_handler.py`: genera el handler desde el ABI.
  - `Plantilla.t.sol`: reglas genéricas.
  - `ejemplos/sukukfi/`: el handler generado más la regla "el testigo no pierde" encontraron SukukFi H-01 solos.
- **`integraciones/`**: 16 listas de chequeo (Chainlink, Pyth, LayerZero, Aave, stETH, ERC-4626, Uniswap, permit, tokens raros, cadenas cruzadas, HyperCore, NFTs, firmas, proxies, azar y try/catch). `activar.py` decide cuáles aplican según el código.
- **`revisores/`**:
  - 11 enfoques independientes.
  - `abogado_del_diablo.md` intenta tumbar cada hallazgo con las reglas del juez.
  - `correr_revisores.py` manda cada enfoque al modelo por separado; sin llave, usa `--seco`.

## Límites honestos

- Los detectores se afinaron con los concursos de desarrollo. Su valor real se mide en el grupo cerrado.
- Los detectores son pistas: hay ruido, sobre todo en `ajuste_en_vuelo` y `ajuste_trabable`.
- `solast.py` asume una sola compilación (ids de nodos únicos). Con varias versiones de solc puede mezclar nodos.
- `correr_revisores.py` no se probó contra una API real en esta sesión: no había llave ni salida de red a esos servicios.
