#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   ./bench_stream_sweep.sh results.csv
# Optional env vars:
#   NX_LIST="1048576 2097152 ..."
#   NWARM=2 NIT=10
#   OMP_NUM_THREADS=8
#   CUDA_BLOCK=256
#   WITH_CUDA=1

OUT=${1:-stream_results.csv}

NX_LIST=${NX_LIST:-"262144 524288 1048576 2097152 4194304 8388608 16777216 33554432 67108864"}
NWARM=${NWARM:-2}
NIT=${NIT:-10}
CUDA_BLOCK=${CUDA_BLOCK:-256}
WITH_CUDA=${WITH_CUDA:-0}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${SCRIPT_DIR}/../../build/stream"

BIN_BASE="${BUILD_DIR}/stream-base"
BIN_OMP="${BUILD_DIR}/stream-omp-host"
BIN_CUDA="${BUILD_DIR}/stream-cuda"

if [[ ! -x "${BIN_BASE}" || ! -x "${BIN_OMP}" ]]; then
  echo "Missing binaries. Build first from ${SCRIPT_DIR}:" >&2
  echo "  make" >&2
  exit 1
fi

extract_elapsed_ms() {
  awk '/elapsed time:/ {print $3; exit}'
}

extract_bandwidth_gbs() {
  awk '/bandwidth:/ {print $2; exit}'
}

run_and_record() {
  local version=$1
  local nx=$2
  shift 2

  local out
  out="$($@ 2>&1)"

  local elapsed_ms bw
  elapsed_ms=$(echo "${out}" | extract_elapsed_ms)
  bw=$(echo "${out}" | extract_bandwidth_gbs)

  echo "${version},${nx},${NWARM},${NIT},${CUDA_BLOCK},${elapsed_ms},${bw}" >> "${OUT}"
}

echo "version,nx,nwarm,nit,block,elapsed_ms,bandwidth_GBps" > "${OUT}"

for nx in ${NX_LIST}; do
  echo "nx=${nx}"
  run_and_record base "${nx}" "${BIN_BASE}" "${nx}" "${NWARM}" "${NIT}"
  run_and_record omp "${nx}" "${BIN_OMP}" "${nx}" "${NWARM}" "${NIT}"

  if [[ "${WITH_CUDA}" == "1" ]]; then
    if [[ ! -x "${BIN_CUDA}" ]]; then
      echo "CUDA binary not found at ${BIN_CUDA}. Build it with: make cuda" >&2
      exit 1
    fi
    run_and_record cuda "${nx}" "${BIN_CUDA}" "${nx}" "${NWARM}" "${NIT}" "${CUDA_BLOCK}"
  fi

done

echo "Wrote ${OUT}"