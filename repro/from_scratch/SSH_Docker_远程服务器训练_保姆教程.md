# SSH + Docker 远程服务器训练
#
---

目标：在远程 GPU 服务器中稳定运行当前仓库代码（`layered_3d_gaussian_splats`）。

---

## 0. 先决条件（向实验室管理员确认）

你需要先拿到以下信息：

1. 服务器地址：`<SERVER_IP_OR_HOST>`
2. 用户名：`<SERVER_USER>`
3. SSH 端口（默认 `22`）
4. 服务器是否已安装：
  - NVIDIA 驱动
  - Docker
  - NVIDIA Container Toolkit（让 Docker 用 GPU）
5. 服务器可用数据盘路径（例如 `/data` 或 `/scratch`）

---

## 1. 在本机配置 SSH（只做一次）

下面命令在你本机 WSL 里执行。

### 1.1 生成密钥

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"
```

一路回车即可（会生成 `~/.ssh/id_ed25519` 和 `~/.ssh/id_ed25519.pub`）。

### 1.2 把公钥给服务器

把下面命令输出的整行内容发给管理员（让他加到服务器 `~/.ssh/authorized_keys`）：

```bash
cat ~/.ssh/id_ed25519.pub
```

### 1.3 配置 SSH 快捷登录（推荐）

编辑 `~/.ssh/config`，加入：

```sshconfig
Host l3gs-server
  HostName <SERVER_IP_OR_HOST>
  User <SERVER_USER>
  Port 22
  IdentityFile ~/.ssh/id_ed25519
  ServerAliveInterval 30
  ServerAliveCountMax 120
```

### 1.4 测试连接

```bash
ssh l3gs-server
```

如果能登录，SSH 就配置好了。

---

## 2. 把代码传到服务器（推荐 Git 方式）

最推荐：在服务器上直接 `git clone`。

### 2.1 在服务器上拉代码

```bash
ssh l3gs-server
mkdir -p /data/wzt
cd /data/wzt
git clone <你的仓库URL> layered_3d_gaussian_splats
cd layered_3d_gaussian_splats
```

如果你还没有远程 Git 仓库，可临时用 `rsync`（本机执行）：

```bash
rsync -avh --progress \
  "/mnt/d/Sustech/科研/3DGS/layered_3d_gaussian_splats/" \
  <SERVER_USER>@<SERVER_IP_OR_HOST>:/data/wzt/layered_3d_gaussian_splats/
```

---

## 3. 在服务器上准备 Docker（一次性）

### 3.1 检查 GPU 与 Docker

```bash
nvidia-smi
docker --version
```

### 3.2 检查 Docker 是否可调用 GPU

```bash
docker run --rm --gpus all nvidia/cuda:11.6.2-base-ubuntu22.04 nvidia-smi
```

若失败，说明服务器没有装好 NVIDIA Container Toolkit，需要管理员处理。

---

## 4. 构建 L3GS Docker 镜像（在服务器执行）

在服务器仓库根目录（`layered_3d_gaussian_splats`）新建 `Dockerfile`：

```dockerfile
FROM nvidia/cuda:11.6.2-cudnn8-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y \
    git wget curl ca-certificates build-essential \
    gcc-11 g++-11 python3.9 python3.9-dev python3-pip python3.9-distutils \
    && rm -rf /var/lib/apt/lists/*

RUN update-alternatives --install /usr/bin/gcc gcc /usr/bin/gcc-11 100 && \
    update-alternatives --install /usr/bin/g++ g++ /usr/bin/g++-11 100

RUN python3.9 -m pip install --upgrade pip setuptools wheel

WORKDIR /workspace/repo/layered

# 先装核心依赖（与本地一致）
RUN python3.9 -m pip install \
    numpy<2 \
    torch==1.12.1 torchvision==0.13.1 torchaudio==0.12.1 \
    --extra-index-url https://download.pytorch.org/whl/cu116

RUN python3.9 -m pip install \
    plyfile==0.8.1 tqdm icecream tensorboard ninja

# 默认编译器变量（编译自定义CUDA扩展会用到）
ENV CC=/usr/bin/gcc
ENV CXX=/usr/bin/g++
```

构建镜像：

```bash
cd /data/wzt/layered_3d_gaussian_splats
docker build -t l3gs:cu116 .
```

---

## 5. 启动容器并安装扩展（在服务器执行）

建议把数据和输出挂载到服务器高速盘。

```bash
docker run --gpus all --shm-size=16g -it --rm \
  -v /data/wzt/layered_3d_gaussian_splats:/workspace/repo \
  -v /data/wzt/l3gs_output:/workspace/output \
  -v /data/wzt/l3gs_db:/workspace/db \
  -w /workspace/repo \
  l3gs:cu116 bash
```

进入容器后：

```bash
cd /workspace/repo/layered
python3.9 -m pip install ./submodules/compress-diff-gaussian-rasterization
python3.9 -m pip install ./submodules/simple-knn
python3.9 -c "import torch; import diff_gaussian_rasterization; from simple_knn import _C; print(torch.__version__, torch.version.cuda, torch.cuda.is_available())"
```

看到类似 `1.12.1 11.6 True` 即环境成功。

---

## 6. 在服务器上运行训练（容器内）

### 6.1 修改训练脚本路径

编辑：

`repro/from_scratch/train_pipeline_example.sh`

至少改：

- `REPO_ROOT="/workspace/repo"`
- `SCENE_NAME="playroom"`（按你的场景）
- `SOURCE_PATH="/workspace/db/playroom"`
- `OUTPUT_ROOT="/workspace/output/playroom"`

### 6.2 启动训练

```bash
cd /workspace/repo
bash repro/from_scratch/train_pipeline_example.sh
```

查看日志：

```bash
tail -f /workspace/output/playroom/logs/step1_base_train.log
```

---

## 7. 防断线：用 tmux（强烈推荐）

服务器宿主机（或容器内）执行：

```bash
tmux new -s l3gs
```

在 tmux 会话里启动训练。  
断开会话：`Ctrl+b` 然后按 `d`  
重新进入：

```bash
tmux attach -t l3gs
```

---

## 8. 常见问题

### Q1: `docker: permission denied`

让管理员把你加入 docker 组：

```bash
sudo usermod -aG docker <SERVER_USER>
```

然后重新登录。

### Q2: 容器里 `torch.cuda.is_available() == False`

通常是服务器没装好 NVIDIA Container Toolkit，找管理员处理。

### Q3: 编译扩展失败

优先检查：

- 基础镜像是否为 `cuda 11.6` devel 版本
- 是否安装了 `gcc/g++`
- 是否已安装 `torch==1.12.1 + cu116`

---

## 9. 你现在可以直接照抄的最小流程

1. `ssh l3gs-server`
2. `git clone` 代码到 `/data`
3. `docker build -t l3gs:cu116 .`
4. `docker run --gpus all ... l3gs:cu116 bash`
5. 容器内安装两个 submodule 扩展
6. 改 `train_pipeline_example.sh` 路径
7. 跑 `bash repro/from_scratch/train_pipeline_example.sh`

完成后，远程服务器就能替代你本地训练。