"""Lossless MP4 concatenation with complete frame and timestamp validation."""
import csv
import subprocess as sp

from draw import N, atomic, jobs, need_space, put, q, seg, sha, stamp
from encode import crc, hashlog, probe, verify


def inspect(plan):
    table, dec, rawrows = [], [], []
    props = set()
    for z in plan:
        info = verify(z)
        with hashlog(z).open() as f:
            rows = list(csv.reader(f))[1:]
        assert len(rows) == z["n"]
        for j, (idx, sig) in enumerate(rows, z["a"]):
            assert int(idx) == j and len(sig) == 64
            rawrows.append((j, sig, info["framecrc"][j-z["a"]]))
        props.add(tuple(sorted((k, v) for k, v in info["params"].items()
                               if k not in ("duration", "nb_frames"))))
        dec.extend(info["framecrc"])
        table.append([z["chapter"], z["scene"], z["a"], z["b"], z["n"], seg(z).name,
                      info["bytes"], info["sha256"], info["utc"]])
    assert len(props) == 1 and len(dec) == len(rawrows)
    assert [r[0] for r in rawrows] == list(range(plan[0]["a"], plan[-1]["b"]+1))
    assert len(set(k[1] for k in rawrows)) == len(rawrows)
    assert all(a != b for a, b in zip(dec, dec[1:]))
    return dec, table, rawrows


def phase(label, **kwargs):
    put(q / "phase.json", dict(label=label, utc=stamp(), **kwargs))


def assemble(plan):
    assert plan == jobs() and sum(z["n"] for z in plan) == N
    phase("合片前校验")
    expected, table, rawrows = inspect(plan)
    for name, heading, rows in [
        ("parts.csv", ["章", "地点", "起始帧", "末帧", "帧数", "文件", "字节", "SHA-256", "完成时间"], table),
        ("frame_map.csv", ["frame", "RGB24_sha256", "decoded_framecrc"], rawrows),
    ]:
        with (q / name).open("w", encoding="utf-8-sig", newline="") as f:
            writer = csv.writer(f)
            writer.writerow(heading)
            writer.writerows(rows)

    # Round cumulative endpoints to microseconds so segment durations do not drift.
    lines = []
    for z in plan:
        duration = (round(z["b"]*1e6/60)-round((z["a"]-1)*1e6/60))*1.e-6
        lines.append(f"file 'Parts/{seg(z).name}'\nduration {duration:.6f}")
    manifest = q / "concat.txt"
    atomic(manifest, "\n".join(lines) + "\n")
    phase("合并分段")
    target = q / "EDO-D17-4K60.mp4"
    tmp = q / "pending-EDO-D17-4K60.mp4"
    need_space(sum(seg(z).stat().st_size for z in plan) - (tmp.stat().st_size if tmp.exists() else 0))
    sp.run(["ffmpeg", "-v", "error", "-nostdin", "-y", "-xerror", "-f", "concat", "-safe", "0",
            "-i", str(manifest), "-map", "0:v:0", "-c:v", "copy", "-video_track_timescale", "60000",
            "-movflags", "+faststart", str(tmp)], check=True)
    spec = probe(tmp, N)

    def progress(i):
        phase("合片逐帧校验", compared=i)
        print(stamp(), "decoded", i, "/", N, flush=True)

    progress(0)
    decoded = crc(tmp, N, threads=12, progress=progress)
    for i, (actual, wanted) in enumerate(zip(decoded, expected), 1):
        assert actual == wanted, (i, actual, wanted)
    digest = sha(tmp)
    spec.update(sha256=digest, bytes=tmp.stat().st_size, frames_compared=N,
                first=1, last=N, verified_parts=len(plan), joins=len(plan)-1, adjacent_repeats=0,
                all_rgb_hashes_unique=True, framecrc_unique=len(set(expected)), utc=stamp())
    tmp.replace(target)
    put(q / "master.json", spec)
    atomic(q / "master.sha256", digest + "  " + target.name + "\n")
    phase("完成", compared=N, sha256=digest)
    print(stamp(), target, digest, flush=True)
