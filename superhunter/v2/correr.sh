#!/usr/bin/env bash
# SUPERHUNTER v2 de punta a punta sobre un proyecto Foundry (o Hardhat compilable con forge).
#   superhunter/v2/correr.sh <proyecto> [--sin-compilar] [--revisores openai|anthropic] [--seco]
# Todo es local. No toca redes principales ni testnets públicas.
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
P="$(cd "$1" && pwd)"; shift
COMPILAR=1; REV=""; SECO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --sin-compilar) COMPILAR=0 ;;
    --revisores) REV="$2"; shift ;;
    --seco) SECO="--seco" ;;
  esac
  shift
done
if [ "$COMPILAR" = 1 ]; then
  (cd "$P" && (forge build --ast --skip test --skip script >/dev/null 2>&1 || forge build --ast --via-ir --skip test --skip script))
fi
python3 "$AQUI/cobertura/mapa.py" armar "$P" --sin-compilar
python3 "$AQUI/detectores/detectores.py" "$P" --sin-compilar
python3 "$AQUI/integraciones/activar.py" "$P"
if [ -n "$REV" ] || [ -n "$SECO" ]; then
  python3 "$AQUI/revisores/correr_revisores.py" "$P" --proveedor "${REV:-openai}" $SECO
fi
echo "Listo: $P/superhunter/ (mapa.md, detectores.md, integraciones.md, revision.json)"
echo "Siguiente: harness con gen_handler.py + Plantilla.t.sol, PoC por candidato, y mapa.py revisar para la cobertura."
