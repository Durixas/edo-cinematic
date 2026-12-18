"""Encode complete RGB batches. Retain source hashes and decoded checksums."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import mmap
import subprocess as sp

from draw import RAW, atomic, check, done, put, q, raw, seg, sha, stamp, status

ENC = [
    "-vf", "scale=out_color_matrix=bt709,format=yuv420p",
    "-c:v", "libx264", "-threads", "12", "-preset", "fast", "-crf", "13", "-g", "120",
    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
    "-video_track_timescale", "60000", "-movflags", "+faststart",
]


def hashlog(z):
    return q / "RawHashes" / (z["id"] + ".csv")


def record_source(z):
    rows = []
    with raw(z).open("rb") as orig, mmap.mmap(orig.fileno(), 0, access=mmap.ACCESS_READ) as data:
        data.madvise(mmap.MADV_SEQUENTIAL)
        for i in range(z["n"]):
            h = hashlib.sha256(memoryview(data)[i*RAW:(i+1)*RAW]).hexdigest()
            rows.append(f"{z['a']+i},{h}\n")
    assert len(set(r.split(",")[1] for r in rows)) == z["n"]
    dst = hashlog(z)
    atomic(dst, "frame,sha256_RGB24\n" + "".join(rows))
    return sha(dst)


def probe(path, n):
    entries = ("stream=codec_name,width,height,nb_frames,avg_frame_rate,r_frame_rate,"
               "pix_fmt,color_space,color_transfer,color_primaries,duration,time_base,"
               "level,profile:packet=pts,dts,flags")
    data = json.loads(sp.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0",
                                      "-show_entries", entries, "-of", "json", str(path)]))
    spec, = data["streams"]
    packets = data["packets"]
    assert (spec["width"], spec["height"], spec["pix_fmt"], spec["codec_name"]) == (
        3840, 2160, "yuv420p", "h264"), spec
    assert spec["avg_frame_rate"] == spec["r_frame_rate"] == "60/1"
    assert spec["color_space"] == spec["color_transfer"] == spec["color_primaries"] == "bt709"
    assert int(spec["nb_frames"]) == n == len(packets) and abs(float(spec["duration"])-n/60) < .000001
    assert spec["time_base"] == "1/60000" and "K" in packets[0]["flags"]
    assert sorted(i["pts"] for i in packets) == list(range(0, n*1000, 1000))
    assert all(a["dts"]+1000 == b["dts"] for a, b in zip(packets, packets[1:]))
    return spec


def crc(path, n, threads=5, progress=None):
    args = ["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", str(threads),
            "-i", str(path), "-map", "0:v:0", "-fps_mode", "passthrough", "-c:v", "rawvideo",
            "-threads", "2", "-f", "framecrc", "-"]
    values = []
    with sp.Popen(args, stdout=sp.PIPE) as proc:
        for line in proc.stdout:
            if not line.startswith(b"0,"):
                continue
            fields = line.decode().replace(" ", "").strip().split(",")
            assert int(fields[2]) == len(values) and int(fields[4]) == 3840*2160*3//2
            values.append(fields[5])
            if progress and len(values) % 300 == 0:
                progress(len(values))
        assert proc.wait() == 0
    assert len(values) == n and all(a != b for a, b in zip(values, values[1:])), path
    return values


def verify(z):
    """Check retained files before resuming or releasing any completed RGB data."""
    if not done(z):
        raise RuntimeError(f"Incomplete segment {z['id']}. Check Parts and Checks.")
    info = json.loads(check(z).read_text())
    assert info["first"] == z["a"] and info["last"] == z["b"] and info["encoding"] == ENC
    assert z["n"] == len(info["framecrc"])
    assert sha(seg(z)) == info["sha256"], seg(z)
    assert sha(hashlog(z)) == info["source_csv_sha256"], hashlog(z)
    return info


def process(z):
    name = z["id"]
    assert raw(z).stat().st_size == z["n"]*RAW
    status("encode", phase="encode", part=name)
    tmp = q / "Stage" / (name + ".work.mp4")
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-xerror", "-y",
           "-f", "rawvideo", "-pixel_format", "rgb24", "-s", "3840x2160",
           "-framerate", "60", "-i", str(raw(z)), *ENC, str(tmp)]
    with ThreadPoolExecutor(1) as pool:
        src = pool.submit(record_source, z)
        sp.run(cmd, check=True)
        raw_digest = src.result()
    status("encode", phase="decode", part=name)
    spec = probe(tmp, z["n"])
    vals = crc(tmp, z["n"])
    stat = dict(part=name, chapter=z["chapter"], first=z["a"], last=z["b"], frames=z["n"],
                bytes=tmp.stat().st_size, sha256=sha(tmp), utc=stamp(), source_csv_sha256=raw_digest,
                params=spec, encoding=ENC, framecrc=vals)
    tmp.replace(seg(z))
    put(check(z), stat)
    verify(z)
    raw(z).unlink()
    status("encode", phase="done", part=name)
    print(stamp(), name, "verified", stat["bytes"], flush=True)
