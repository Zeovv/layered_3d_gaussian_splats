# Windows Viewer 快速上手（45k/90k/135k/180k 对比）

## 1) 下载 Viewer（无需 Unity 编译）

优先用 release 预编译包：  
<https://github.com/clarte53/GaussianSplattingVRViewerUnity/releases>

解压后确保目录中有：
- `GaussianSplattingVRViewer.exe`

## 2) 准备 4 档分层 PLY

你在 Linux 训练完成后应有：
- `<scene>_base_45000.ply`
- `<scene>_base_plus_enh1_90000.ply`
- `<scene>_base_plus_enh1_plus_enh2_135000.ply`
- `<scene>_base_plus_enh1_plus_enh2_plus_enh3_180000.ply`

## 3) 渲染规则

Viewer 默认读取 `point_cloud.ply`，并且要求该文件与 exe 在同目录。  
因此要对比不同层级，做法是**每次复制一个文件并重命名为 `point_cloud.ply`**。

## 4) 一键轮播预览

仓库里已经提供脚本：
- `repro/preview_layers_in_viewer.ps1`

运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\repro\preview_layers_in_viewer.ps1 `
  -ViewerExeDir "D:\Apps\GaussianSplattingVRViewer" `
  -LayeredExportsDir "D:\l3gs_output\bicycle\exports" `
  -ScenePrefix "bicycle"
```

## 5) 手动方式（可选）

```powershell
Copy-Item "D:\l3gs_output\bicycle\exports\bicycle_base_45000.ply" `
  "D:\Apps\GaussianSplattingVRViewer\point_cloud.ply" -Force

& "D:\Apps\GaussianSplattingVRViewer\GaussianSplattingVRViewer.exe"
```

然后重复为 90k / 135k / 180k。
