# L3GS 复现与分层渲染手册（中文）

本手册对应你的目标：从训练好的 L3GS 场景中，导出并查看特定层级组合（例如 `base-only`、`base+enh1`）的 `.ply` 文件，并完成渲染验证。

约束：**不修改仓库原始源码**，仅使用现有脚本与独立复现工具。

---

## 1. 结论先看

- 当前仓库内**没有自带**可直接使用的 `.ply`/`.npz` 训练产物（代码仓本体仅含源码）。
- Viewer 侧按 `point_cloud.ply` 文件加载，运行时没有 layer 开关；要看不同层级，做法是准备不同的 `.ply` 并切换加载。
- L3GS 分层在实现上本质是“重要性排序后的前 N 个 splats”，典型阈值来自脚本：
  - `45000`（base）
  - `90000`（base+enh1）
  - `135000`（base+enh1+enh2）
  - `180000`（base+enh1+enh2+enh3）

参考代码：
- `layered/gaussian_renderer/__init__.py` 中 `render_control_num(index, ...)`
- `layered/scene/gaussian_model.py` 中 `sort_gaussians(...)`
- `layered/scripts/final/train/run_prune_pt_finetune_scene1_save_sort_progressive_debug.sh`

---

## 2. 模型来源盘点（优先快速验证）

### 2.1 L3GS 仓库本体
- 根 README 提到“下载预训练模型”，但未在仓库内提供直接下载链接与产物文件。
- GitHub 页面（L3GS 仓库）可以确认代码结构，但不能直接得到分层模型文件。  
  链接：<https://github.com/mavens-lab/layered_3d_gaussian_splats?tab=readme-ov-file>

### 2.2 Viewer 可用预训练（用于先跑通查看链路）
- Viewer README 推荐使用 Inria 预训练 `point_cloud.ply` 测试加载流程。  
  链接：<https://github.com/clarte53/GaussianSplattingVRViewerUnity/releases>  
  链接：<https://repo-sam.inria.fr/fungraph/3d-gaussian-splatting/datasets/pretrained/models.zip>

### 2.3 LightGaussian 示例（可辅助验证压缩链路）
- `layered/README copy.md` 给了示例下载（room 场景，含 `point_cloud.ply`、`imp_score.npz`）。  
  链接：<https://drive.google.com/drive/folders/1yJeVLQUjYR4cnROOCYuL3o4bXi9atrYH?usp=sharing>

---

## 3. 层级阈值与命名规范（固定清单）

建议统一使用下列组合命名：

- `base` -> 前 `45000`
- `base_plus_enh1` -> 前 `90000`
- `base_plus_enh1_plus_enh2` -> 前 `135000`
- `base_plus_enh1_plus_enh2_plus_enh3` -> 前 `180000`

目录建议：

```text
models/<scene>/
  source/point_cloud_sorted.ply
  layered_exports/
    <scene>_base_45000.ply
    <scene>_base_plus_enh1_90000.ply
    <scene>_base_plus_enh1_plus_enh2_135000.ply
    <scene>_base_plus_enh1_plus_enh2_plus_enh3_180000.ply
```

---

## 4. 快速闭环：导出分层组合并验证渲染（不训练）

### 4.1 导出特定层级组合 `.ply`

已提供独立工具：`repro/export_layer_combos.py`

依赖：

```powershell
pip install plyfile
```

执行（Windows PowerShell 示例）：

```powershell
python .\repro\export_layer_combos.py `
  --input_ply "D:\YOUR_PATH\point_cloud_sorted.ply" `
  --output_dir "D:\YOUR_PATH\layered_exports" `
  --boundaries "45000,90000,135000,180000" `
  --prefix "bicycle"
```

如果你只有单个高质量模型（例如 180k），这条命令会直接导出：
- `bicycle_base_45000.ply`
- `bicycle_base_plus_enh1_90000.ply`
- `bicycle_base_plus_enh1_plus_enh2_135000.ply`
- `bicycle_base_plus_enh1_plus_enh2_plus_enh3_180000.ply`

### 4.2 Viewer 渲染验证（最直接）

1) 下载/准备 `GaussianSplattingVRViewer.exe`（或你本地已编译版本）  
2) 复制某个导出文件到 exe 同目录并重命名为 `point_cloud.ply`  
3) 运行 `GaussianSplattingVRViewer.exe`  
4) 依次替换为 45k/90k/135k/180k 文件观察质量变化

