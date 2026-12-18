"""Mix licensed local audio into a 60 fps master, preserving existing files."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
FINAL = HERE.parents[1] / 'QA/Art/D17/Final'
MP3 = 'b342a3f992e1b8e2157b8c3c2414010ca8819f25191ee25c96288a49901a73fe'
FF = ['ffmpeg', '-nostdin', '-hide_banner', '-v', 'error', '-xerror', '-n']
TIMESCALE = ['-video_track_timescale', '60000', '-movie_timescale', '44100',
             '-movflags', '+faststart', '-map_metadata', '-1']
SAMPLES_PER_FRAME = 44100 // 60


def run(*args):
    sp.run(args, check=True)


def audio(samples, resample=False):
    prefix = 'aresample=44100,' if resample else ''
    return ['-af', prefix + f'volume=-3dB,apad=whole_len={samples}', '-c:a', 'aac',
            '-aac_coder', 'fast', '-profile:a', 'aac_low', '-b:a', '320k',
            '-ar', '44100', '-ac', '2']


def join_list(final):
    # Rebase both historical absolute paths and current relative paths.
    lines = (final / 'concat.txt').read_text().splitlines()
    if len(lines) != 192:
        sys.exit('Expected the 96 D17 video segments. For other edits use --standard.')
    Path('Parts').symlink_to(final / 'Parts', target_is_directory=True)
    start = 1
    for i in range(0, len(lines), 2):
        match = re.fullmatch(r"file .*?(\d{5})-(\d{5})\.mp4'?", lines[i])
        if not match or int(match[1]) != start:
            sys.exit(f'Unexpected D17 segment at line {i+1}')
        name = f'Parts/{match[1]}-{match[2]}.mp4'
        if not Path(name).is_file():
            sys.exit(f'Missing {final / name}')
        lines[i] = f"file '{name}'"
        start = int(match[2]) + 1
        if not re.fullmatch(r'duration [0-9]+\.[0-9]+', lines[i+1]):
            sys.exit(f'Missing segment duration at line {i+2}')
    if lines[-2] != "file 'Parts/22159-22429.mp4'":
        sys.exit('Unexpected final segment')
    lines[-2:] = ["file 'endpiece.mp4'", 'duration 6.433333']
    Path('join.txt').write_text('\n'.join(lines) + '\n')


def exact(final, music):
    with music.open('rb') as f:
        if hashlib.file_digest(f, 'sha256').hexdigest() != MP3:
            sys.exit('Different audio detected. For another track use --standard.')
    join_list(final)
    run(sys.executable, HERE / 'hold.py', final)
    run(*FF, '-i', music, '-map', '0:a:0', '-map_metadata', '-1', *audio(16569840),
        '-movie_timescale', '44100', '-movflags', '+faststart', 'fast3.m4a')
    run(*FF, '-f', 'concat', '-safe', '1', '-i', 'join.txt', '-i', 'fast3.m4a',
        '-map', '0:v:0', '-map', '1:a:0', '-c', 'copy', *TIMESCALE,
        '-metadata', 'title=江户一镜到底 · 4K60 配乐版', '-metadata:s:a:0', 'title=BGM',
        'muxed.mp4')
    run(sys.executable, HERE / 'verify.py', final)


def streams(path):
    return json.loads(sp.check_output(['ffprobe', '-v', 'error', '-show_streams',
                                      '-of', 'json', path]))['streams']


def standard(video, music):
    v = next(s for s in streams(video) if s['codec_type'] == 'video')
    if v.get('avg_frame_rate') != '60/1' or not v.get('nb_frames'):
        sys.exit('The source must be a 60 fps MP4 with a known frame count.')
    count = int(v['nb_frames'])
    # Count actual decoded stereo samples, including resampling to the output rate.
    with sp.Popen([*FF, '-i', music, '-map', '0:a:0', '-ar', '44100', '-ac', '2',
                   '-f', 's16le', '-'], stdout=sp.PIPE) as decoder:
        samples = sum(map(len, iter(lambda: decoder.stdout.read(1048576), b''))) // 4
        if decoder.wait() or not samples:
            sys.exit('Could not decode audio')
    total = max(count, (samples + SAMPLES_PER_FRAME - 1) // SAMPLES_PER_FRAME)
    print(f'Original: {count} frames. Additional hold: {total - count}.', flush=True)
    run(*FF, '-i', video, '-i', music, '-map', '0:v:0', '-map', '1:a:0',
        '-vf', f'tpad=stop_mode=clone:stop={total-count}', '-r', '60', '-c:v', 'libx264',
        '-preset', 'fast', '-crf', '13', '-pix_fmt', 'yuv420p', '-g', '120',
        *audio(total * SAMPLES_PER_FRAME, resample=True), *TIMESCALE, 'muxed.mp4')
    v, a = streams('muxed.mp4')
    if not (v['avg_frame_rate'] == '60/1' and int(v['nb_frames']) == total and
            v['start_pts'] == a['start_pts'] == 0 and v['duration_ts'] == 1000 * total
            and a['duration_ts'] == SAMPLES_PER_FRAME * total):
        sys.exit('Unexpected stream duration. Output withheld.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('music', type=Path, help='Local music file')
    parser.add_argument('--final', type=Path, default=FINAL, help='D17 Final directory')
    parser.add_argument('--standard', action='store_true', help='Re-encode with FFmpeg tpad')
    parser.add_argument('--video', type=Path, help='Alternative MP4 for --standard')
    parser.add_argument('--output', type=Path, help='New .mp4 path')
    opts = parser.parse_args()
    if opts.video and not opts.standard:
        parser.error('--video requires --standard')
    final = opts.final.resolve()
    music = opts.music.resolve(strict=True)
    video = (opts.video or final / 'EDO-D17-4K60.mp4').resolve(strict=True)
    output = (opts.output or final / 'EDO-D17-4K60-BGM.mp4').absolute()
    if output.suffix.lower() != '.mp4' or os.path.lexists(output):
        parser.error(f'Choose a new MP4 path using --output. Existing files are preserved: {output}')
    with TemporaryDirectory(dir=output.parent, prefix='.mix-') as tmp:
        original = Path.cwd()
        try:
            os.chdir(tmp)
            if opts.standard:
                standard(video, music)
            else:
                exact(final, music)
            # Publication is atomic and fails if another process just created output.
            os.link('muxed.mp4', output)
        finally:
            os.chdir(original)
    print(output)


if __name__ == '__main__':
    main()
