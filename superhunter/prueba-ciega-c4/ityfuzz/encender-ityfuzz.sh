#!/usr/bin/env bash
# Receta probada el 6 dic 2026 para compilar ityfuzz CON soporte de pruebas de Foundry.
# - La versión más nueva (80e3b44, PR #564) trae apagados los cheatcodes: se usa la anterior (35b7f08).
# - z3 del sistema en vez de compilarlo estático (apt install libz3-dev).
# - La lista de solc de binaries.soliditylang.org trae 0.8.31 y 0.8.35 duplicados (pre y final) y rompe
#   svm-rs-builds; se le pasa una lista sin duplicados.
set -euo pipefail
sudo apt-get update && sudo apt-get install -y libz3-dev cmake clang
git clone https://github.com/fuzzland/ityfuzz && cd ityfuzz && git checkout 35b7f08
sed -i 's|^z3 = { version = "0.12.0", features = \["static-link-z3"\] }|z3 = { version = "0.12.0" }|' Cargo.toml
curl -s https://binaries.soliditylang.org/linux-amd64/list.json -o /tmp/svm-list.json
python3 - <<'PY'
import json
d=json.load(open('/tmp/svm-list.json')); rel=d['releases']; seen=set(); out=[]
for b in reversed(d['builds']):
    if b['version'] in seen or (b['version'] in rel and rel[b['version']]!=b['path']): continue
    seen.add(b['version']); out.append(b)
d['builds']=list(reversed(out)); json.dump(d,open('/tmp/svm-list-dedup.json','w'))
PY
SVM_RELEASES_LIST_JSON=/tmp/svm-list-dedup.json cargo build --release
# Uso: dentro del proyecto Foundry
#   ityfuzz evm -m ruta/Archivo.t.sol:Suite -w work_dir -- forge build
