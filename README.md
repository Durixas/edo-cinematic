# 江户一镜到底 · Edo Cinematic

从歌舞伎町上空到吉原月景屏风，35 章连续运镜。这里保存 D17 的可编辑 Blender 场景、动画、渲染器源码和后期工具。

**3840 × 2160 · 60 fps**　|　无声版 22,429 帧，06:13.817　|　配乐版 22,544 帧，06:15.733

[主场景下载](https://github.com/Durixas/edo-cinematic/releases/download/d17-scene-v1/Edo-D17.blend) · [制作与审片约定](AGENTS.md) · [35 章评分](Docs/Scores.csv) · [配乐指南](Scripts/music/README.md)

## 打开工程

```bash
git clone https://github.com/Durixas/edo-cinematic.git
cd edo-cinematic
python3 Scripts/fetch_scene.py
blender BlenderSource/Edo-D17.blend
```

使用 Blender **5.0.0**，Python **3.11+** 和 curl。主场景约 1.25 GB，存放在这个仓库的 [GitHub Release](https://github.com/Durixas/edo-cinematic/releases/tag/d17-scene-v1)。下载脚本支持续传并核验 SHA-256，检测到本地修改就停止。也可手动把文件保存到 `BlenderSource/Edo-D17.blend`。五张外部贴图位于相邻的 [textures](BlenderSource/textures) 目录。下载 main 分支 ZIP 后也要获取主场景。

大文件由 Release 管理，`.blend` 默认被 Git 忽略。**提交源码前另行保存改过的场景**。发布新版时将新场景上传到单独的 Release，更新 [下载脚本](Scripts/fetch_scene.py) 中的 URL、文件大小、SHA-256 和新版本的基准数据。保留 D17 原始附件供回退。

## 复现成片画面

Blender 用于建模、动画和导出。最终画面使用仓库中的 C++ / OpenGL 渲染器和 GLSL 着色器。Blender 普通视窗的光照与成片会有差异。

在 Linux x86-64 上准备具有 OpenGL 4.5 支持的 X11 显示环境。以下命令以 Ubuntu 为例，另行安装 Blender 5.0.0。渲染测试环境为 Ubuntu 24.04、GCC 13.3、Python 3.12、FFmpeg 6.1.1、RTX 5090。场景缓存占用约 4.91 GB，制作全片建议至少预留 45 GB 可用空间。

```bash
sudo apt-get install git curl python3 g++ libgl-dev libglx-dev libx11-dev libpng-dev ffmpeg
# 如果 blender 命令指向其他版本，可先设置 BLENDER 环境变量为 5.0.0 可执行文件的完整路径。
# 使用 VirtualGL 的机器需设置有效 DISPLAY，并执行 export EDO_VGL=1。
python3 Scripts/edo.py setup
python3 Scripts/edo.py verify
python3 Scripts/edo.py clearance
python3 Scripts/edo.py compare 6796
```

- `setup` 编译渲染器，下载或校验 D17 原场景，生成并校验 `QA/Art/D17/Cache/scene.bin`。原始场景有 2,379 个网格原型、5,257 个点光源。
- `verify` 重开场景，检查 98 条动画通道、时间线标记和缺失贴图。`clearance` 检查相机与门扇、街区和室内几何的碰撞。
- `compare` 渲染指定的 4K 帧，与 [原始 RGB24 校验表](Docs/frame_map.csv) 比较。显卡与驱动差异可能改变像素值。改版审看用 `still` 和 `preview`，输出在 `out/`。

## 继续制作

| 修改内容 | 工作位置 |
|---|---|
| 建筑、街道、室内、灯光 | `BlenderSource/Edo-D17.blend` |
| 材质参数和几何导出 | [Scripts](Scripts) 中的 `Materials.json`、`*_materials.json`、`render_cache.py` |
| 天空、水面、光照、线条和材质表现 | [Render/Scripts](QA/Art/D17/Render/Scripts) 与 [Build](QA/Art/D17/Build) |
| 动画、路线和章节 | [ROUTE.json](QA/Art/D17/ROUTE.json)、[事件](QA/Art/D17/events.csv)、[章节](QA/Art/D17/LANDMARK_COVERAGE.csv)、[布局](QA/Art/D17/CINEMATIC_LAYOUT.json) |
| 相机、门扇、天光、井盖、飞行物等逐帧数据 | [Cache](QA/Art/D17/Cache) 的小型输入文件 |

修改网格后，检查活动 UV、应用需要导出的修改器，并在材质表中登记新增材质。执行以下命令预览回旋楼梯。单改 GLSL 时直接重新出图即可。修改 C++ 后用 `python3 Scripts/edo.py compile` 重编译。

```bash
python3 Scripts/edo.py export
python3 Scripts/edo.py still 6796
python3 Scripts/edo.py preview 6618 7034 --width 1920
```

`export` 从本地编辑过的场景生成几何与灯光缓存。相机单独导出。修改 `Camera_Master` 的位置、四元数和焦距曲线后，先将约束、父级或 NLA 结果烘焙到直接动画通道。保持水平地平线。以下命令输出到一个尚不存在的新目录。

```bash
"${BLENDER:-blender}" -b --factory-startup --disable-autoexec BlenderSource/Edo-D17.blend \
  --python-exit-code 1 --python Scripts/export_camera.py -- --out out/camera-edit
```

审看后将 `out/camera-edit/` 里的 `Cache/camera.dat`、`ROUTE.json` 和 `events.csv` 一起替换到 `QA/Art/D17/` 对应位置，重新执行 `verify` 和 `clearance`。工具保持 22,429 帧及原章节时间。若改变时长，还需要同步重排所有运动轨道、章节表、渲染计划、播放器与配乐校验。

## 分段渲染与进度

```bash
python3 QA/Art/D17/Final/render.py plan
python3 QA/Art/D17/Final/render.py run
# 在另一个终端查看进度
watch -n 5 python3 QA/Art/D17/Final/render.py status
```

渲染按 35 章划分为 96 段，GPU 出帧与 CPU 编码并行。最多保留约 13.58 GiB 临时 RGB 数据。中断后重复 `run`，程序检查已完成的文件与输入指纹，恢复到最后一张完整帧。修改输入后使用新工作副本，防止把不同版本的片段拼在一起。保留检查记录和分段，合片时会逐帧核对。

输出目录为 [QA/Art/D17/Final](QA/Art/D17/Final)。`EDO-D17-4K60.mp4` 对应 `index.html`，配乐后的 `EDO-D17-4K60-BGM.mp4` 对应 `EDO-D17-BGM-Player.html`，可在本地按章节跳转。

## 配乐和素材范围

[后期工具](Scripts/music/README.md) 支持在本地提供原曲或为改版影片更换音乐。D17 原版保留自然淡出，片尾增加 115 帧定格。

仓库保留继续制作所需的模型、贴图、可编译源码、路线、评分和校验数据。私人参考图片、外部音乐、已渲染视频、旧版工程以及可重建的几何缓存留在制作端。[素材来源记录](Docs/asset-origins.csv) 与 [Noto CJK 字体说明](Docs/Noto-CJK-Copyright.txt) 可供核对。
