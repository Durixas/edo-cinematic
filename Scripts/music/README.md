# D17 的本地配乐

在仓库根目录执行以下命令。环境需要 Python 3.11 以上、FFmpeg 和 ffprobe（含 libx264、AAC、lavfi）。实测 Linux、Python 3.12.3 和 FFmpeg 6.1.1。输出目录需支持硬链接，复现原版请预留约 7 GB。仓库不含音乐，请在本地使用有权使用的音源。

## 复现配乐版

```bash
python3 Scripts/music/mix.py /path/to/BGM_extended_6m15s.mp3
```

默认使用 `QA/Art/D17/Final/`，也可用 `--final 目录` 指定。请保留无声母版 `EDO-D17-4K60.mp4`、`Parts/` 的 96 个分段、`Checks/22159-22429.json` 和 `concat.txt`。脚本在临时目录生成定格用的 H.264 数据，仅延长最后一段。音乐整体降低 3 dB，转为 44.1 kHz 立体声 AAC，目标码率 320 kb/s。画面追加 115 帧，声音末尾补 640 个采样，音画同在 06:15.733 结束。

脚本逐包核对原画面、配乐及时间戳，解码校验末帧后才写出 `EDO-D17-4K60-BGM.mp4`。已有文件不会覆盖，可用 `--output 新文件.mp4` 指定输出。原版模式校验原曲和最后一个分段的 SHA-256，编码器或素材变化时请使用通用模式。

|文件|SHA-256|
|---|---|
|原 MP3|`b342a3f992e1b8e2157b8c3c2414010ca8819f25191ee25c96288a49901a73fe`|
|原配乐成片|`70d7e1dd6c35611355c53bc8d15d5300b1a725f99772d3276068c2df03cca9bf`|

## 为改版影片配乐

```bash
python3 Scripts/music/mix.py /path/to/music.wav --standard --video /path/to/edit.mp4 --output ./new-mix.mp4
```

通用模式只需一部恒定 60 fps 的 MP4 和本地音源。它替换现有音轨，按实际解码长度计算帧数，用 FFmpeg 的 `tpad` 复制最后一帧。音乐较短时在尾部补静音。画面会以 H.264、CRF 13 重新编码。省略 `--video` 时使用默认无声母版。请试听新音源，确认音量合适。
