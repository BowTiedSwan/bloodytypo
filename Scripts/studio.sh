#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
studio=${1:-"$PWD/.build/bloodshot"}
if [[ ! -d "$studio" ]]; then
    git clone --depth 1 -b v0.1.1 https://github.com/anomalyco/bloodshot.git "$studio"
    (cd "$studio" && ./scripts/bloodshot setup)
fi
cp Studio/bloodytypo.blood "$studio/src/examples/flagship/bloodytypo.blood"
cd "$studio"
./scripts/bloodshot build bloodytypo
out="$root/Sources/BloodyTypo/Resources"
./target/bloodytypo --still "$out/near.png" --at f30
./target/bloodytypo --still "$out/middle.png" --at f90
./target/bloodytypo --still "$out/far.png" --at f150
cp target/{strike,return,space}.wav target/{near,middle,far}{,-up,-down}.wav "$out/"
