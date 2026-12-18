"""Export edited D17 camera curves without changing the source scene or motion tracks.

Run from the repository root in Blender 5.0.0 (use a new output directory).

blender -b --factory-startup --disable-autoexec BlenderSource/Edo-D17.blend \
    --python-exit-code 1 --python Scripts/export_camera.py -- --out /tmp/edo-camera-new

Edit Camera_Master's location, quaternion and lens curves. Bake constraints, parents
and NLA to those channels first. The renderer assumes a level horizon. This tool
keeps the original event frames, labels and 60 Hz timeline. Review the three
outputs together before replacing the corresponding files in a working copy.
"""
import argparse
import csv
import json
from pathlib import Path
import sys
import tempfile

import bpy
import numpy as np


BASE = Path(__file__).resolve().parents[1] / "QA/Art/D17"
N, FPS = 22429, 60


def sample(block, channels):
    """Read direct F-curves without evaluating 79,000 scene objects per frame."""
    ad = block.animation_data
    if (not ad or not ad.action or ad.drivers or ad.nla_tracks or
            ad.action_influence != 1 or ad.action_blend_type != "REPLACE" or
            len(ad.action.layers) != 1 or len(ad.action.layers[0].strips) != 1):
        raise ValueError(f"Bake {block.name} to one action without drivers or NLA")
    curves = ad.action.layers[0].strips[0].channelbag(ad.action_slot).fcurves
    if any(fc.data_path not in channels for fc in curves):
        raise ValueError(f"Unexpected animated property on {block.name}")
    result = []
    for field, width in channels.items():
        for index in range(width):
            fc = curves.find(field, index=index)
            if not fc or fc.mute or (fc.group and fc.group.mute) or not fc.is_valid:
                raise ValueError(f"Missing or disabled curve {block.name}.{field}[{index}]")
            result.append(np.fromiter(map(fc.evaluate, range(1, N + 1)), np.float32, N))
    return np.column_stack(result)


def read_camera(scene, route):
    cam = scene.camera
    r = scene.render
    if ((scene.frame_start, scene.frame_end, r.fps, r.fps_base) != (1, N, FPS, 1)
            or r.frame_map_old != r.frame_map_new or len(route["frames"]) != N
            or (route["frame_start"], route["frame_end"], route["fps"]) != (1, N, FPS)):
        raise ValueError("Expected D17 frames 1–22429 at 60 fps without retiming")
    if (not cam or cam.name != route["camera"] or cam.parent or cam.constraints
            or any(m.camera for m in scene.timeline_markers)
            or cam.rotation_mode != "QUATERNION" or any(cam.delta_location)
            or tuple(cam.delta_rotation_quaternion) != (1, 0, 0, 0)):
        raise ValueError("Bake the D17 camera to world-space position and quaternion curves")
    if (cam.data.type != "PERSP" or cam.data.sensor_width != 36 or
            cam.data.sensor_fit != "HORIZONTAL" or cam.data.shift_x or cam.data.shift_y):
        raise ValueError("D17 uses a 36 mm horizontal perspective camera without lens shift")
    poses = sample(cam, {"location": 3, "rotation_quaternion": 4})
    lens = sample(cam.data, {"lens": 1})[:, 0]
    if not np.isfinite(poses).all() or not np.isfinite(lens).all() or (lens <= 0).any():
        raise ValueError("Invalid camera values")
    return poses[:, :3], poses[:, 3:], lens


def forward(quaternions):
    # Blender camera forward is local -Z. The renderer derives up from world +Z.
    q = quaternions.astype(float)
    norm = np.linalg.norm(q, axis=1)
    if (norm < 1e-8).any():
        raise ValueError("Zero camera quaternion")
    w, x, y, z = (q / norm[:, None]).T
    unsupported = (np.abs(2 * (x*z - w*y)) > 1e-5) | (2 * (y*z + w*x) < 1e-5)
    if unsupported.any():
        raise ValueError(f"Camera roll or vertical view at F{unsupported.argmax()+1} cannot be encoded")
    return np.column_stack((-2*(x*z + w*y), 2*(w*x - y*z), 2*(x*x + y*y) - 1))


