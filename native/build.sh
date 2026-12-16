#!/bin/sh
set -eu
cd "$(dirname "$0")"
python -m ziglang cc -target wasm32-freestanding -O3 -fwrapv -mbulk-memory -nostdlib \
  -Wl,--no-entry -Wl,--export=init,--export=parameters,--export=lmr,--export=perft,--export=start,--export=put,--export=play,--export=staticEval,--export=think -Wl,-z,stack-size=2097152 -Wl,--strip-all gato4.c -o ../src/gato4.wasm
