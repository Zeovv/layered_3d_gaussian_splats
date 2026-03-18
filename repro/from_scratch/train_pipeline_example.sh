#!/usr/bin/env bash
set -euo pipefail

# L3GS full training pipeline (Linux) - example template
# Edit variables in "USER CONFIG" before running.

############################################
# USER CONFIG
############################################
REPO_ROOT="/mnt/d/Sustech/科研/3DGS/layered_3d_gaussian_splats"
SCENE_NAME="playroom"
SOURCE_PATH="/mnt/d/Sustech/科研/3DGS/layered_3d_gaussian_splats/db/${SCENE_NAME}"      # must contain images + sparse/0
OUTPUT_ROOT="/mnt/d/Sustech/科研/3DGS/layered_3d_gaussian_splats/output/l3gs_output/${SCENE_NAME}"
PORT_BASE=6100
GPU_ID=0

# Keep aligned with repo scripts and paper-style settings
PRUNE_TYPE="v_important_score"
V_POW="0.1"

# Optional: set to 1 if you only have raw images under <SOURCE_PATH>/input
RUN_CONVERT=0
############################################

LAYERED_DIR="${REPO_ROOT}/layered"
mkdir -p "${OUTPUT_ROOT}"/{logs,baseline,progressive,exports}

# shellcheck disable=SC1091
set +u
source "$(conda info --base)/etc/profile.d/conda.sh"
conda activate lightgaussian39
set -u

cd "${LAYERED_DIR}"

if [[ "${RUN_CONVERT}" == "1" ]]; then
  echo "[Step 0] COLMAP convert ..."
  python convert.py -s "${SOURCE_PATH}"
fi

echo "[Step 0.1] Dataset layout check ..."
python "${REPO_ROOT}/repro/from_scratch/check_colmap_layout.py" --scene "${SOURCE_PATH}"

echo "[Step 1] Base training (train_densify_prune.py) ..."
CUDA_VISIBLE_DEVICES="${GPU_ID}" python train_densify_prune.py \
  -s "${SOURCE_PATH}" \
  -m "${OUTPUT_ROOT}/base_train" \
  --prune_percent 0.6 \
  --prune_decay 0.6 \
  --prune_iterations 20000 \
  --v_pow "${V_POW}" \
  --eval \
  --port "${PORT_BASE}" \
  > "${OUTPUT_ROOT}/logs/step1_base_train.log" 2>&1

BASE_PLY="${OUTPUT_ROOT}/base_train/point_cloud/iteration_30000/point_cloud.ply"
if [[ ! -f "${BASE_PLY}" ]]; then
  echo "Error: base ply missing: ${BASE_PLY}"
  exit 1
fi

echo "[Step 2] Build 180k reference (prune_finetune_fixnum.py) ..."
CUDA_VISIBLE_DEVICES="${GPU_ID}" python prune_finetune_fixnum.py \
  -s "${SOURCE_PATH}" \
  -m "${OUTPUT_ROOT}/baseline/${SCENE_NAME}_180000" \
  --eval \
  --port "$((PORT_BASE+1))" \
  --start_pointcloud "${BASE_PLY}" \
  --iteration 5000 \
  --prune_iterations 2 \
  --target_num 180000 \
  --prune_type "${PRUNE_TYPE}" \
  --prune_decay 1 \
  --position_lr_init 0.000005 \
  --position_lr_max_steps 5000 \
  --v_pow "${V_POW}" \
  > "${OUTPUT_ROOT}/logs/step2_180k.log" 2>&1

REF_180K_PLY="${OUTPUT_ROOT}/baseline/${SCENE_NAME}_180000/point_cloud/iteration_5000/point_cloud.ply"
if [[ ! -f "${REF_180K_PLY}" ]]; then
  echo "Error: 180k ply missing: ${REF_180K_PLY}"
  exit 1
fi

echo "[Step 3] Produce 45k/90k/135k with save_sort ..."
for TARGET in 45000 90000 135000; do
  CUDA_VISIBLE_DEVICES="${GPU_ID}" python prune_finetune_save_sort.py \
    -s "${SOURCE_PATH}" \
    -m "${OUTPUT_ROOT}/baseline/${SCENE_NAME}_${TARGET}_${PRUNE_TYPE}_sort_from180" \
    --eval \
    --port "$((PORT_BASE+2+TARGET/45000))" \
    --start_pointcloud "${REF_180K_PLY}" \
    --iteration 2 \
    --test_iterations 2 \
    --save_iterations 2 \
    --prune_iterations 2 \
    --target_num "${TARGET}" \
    --prune_type "${PRUNE_TYPE}" \
    --prune_decay 1 \
    --position_lr_init 0.000005 \
    --position_lr_max_steps 5000 \
    --v_pow "${V_POW}" \
    > "${OUTPUT_ROOT}/logs/step3_${TARGET}.log" 2>&1
done

echo "[Step 4] Progressive chain 45k->90k->135k->180k (optional but paper-style) ..."
# You need a full sorted ply from sorting_single stage in official scripts.
# If you already have it, set SORT_ALL_PLY accordingly and uncomment below.
#
# SORT_ALL_PLY="${OUTPUT_ROOT}/baseline/sort/${SCENE_NAME}_${PRUNE_TYPE}_ply_sort_all_from180k/point_cloud/iteration_3/point_cloud.ply"
# PLY_45K="${OUTPUT_ROOT}/baseline/${SCENE_NAME}_45000/point_cloud/iteration_5000/point_cloud.ply"
# CUDA_VISIBLE_DEVICES="${GPU_ID}" python prune_finetune_sorting_progressive.py \
#   -s "${SOURCE_PATH}" \
#   -m "${OUTPUT_ROOT}/progressive/${SCENE_NAME}_45000_90000_${PRUNE_TYPE}_sort_progressive_from180k" \
#   --eval --port "$((PORT_BASE+10))" \
#   --start_pointcloud_sort "${SORT_ALL_PLY}" \
#   --load_pointcloud_sort "${PLY_45K}" \
#   --iteration 5000 --prune_iterations 2 \
#   --target_num_save 45000 --target_num_train 90000 \
#   --prune_type "${PRUNE_TYPE}" --prune_decay 1 --v_pow "${V_POW}"

echo "[Step 5] Export standard layer combinations from 180k sorted/reference ply ..."
python "${REPO_ROOT}/repro/export_layer_combos.py" \
  --input_ply "${REF_180K_PLY}" \
  --output_dir "${OUTPUT_ROOT}/exports" \
  --boundaries "45000,90000,135000,180000" \
  --prefix "${SCENE_NAME}"

echo "Done. Exported files:"
ls -1 "${OUTPUT_ROOT}/exports"
