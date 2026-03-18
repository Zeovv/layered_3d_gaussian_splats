# L3GS 零起训练到分层渲染

本流程严格基于当前仓库代码路径，目标是从原始数据到 45k/90k/135k/180k 四档分层渲染。

## A. 平台与版本（固定矩阵）

### 训练平台（推荐）

- 系统：Linux（Ubuntu 20.04/22.04）
- GPU：NVIDIA CUDA 可用
- Python：3.9
- PyTorch：1.12.1
- CUDA Toolkit：11.6（conda）

依据：

- `layered/environment.yml`
- `layered/scripts/setup.sh`

### 渲染平台（推荐）

- 系统：Windows 10/11
- 工具：`GaussianSplattingVRViewer.exe`（release 预编译）

## B. 第 0 步：环境安装（Linux）

```bash
bash repro/from_scratch/linux_env_setup.sh /absolute/path/to/layered_3d_gaussian_splats
```

如果最后看到 `cuda available: True`，说明训练环境就绪。

后续新终端只需要：

```bash
source repro/from_scratch/activate_lightgaussian39.sh
```

> CUDA 版本说明（重要）  
> 驱动显示 `CUDA 13.1` 不影响本项目运行；本项目编译扩展时需要 `nvcc 11.6`。  
> 当前脚本会在 conda 环境内安装并使用 `cuda-nvcc=11.6` + `gcc/g++ 11`，避免误用系统 `nvcc 12.x` / `gcc 13`。
>
> 每次新开终端建议执行：`source repro/from_scratch/activate_lightgaussian39.sh`  
> （注意是 `source`，不是 `bash`，否则激活只在子 shell 内生效）

## C. 第 1 步：准备数据（Mip-NeRF360 / Tanks&Temples）

每个场景目录需要满足：

```text
<scene_root>/
  images/
  sparse/0/
    cameras.bin|txt
    images.bin|txt
    points3D.bin|txt|ply
```

如果是直接下载数据集的可以直接进行校验步，如果现在只有原始图片（在 `input/`），先运行：

```bash
cd layered
python convert.py -s <scene_root>
```

然后校验：

```bash
python repro/from_scratch/check_colmap_layout.py --scene <scene_root>
```

## D. 第 2 步：一键训练模板（Linux）

直接编辑：

- `repro/from_scratch/train_pipeline_example.sh`

至少改这几个变量：

- `REPO_ROOT`
- `SCENE_NAME`
- `SOURCE_PATH`
- `OUTPUT_ROOT`
- `GPU_ID`

然后执行：

```bash
bash repro/from_scratch/train_pipeline_example.sh
```

该模板会按顺序执行：

1. 数据结构检查
2. `train_densify_prune.py` 初始训练
3. `prune_finetune_fixnum.py` 产出 180k
4. `prune_finetune_save_sort.py` 产出 45k/90k/135k
5. `repro/export_layer_combos.py` 导出标准组合文件

## E. 输出目录与关键产物

模板默认产物在：

```text
<OUTPUT_ROOT>/
  logs/
  base_train/
  baseline/
    <scene>_180000/...
    <scene>_45000_v_important_score_sort_from180/...
    <scene>_90000_v_important_score_sort_from180/...
    <scene>_135000_v_important_score_sort_from180/...
  exports/
    <scene>_base_45000.ply
    <scene>_base_plus_enh1_90000.ply
    <scene>_base_plus_enh1_plus_enh2_135000.ply
    <scene>_base_plus_enh1_plus_enh2_plus_enh3_180000.ply
```

## F. 第 3 步：Windows Viewer 四档对比

参考：

- `repro/from_scratch/windows_viewer_quickstart.md`

一键轮播：

```powershell
powershell -ExecutionPolicy Bypass -File .\repro\preview_layers_in_viewer.ps1 `
  -ViewerExeDir "D:\Apps\GaussianSplattingVRViewer" `
  -LayeredExportsDir "D:\l3gs_output\bicycle\exports" `
  -ScenePrefix "bicycle"
```

## G. Progressive（论文式链路）说明

如果你要严格跑 45k->90k->135k->180k 的 progressive 训练链，请在：

- `repro/from_scratch/train_pipeline_example.sh`

中按注释补充 `SORT_ALL_PLY`，并取消 `prune_finetune_sorting_progressive.py` 段落注释。

脚本参考：

- `layered/scripts/final/train/run_prune_pt_finetune_scene1_save_sort_progressive_debug.sh`

## H. 常见错误排查

1. `Could not recognize scene type!`

- 说明 `<scene_root>` 里缺少 `sparse` 或 `transforms_train.json`。

1. CUDA 扩展 import 失败

- 重新执行 `linux_env_setup.sh`，确认 nvcc 与编译工具链可用。

1. `point_cloud.ply` 不存在

- 检查上一阶段输出目录和 `iteration` 是否一致。

1. Viewer 不显示目标模型

- 目标文件必须叫 `point_cloud.ply`，且与 exe 同目录。

