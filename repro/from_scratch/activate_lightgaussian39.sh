#!/usr/bin/env bash
set -euo pipefail

# Activate the L3GS env and force CUDA extension builds to use nvcc 11.6
set +u
source "$(conda info --base)/etc/profile.d/conda.sh"
conda activate lightgaussian39
set -u

export CUDA_HOME="${CONDA_PREFIX}"
export PATH="${CUDA_HOME}/bin:${PATH}"
export LD_LIBRARY_PATH="${CUDA_HOME}/lib:${CUDA_HOME}/lib64:${LD_LIBRARY_PATH:-}"
export CC="${CONDA_PREFIX}/bin/x86_64-conda-linux-gnu-gcc"
export CXX="${CONDA_PREFIX}/bin/x86_64-conda-linux-gnu-g++"
export CUDAHOSTCXX="${CXX}"

echo "Activated env: ${CONDA_DEFAULT_ENV}"
echo "CUDA_HOME=${CUDA_HOME}"
echo "CC=${CC}"
echo "CXX=${CXX}"
nvcc --version | sed -n '1,4p'
