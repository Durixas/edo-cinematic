#!/usr/bin/env python3
"""Run or resume the silent D17 film. Inspect a running job with 'render.py status'."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import json
import shutil
import signal
import sys

from draw import N, RAW, check, done, draw, jobs, lock, prepare, q, raw, seg
from encode import process, verify
from master import assemble, phase


def show(plan):
    frames, verified, count, size = 0, 0, 0, 0
    for z in plan:
        try:
            size_here = raw(z).stat().st_size
        except FileNotFoundError:
            size_here = 0
        size += size_here
        if done(z):
            frames += z["n"]
            count += 1
            verified += z["n"]
        else:
            frames += size_here // RAW
    state = q / "phase.json"
    info = json.loads(state.read_text()) if state.is_file() else {}
    print(info.get("label", "尚未启动"), info.get("utc", ""), info.get("error", ""))
    print(f"出帧 {frames:,}/{N:,} ({frames/N:.2%}) · 已校验 {count}/{len(plan)} 段，{verified:,} 帧")
    print(f"临时 RGB {size/1024**3:.2f} GiB · 可用磁盘空间 {shutil.disk_usage(q).free/1024**3:.2f} GiB")
    if "compared" in info:
        print(f"合片核对 {info['compared']:,}/{N:,} 帧")
    if info.get("label") == "分段渲染":
        for task in ("draw", "encode"):
            path = q / "Status" / (task + ".json")
            if path.is_file():
                status = json.loads(path.read_text())
                print(task, status["phase"], status.get("part", ""), status["at"])


def unfinished(plan):
    """Resume encoding complete raw batches first to free their space."""
    missing = []
    for z in plan:
        if check(z).exists():
            verify(z)
            # Interrupted after verification and before releasing the RGB segment.
            if raw(z).is_file() and raw(z).stat().st_size == z["n"]*RAW:
                raw(z).unlink()
        elif raw(z).is_file() and raw(z).stat().st_size == z["n"]*RAW:
            process(z)
        elif seg(z).exists():
            raise RuntimeError(f"Orphan part without a verification record or raw source: {seg(z)}")
        else:
            missing.append(z)
    return missing


def run(plan):
    for tool in ("ffmpeg", "ffprobe"):
        if not shutil.which(tool):
            raise RuntimeError(f"{tool} missing from PATH")
    phase("校验渲染输入")
    prepare(plan)
    phase("校验已完成分段")
    missing = unfinished(plan)
    if missing:
        phase("分段渲染")
        # Wait before drawing a third batch. Keep at most two RGB batches on disk.
        with closing(draw(missing)) as batches, ThreadPoolExecutor(1) as pool:
            previous = None
            for z in batches:
                if previous is not None:
                    previous.result()
                previous = pool.submit(process, z)
                show(plan)
            if previous is not None:
                previous.result()
    assemble(plan)


def terminate(signum, frame):
    raise KeyboardInterrupt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", nargs="?", default="run", choices=["run", "plan", "status"])
    cmd = parser.parse_args().command
    plan = jobs()
    if cmd == "plan":
        print(f"{len(plan)} segments, {N} frames at 60 fps, duration {N/60:.6f} s")
        print(f"Maximum RGB buffer {2*max(z['n'] for z in plan)*RAW/1024**3:.2f} GiB")
        for z in plan:
            print(z["id"], z["scene"])
    elif cmd == "status":
        show(plan)
    else:
        with lock():
            signal.signal(signal.SIGTERM, terminate)
            try:
                run(plan)
            except KeyboardInterrupt:
                phase("已中断")
                return 130
            except Exception as error:
                phase("错误", error=str(error))
                raise
    return 0


if __name__ == "__main__":
    sys.exit(main())