def update(route, cache, xyz, rotation, lens):
    rows = route["frames"]
    old_xyz = np.array([p["world_xyz"] for p in rows])
    old_q = np.array([p["rotation_wxyz"] for p in rows])
    old_lens = np.array([p["lens_mm"] for p in rows])
    if (cache.shape != (N, 7) or not np.isfinite(cache).all() or
            np.max(np.abs(cache[:, :3] - old_xyz)) > 0.0002 or
            np.max(np.abs(cache[:, 3:6] - forward(old_q))) > 1e-6 or
            np.max(np.abs(cache[:, 6] - old_lens)) > 0.00002):
        raise ValueError("Base ROUTE.json and Cache/camera.dat disagree")

    # D17 baked the rounded JSON values to float32 keys. Preserve the original
    # renderer samples for untouched channels, including sub-pixel differences.
    moved = xyz != old_xyz.astype(np.float32)
    turned = (rotation != old_q.astype(np.float32)).any(axis=1)
    zoomed = lens != old_lens.astype(np.float32)
    position = np.where(moved, xyz, old_xyz)
    direction = (np.array([p["aim"] for p in rows]) - old_xyz) / 5
    direction[turned] = forward(rotation[turned])
    cache[:, :3][moved] = xyz[moved]
    cache[turned, 3:6] = direction[turned]
    cache[zoomed, 6] = lens[zoomed]

    changed = moved.any(axis=1) | turned | zoomed
    for i in np.flatnonzero(changed):
        row = rows[i]
        if moved[i].any():
            row["world_xyz"] = position[i].tolist()
        if turned[i]:
            row["rotation_wxyz"] = rotation[i].tolist()
        if moved[i].any() or turned[i]:
            row["aim"] = (position[i] + 5 * direction[i]).round(7).tolist()
        if zoomed[i]:
            row["lens_mm"] = float(lens[i])

    # Recompute motion diagnostics for edited samples and central-difference neighbors.
    for key, values, mask, scale in (("speed_mps", position, moved.any(axis=1), FPS),
                                     ("ang_deg_s", direction, turned, FPS * 180 / np.pi)):
        metric = np.linalg.norm(np.gradient(values, axis=0), axis=1) * scale
        for i in np.flatnonzero(np.convolve(mask, [1, 1, 1], "same")):
            rows[i][key] = round(float(metric[i]), 4)
    for event in route["events"]:
        i = event["frame"] - 1
        if moved[i].any():
            event["control"] = position[i].round(5).tolist()
        if moved[i].any() or turned[i]:
            event["aim"] = (position[i] + 5 * direction[i]).round(6).tolist()
        if zoomed[i]:
            event["lens_mm"] = round(float(lens[i]), 5)
    return int(changed.sum())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, default=BASE, help="D17 route and cache directory")
    parser.add_argument("--out", type=Path, help="New directory (default: create a temporary one)")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    if args.out and args.out.exists():
        raise FileExistsError(f"Choose a new directory, {args.out} already exists")
    route = json.loads((args.base / "ROUTE.json").read_text(encoding="utf-8"))
    cache = np.fromfile(args.base / "Cache/camera.dat", dtype="<f4").reshape(-1, 7)
    changed = update(route, cache, *read_camera(bpy.context.scene, route))
    out = args.out or Path(tempfile.mkdtemp(prefix="edo-camera-"))
    if args.out:
        out.mkdir(parents=True, exist_ok=False)
    (out / "Cache").mkdir()
    cache.tofile(out / "Cache/camera.dat")
    (out / "ROUTE.json").write_text(json.dumps(route, ensure_ascii=False, separators=(",", ":")),
                                    encoding="utf-8")
    with (out / "events.csv").open("w", encoding="utf-8-sig", newline="") as fp:
        writer = csv.writer(fp)
        writer.writerow(["frame", "time", "section", "X", "Y", "Z", "lens"])
        for e in route["events"]:
            writer.writerow([e["frame"], e["seconds"], e["label"], *e["control"], e["lens_mm"]])
    print(f"Exported {N} frames at {FPS} fps ({changed} edited) to {out.resolve()}")


if __name__ == "__main__":
    main()
