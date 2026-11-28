#!/usr/bin/env bash
set -euo pipefail
output="${PWD}/dist"
if [[ $# == 2 && $1 == --output-dir ]]; then
    output=$(realpath -m -- "$2")
elif (( $# )); then
    echo 'Aufruf: ./tools/release.sh [--output-dir VERZEICHNIS]' >&2
    exit 2
fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
./tools/check.sh --full
python3 tools/package.py --output-dir "$output"