PowerShell 示例：

```powershell
Copy-Item "D:\YOUR_PATH\layered_exports\bicycle_base_45000.ply" `
  "D:\YOUR_VIEWER_PATH\point_cloud.ply" -Force

& "D:\YOUR_VIEWER_PATH\GaussianSplattingVRViewer.exe"
```

> 注：Viewer 本身不提供 layer 复选框；切换层级组合就是切换加载的 `point_cloud.ply` 文件。

也可以使用一键预览脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\repro\preview_layers_in_viewer.ps1 `
  -ViewerExeDir "D:\YOUR_VIEWER_PATH" `
  -LayeredExportsDir "D:\YOUR_PATH\layered_exports" `
  -ScenePrefix "bicycle"
```

### 4.3 Python 渲染验证（可选）

如果你已有可运行的 `layered` 训练环境（CUDA + PyTorch + 子模块编译完成），可用渲染脚本做离线图像对比。常见调用参考：

- `layered/scripts/final/reder/render.sh`
- `layered/render_loadpath_sorting.py`
- `layered/render_loadpath_concat.py`

---

## 5. 无预训练时的完整训练备选流程（Linux 主推荐）

> 训练侧脚本硬编码了大量 Linux 路径，且依赖 CUDA 编译与多阶段产物衔接。建议训练放在 Linux GPU 环境；Windows 更适合 viewer 展示与交互。

### 阶段 A：得到初始 3DGS/对象分割产物
- 如需 object-aware 流程，先按 README 提示跑 Gaussian Grouping。
- 至少要有可用 `point_cloud.ply` 作为后续 prune/sort 输入。

### 阶段 B：按目标 splat 数生成基础层规模
- 参考脚本：`layered/scripts/run_prune_pt_finetune_scene1_save_sort.sh`
- 典型输出名：`<scene>_<target_num>_v_important_score_sort_from180/.../point_cloud.ply`

### 阶段 C：progressive 生成增强层链路
- 参考脚本：`layered/scripts/final/train/run_prune_pt_finetune_scene1_save_sort_progressive_debug.sh`
- 关键参数映射：
  - `target_num_save=45000`, `target_num_train=90000`
  - `target_num_save=90000`, `target_num_train=135000`
  - `target_num_save=135000`, `target_num_train=180000`

### 阶段 D：导出组合文件并验证
- 用 `repro/export_layer_combos.py` 导出固定组合
- 在 Viewer 中逐个加载验证

---

## 6. 你可直接照抄的执行清单

### 6.1 快速路径（建议先做）

1. 准备一个高质量排序后的 `point_cloud.ply`（90k/135k/180k 均可）  
2. 运行：
   - `python repro/export_layer_combos.py --input_ply ... --output_dir ... --boundaries 45000,90000,135000,180000 --prefix <scene>`
3. 把导出的 `.ply` 逐个复制为 Viewer 目录下 `point_cloud.ply` 并启动 exe  
4. 记录截图与质量差异（base vs base+enh1）

### 6.2 训练路径（无预训练时）

1. Linux GPU 上配置 `layered` 环境并编译子模块  
2. 跑 `run_prune_pt_finetune_scene1_save_sort.sh` 产出 45k/90k/135k  
3. 跑 progressive 脚本产出 45k→90k→135k→180k 级联模型  
4. 抽取最终排序模型并用导出脚本产出组合 `.ply`  
5. 回到 Windows Viewer 验证展示

---

## 7. 验收标准（与你目标一致）

- 至少拿到 2 个组合并可切换渲染：
  - `base-only`（45k）
  - `base+enh1`（90k）
- 同一视角下，`base+enh1` 细节明显优于 `base-only`
- 所有结果可追溯到明确文件路径与命令记录

---

## 8. 常见问题排障

- Viewer 启动后没加载你的模型  
  - 检查文件名是否为 `point_cloud.ply`，且在 exe 同目录
- 导出脚本报 boundary 超过总点数  
  - 你的源模型 splat 数不足，降低 `--boundaries`
- 训练脚本无法直接跑  
  - 先改成你自己的数据路径与输出路径（脚本里的 `/scratch/...` 是作者环境）
- Python 渲染报 CUDA/扩展错误  
  - 优先先做 Viewer 验证；训练/离线渲染建议放 Linux GPU

