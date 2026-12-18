# Edo Cinematic — A Continuous One-Take Journey

From the skies above Kabukicho to a moonlit folding screen in Yoshiwara, the camera travels continuously through 35 chapters. This repository contains the editable D17 Blender scene, animation, renderer source code, and post-production tools.

**3840 × 2160 · 60 fps**　|　Silent version: 22,429 frames, 06:13.817　|　Soundtrack version: 22,544 frames, 06:15.733

[Download the main scene](https://github.com/Durixas/edo-cinematic/releases/download/d17-scene-v1/Edo-D17.blend) · [Production and review guidelines](AGENTS.md) · [Scores for all 35 chapters](Docs/Scores.csv) · [Soundtrack guide](Scripts/music/README.md)

## Open the Project

```bash
git clone https://github.com/Durixas/edo-cinematic.git
cd edo-cinematic
python3 Scripts/fetch_scene.py
blender BlenderSource/Edo-D17.blend
```

Use Blender **5.0.0**, Python **3.11+**, and curl. The main scene is approximately 1.25 GB and is hosted in this repository's [GitHub Release](https://github.com/Durixas/edo-cinematic/releases/tag/d17-scene-v1). The download script supports resuming interrupted downloads and verifies the SHA-256 checksum. It stops if local modifications are detected. Alternatively, save the file manually to `BlenderSource/Edo-D17.blend`. The five external textures are in the adjacent [textures](BlenderSource/textures) directory. The main scene must also be downloaded if you obtain the main branch as a ZIP archive.

Large files are managed through GitHub Releases, and Git ignores `.blend` files by default. **Save modified scenes separately before committing source code.** When publishing a new version, upload the new scene to a separate release and update the URL, file size, SHA-256 checksum, and version-specific reference data in the [download script](Scripts/fetch_scene.py). Retain the original D17 release asset for rollback.

## Reproduce the Final Render

Blender is used for modeling, animation, and export. The final footage is rendered using the repository's C++ / OpenGL renderer and GLSL shaders. Lighting in the standard Blender viewport differs from the final render.

On Linux x86-64, prepare an X11 display environment with OpenGL 4.5 support. The following commands use Ubuntu as an example; install Blender 5.0.0 separately. Rendering was tested on Ubuntu 24.04 with GCC 13.3, Python 3.12, FFmpeg 6.1.1, and an RTX 5090. The scene cache occupies approximately 4.91 GB. At least 45 GB of free disk space is recommended for producing the complete film.

```bash
sudo apt-get install git curl python3 g++ libgl-dev libglx-dev libx11-dev libpng-dev ffmpeg
# If the blender command points to a different version, set BLENDER to the full path of the 5.0.0 executable.
# On machines using VirtualGL, set a valid DISPLAY and run export EDO_VGL=1.
python3 Scripts/edo.py setup
python3 Scripts/edo.py verify
python3 Scripts/edo.py clearance
python3 Scripts/edo.py compare 6796
```

- `setup` compiles the renderer, downloads or verifies the original D17 scene, and generates and validates `QA/Art/D17/Cache/scene.bin`. The original scene contains 2,379 mesh prototypes and 5,257 point lights.
- `verify` reopens the scene and checks 98 animation channels, timeline markers, and missing textures. `clearance` checks for camera collisions with door leaves, street geometry, and interiors.
- `compare` renders a specified 4K frame and compares it against the [original RGB24 checksum table](Docs/frame_map.csv). Differences in GPUs and drivers may affect pixel values. Use `still` and `preview` to review modified versions; outputs are saved in `out/`.

## Continue Development

| What to Modify | Where to Work |
|---|---|
| Buildings, streets, interiors, and lighting | `BlenderSource/Edo-D17.blend` |
| Material parameters and geometry export | `Materials.json`, `*_materials.json`, and `render_cache.py` in [Scripts](Scripts) |
| Sky, water, lighting, outlines, and material appearance | [Render/Scripts](QA/Art/D17/Render/Scripts) and [Build](QA/Art/D17/Build) |
| Animation, route, and chapters | [ROUTE.json](QA/Art/D17/ROUTE.json), [Events](QA/Art/D17/events.csv), [Chapters](QA/Art/D17/LANDMARK_COVERAGE.csv), and [Layout](QA/Art/D17/CINEMATIC_LAYOUT.json) |
| Per-frame data for the camera, doors, skylight, shaft cover, flying objects, and other animated elements | Small input files in [Cache](QA/Art/D17/Cache) |

After editing meshes, check the active UV maps, apply modifiers required for export, and register new materials in the material tables. Use the following commands to preview the spiral staircase. If only GLSL shaders have changed, render again directly. After modifying C++ code, rebuild with `python3 Scripts/edo.py compile`.

```bash
python3 Scripts/edo.py export
python3 Scripts/edo.py still 6796
python3 Scripts/edo.py preview 6618 7034 --width 1920
```

`export` generates the geometry and lighting cache from the locally edited scene. The camera is exported separately. After editing the position, quaternion rotation, and focal length curves of `Camera_Master`, bake any constraints, parenting effects, or NLA results into direct animation channels. Keep the horizon level. The following command exports to a new directory that must not already exist.

```bash
"${BLENDER:-blender}" -b --factory-startup --disable-autoexec BlenderSource/Edo-D17.blend \
  --python-exit-code 1 --python Scripts/export_camera.py -- --out out/camera-edit
```

After reviewing the export, replace the corresponding files under `QA/Art/D17/` with `Cache/camera.dat`, `ROUTE.json`, and `events.csv` from `out/camera-edit/` together, then rerun `verify` and `clearance`. The tools preserve the 22,429-frame timeline and original chapter timings. If the duration changes, all animation tracks, chapter tables, render plans, players, and soundtrack validation must be updated accordingly.

## Segmented Rendering and Progress

```bash
python3 QA/Art/D17/Final/render.py plan
python3 QA/Art/D17/Final/render.py run
# Monitor progress in another terminal
watch -n 5 python3 QA/Art/D17/Final/render.py status
```

Rendering is divided into 96 segments across 35 chapters, with GPU frame rendering and CPU encoding running in parallel. Up to approximately 13.58 GiB of temporary RGB data is retained. After an interruption, rerun `run`; the program checks completed files and input fingerprints, then resumes from the last complete frame. Use a fresh working copy after changing inputs to avoid assembling segments from different versions. Keep validation records and individual segments; frames are checked individually during final assembly.

The output directory is [QA/Art/D17/Final](QA/Art/D17/Final). `EDO-D17-4K60.mp4` corresponds to `index.html`, while the soundtrack version, `EDO-D17-4K60-BGM.mp4`, corresponds to `EDO-D17-BGM-Player.html`. Both local players support chapter navigation.

## Soundtrack and Included Assets

The [post-production tools](Scripts/music/README.md) support supplying the original music locally or replacing the soundtrack for modified versions of the film. The original D17 soundtrack version preserves the natural fade-out and adds a 115-frame freeze at the end.

This repository contains the models, textures, compilable source code, route data, review scores, and validation data needed to continue production. Private reference images, external music, rendered videos, previous project versions, and reproducible geometry caches remain in the production environment. Consult the [asset provenance records](Docs/asset-origins.csv) and [Noto CJK font notice](Docs/Noto-CJK-Copyright.txt) for further details.
