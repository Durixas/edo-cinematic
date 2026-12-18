"""D17 native frame jobs. Keep whole RGB frames across interruptions."""
import csv
import datetime
import errno
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess as sp
import time

if not __debug__:
    raise RuntimeError("Do not use -O. This pipeline uses assertions for frame checks.")

q = Path(__file__).resolve().parent
d = q.parent
RAW = 3840 * 2160 * 3
N = 22429
RESERVE = 2 * 1024**3


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def atomic(path, data):
    tmp = path.with_name(path.name + f".{os.getpid()}.tmp")
    tmp.write_text(data, encoding="utf-8")
    tmp.replace(path)


def put(path, obj):
    atomic(path, json.dumps(obj, ensure_ascii=False, indent=2) + "\n")


def lock():
    (q / "Log").mkdir(exist_ok=True)
    guard = (q / "Log/run.lock").open("a")
    try:
        fcntl.flock(guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        guard.close()
        raise RuntimeError("This output directory already has an active render.") from None
    return guard


def stamp():
    return datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")


def status(name, **fields):
    put(q / "Status" / (name + ".json"), dict(at=stamp(), pid=os.getpid(), **fields))


def jobs():
    with (d / "LANDMARK_COVERAGE.csv").open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.reader(f))[1:]
    plan = []
    for ci, (name, _, _, a, b, *_) in enumerate(rows, 1):
        a, b = int(a), int(b)
        count = b - a + 1
        chunks = math.ceil(count / 300)
        for j in range(chunks):
            u = a + round(j * count / chunks)
            v = a + round((j + 1) * count / chunks) - 1
            plan.append(dict(id=f"{u:05d}-{v:05d}", a=u, b=v, n=v-u+1,
                             chapter=ci, scene=name, lane=int(ci >= 20)))
    assert len(rows) == 35 and len(plan) == 96
    assert [i for z in plan for i in range(z["a"], z["b"]+1)] == list(range(1, N+1))
    assert all(0 < z["n"] <= 300 for z in plan)
    return plan


def raw(z):
    return q / "Raw" / (z["id"] + ".rgb")


def seg(z):
    return q / "Parts" / (z["id"] + ".mp4")


def check(z):
    return q / "Checks" / (z["id"] + ".json")


def done(z):
    if not check(z).is_file() or not seg(z).is_file():
        return False
    info = json.loads(check(z).read_text())
    return info["bytes"] == seg(z).stat().st_size and info["frames"] == z["n"]


def prepare(plan):
    for name in ("Raw", "Parts", "Checks", "Stage", "Status", "RawHashes"):
        (q / name).mkdir(exist_ok=True)
    if not os.access(d / "Render/renderer", os.X_OK):
        raise RuntimeError("Compile the D17 renderer before preparing a film.")
    for name, floats in {"camera": 7, "air": 72, "timing": 1, "club": 1,
                         "embassy": 8, "solar": 1, "stalls": 4, "cover": 1}.items():
        path = d / "Cache" / (name + ".dat")
        if path.stat().st_size != 4 * floats * N:
            raise RuntimeError(f"Invalid D17 track length in {path}")
    for name in ("npr.frag", "ink.frag", "finish.frag", "study.glsl", "pond.glsl",
                 "film.vert", "sun.vert", "sun.frag", "screen.vert"):
        if not (d / "Render/Scripts" / name).is_file():
            raise RuntimeError(f"Missing D17 shader {name}")
    expected = (d / "pilot.sha256").read_text().split()[0]
    digest = sha(d / "Cache/scene.bin")
    if digest != expected:
        raise RuntimeError("Cache/scene.bin differs from pilot.sha256. Rebuild the cache.")
    files = [
        d / "ROUTE.json", d / "LANDMARK_COVERAGE.csv", d / "Render/renderer",
        *sorted((d / "Render/Scripts").glob("*")), *sorted((d / "Cache").glob("*")),
        q / "draw.py", q / "encode.py", q / "master.py", q / "render.py",
    ]
    data = dict(total=N, dimensions=[3840, 2160], fps=60, scene_sha256=digest,
                files={str(p.relative_to(d)): sha(p) for p in files
                       if p.is_file() and p.name != "scene.bin"},
                settings=dict(AA=2, ART_STUDY=1, SHUTTER=0, ART_VIEW="beauty", output="RGB24"))
    meta = q / "job.json"
    if meta.exists():
        old = json.loads(meta.read_text())
        if any(old.get(k) != v for k, v in data.items()):
            raise RuntimeError("Render inputs changed. Use a fresh output tree to avoid mixing versions.")
    else:
        if any(any((q / name).iterdir()) for name in ("Raw", "Parts", "Checks", "RawHashes")):
            raise RuntimeError("Unidentified render data without job.json. Use a fresh output tree.")
        put(meta, dict(start=time.time(), utc=stamp(), **data))
    put(q / "plan.json", plan)


