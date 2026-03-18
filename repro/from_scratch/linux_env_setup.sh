#!/usr/bin/env bash
set -euo pipefail

# L3GS training environment bootstrap (Linux)
# Usage:
#   bash repro/from_scratch/linux_env_setup.sh /absolute/path/to/layered_3d_gaussian_splats

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <repo_root_absolute_path>"
  exit 1
fi

REPO_ROOT="$1"
LAYERED_DIR="${REPO_ROOT}/layered"

if [[ ! -d "${LAYERED_DIR}" ]]; then
  echo "Error: layered directory not found: ${LAYERED_DIR}"
  exit 1
fi

echo "[1/8] Creating conda env lightgaussian39 ..."
conda create -n lightgaussian39 -y python=3.9

echo "[2/8] Activating env ..."
# shellcheck disable=SC1091
set +u
source "$(conda info --base)/etc/profile.d/conda.sh"
conda activate lightgaussian39
set -u

echo "[3/8] Installing core deps (PyTorch 1.12.1 + CUDA 11.6 toolkit) ..."
conda install -y \
  pytorch==1.12.1 torchvision==0.13.1 torchaudio==0.12.1 cudatoolkit=11.6 \
  plyfile=0.8.1 tqdm icecream tensorboard pip=22.3.1 numpy<2 \
  -c pytorch -c conda-forge

echo "[4/8] Installing CUDA toolchain in conda env ..."
conda install -y -c nvidia cuda-nvcc=11.6 cuda-cudart-dev=11.6

echo "[5/8] Installing host compiler toolchain (gcc/g++ 11) ..."
conda install -y -c conda-forge gcc_linux-64=11 gxx_linux-64=11 ninja

# Force extension builds to use env CUDA + gcc/g++ 11
export CUDA_HOME="${CONDA_PREFIX}"
export PATH="${CUDA_HOME}/bin:${PATH}"
export LD_LIBRARY_PATH="${CUDA_HOME}/lib:${CUDA_HOME}/lib64:${LD_LIBRARY_PATH:-}"
export CC="${CONDA_PREFIX}/bin/x86_64-conda-linux-gnu-gcc"
export CXX="${CONDA_PREFIX}/bin/x86_64-conda-linux-gnu-g++"
export CUDAHOSTCXX="${CXX}"

echo "[6/8] Installing CUDA extensions ..."
pushd "${LAYERED_DIR}" >/dev/null
pip install --no-build-isolation ./submodules/compress-diff-gaussian-rasterization
pip install --no-build-isolation ./submodules/simple-knn
popd >/dev/null

echo "[7/8] Smoke test ..."
python -c "import os, torch; import diff_gaussian_rasterization; from simple_knn import _C as simple_knn_cuda; print('torch:', torch.__version__); print('torch cuda:', torch.version.cuda); print('cuda available:', torch.cuda.is_available()); print('gpu:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'N/A'); print('nvcc path:', os.popen('which nvcc').read().strip()); print('diff_gaussian_rasterization:', diff_gaussian_rasterization.__file__); print('simple_knn._C:', simple_knn_cuda.__file__)"

echo "[8/8] Done."
echo "Note: build uses conda nvcc 11.6 + conda gcc/g++ 11."
echo "Next: prepare COLMAP scenes and run repro/from_scratch/train_pipeline_example.sh"