def need_space(size):
    if shutil.disk_usage(q).free < size + RESERVE:
        raise RuntimeError(f"Need {(size + RESERVE)/1024**3:.2f} GiB free. Free space and resume.")


def ranges(plan):
    """Trim a partial final frame. Leave complete frames for the encoder."""
    for z in plan:
        path = raw(z)
        size = path.stat().st_size if path.is_file() else 0
        assert size <= z["n"] * RAW, path
        if size % RAW:
            with path.open("r+b") as f:
                f.truncate(size - size % RAW)
        first = z["a"] + size // RAW
        if first <= z["b"]:
            yield z, first


def copy_frames(proc, path, offset, remaining):
    use_splice = hasattr(os, "splice")
    with path.open("ab", buffering=0) as out:
        assert out.tell() == offset
        while remaining:
            if use_splice:
                try:
                    n = os.splice(proc.stdout.fileno(), out.fileno(), min(remaining, 1 << 22))
                except OSError as e:
                    if e.errno not in (errno.EINVAL, errno.ENOSYS, errno.EOPNOTSUPP):
                        raise
                    use_splice = False
                    continue
            else:
                data = proc.stdout.read(min(remaining, 1 << 20))
                n = out.write(data)
                assert n == len(data)
            if n == 0:
                raise EOFError(f"Renderer stopped in {path.name}. See Final/Log/draw.gpu.")
            remaining -= n


def draw(plan):
    """Yield complete batches, streaming ranges through a single GPU process."""
    todo = list(ranges(plan))
    if not todo:
        return
    if not os.environ.get("DISPLAY"):
        raise RuntimeError("Set DISPLAY to a working X11 display before rendering.")
    prefix = ["vglrun", "-d", "egl"] if os.getenv("EDO_VGL") == "1" else []
    args = prefix + ["./renderer", "3840", "npr", "-"] + [f"{a}-{z['b']}" for z, a in todo]
    env = dict(os.environ, CACHE_DIR=str(d / "Cache"), ART_STUDY="1",
               ART_VIEW="beauty", AA="2", SHUTTER="0")
    for key in ("SECTION", "SCOUT", "DUSK", "ART_MATERIAL", "ART_GRAIN", "NO_POND_MIRROR", "NO_TRAIL"):
        env.pop(key, None)
    status("draw", phase="loading", part=todo[0][0]["id"])
    with (q / "Log/draw.gpu").open("ab") as log, sp.Popen(
        args, cwd=d / "Render", stdout=sp.PIPE, stderr=log, env=env, bufsize=0
    ) as proc:
        try:
            for z, a in todo:
                size = (z["b"] - a + 1) * RAW
                need_space(size)
                status("draw", phase="render", part=z["id"], first=a)
                copy_frames(proc, raw(z), (a-z["a"])*RAW, size)
                assert raw(z).stat().st_size == z["n"]*RAW
                print(stamp(), z["id"], "drawn", flush=True)
                yield z
            assert not proc.stdout.read(1) and proc.wait() == 0
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=10)
                except sp.TimeoutExpired:
                    proc.kill()
    status("draw", phase="done")
