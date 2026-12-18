"""Command line entry points for the D17 production tree. Linux, Python 3.11+."""
import argparse
import csv
import hashlib
import os
from pathlib import Path
import subprocess as sp
import sys
import tempfile

from fetch_scene import SCENE, main as fetch

ROOT = Path(__file__).resolve().parents[1]
D = ROOT / 'QA/Art/D17'
CACHE = D / 'Cache'
RENDER = D / 'Render'
GOLDEN = '6d823d8ba7ddf2f8ddf0160064088dd4555e61367d97f7b287c263ff6fb737a6'
BLENDER = os.environ.get('BLENDER', 'blender')


def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def compile_renderer():
    dest = RENDER / 'renderer'
    tmp = dest.with_suffix('.tmp')
    sp.run([os.getenv('CXX', 'g++'), '-std=c++17', '-O3', D / 'Build/offscreen.cpp',
            '-o', tmp, '-lGL', '-lX11', '-lpng', '-pthread'], check=True)
    tmp.replace(dest)


def blender(script, **env):
    if not SCENE.exists():
        sys.exit('Run python3 Scripts/fetch_scene.py first.')
    sp.run([BLENDER, '-b', '-t', os.getenv('EDO_THREADS', '12'), '--factory-startup',
            '--disable-autoexec', SCENE, '--python-exit-code', '1', '--python', script],
           env=dict(os.environ, **env), cwd=ROOT, check=True)


def export(baseline):
    if baseline:
        fetch()
    # A failed Blender run must leave the last successful scene available.
    with tempfile.TemporaryDirectory(dir=CACHE) as folder:
        blender(ROOT / 'Scripts/render_cache.py', CACHE_DIR=folder)
        scene = Path(folder) / 'scene.bin'
        digest = sha(scene)
        if baseline and digest != GOLDEN:
            sys.exit(f'Export differs from D17: {digest}. Use Blender 5.0.0 with the unmodified materials.')
        scene.replace(CACHE / 'scene.bin')
        stamp = Path(folder) / 'pilot.sha256'
        stamp.write_text(f'{digest}  QA/Art/D17/Cache/scene.bin\n')
        stamp.replace(D / 'pilot.sha256')
        print('scene.bin', digest, flush=True)


def render_options():
    if not (CACHE / 'scene.bin').exists() or not (RENDER / 'renderer').is_file():
        sys.exit('Run python3 Scripts/edo.py setup first.')
    output = ROOT / 'out'
    output.mkdir(exist_ok=True)
    env = dict(os.environ, CACHE_DIR=str(CACHE), ART_STUDY='1', ART_VIEW='beauty',
               AA='2', SHUTTER='0')
    for key in ('SCOUT', 'SECTION', 'DUSK', 'ART_MATERIAL', 'ART_GRAIN', 'NO_POND_MIRROR', 'NO_TRAIL'):
        env.pop(key, None)
    cmd = ['vglrun', '-d', 'egl'] if os.getenv('EDO_VGL') == '1' else []
    return cmd, output, env


def preview(first, last, width):
    if not 1 <= first <= last <= 22429:
        sys.exit('Give a first and last frame within 1..22429.')
    cmd, output, env = render_options()
    dest = output / f'preview-{first}-{last}-{width}.mp4'
    tmp = dest.with_suffix('.tmp.mp4')
    options = ['./renderer', str(width), 'npr', '-', f'{first}-{last}']
    with sp.Popen(cmd + options, cwd=RENDER, env=env, stdout=sp.PIPE) as renderer:
        try:
            sp.run(['ffmpeg', '-nostdin', '-y', '-v', 'error', '-xerror', '-f', 'rawvideo',
                    '-pixel_format', 'rgb24', '-s', f'{width}x{width*9//16}', '-framerate', '60',
                    '-i', 'pipe:0', '-vf', 'scale=out_color_matrix=bt709,format=yuv420p',
                    '-c:v', 'libx264', '-threads', '10', '-preset', 'fast', '-crf', '13',
                    '-g', '60', '-colorspace', 'bt709', '-color_primaries', 'bt709',
                    '-color_trc', 'bt709', '-movflags', '+faststart', tmp],
                   stdin=renderer.stdout, check=True)
        finally:
            renderer.stdout.close()
        if renderer.wait():
            sys.exit('Preview renderer failed.')
    count = sp.check_output(['ffprobe','-v','error','-select_streams','v:0',
        '-show_entries','stream=nb_frames','-of','csv=p=0',tmp])
    if int(count) != last - first + 1:
        sys.exit('Incomplete preview.')
    tmp.replace(dest)
    print(dest)


def still(number, compare=False):
    if not 1 <= number <= 22429:
        sys.exit('Frame outside D17 timeline (1..22429).')
    cmd, output, env = render_options()
    sp.run(cmd + ['./renderer', '3840', 'npr', output, str(number)],
           cwd=RENDER, env=env, check=True)
    png = output / f'F{number:04}.png'
    print(png, flush=True)
    if compare:
        with (ROOT / 'Docs/frame_map.csv').open(encoding='utf-8-sig') as f:
            expected = next(row[1] for row in csv.reader(f) if row[0] == str(number))
        raw = sp.check_output(['ffmpeg', '-v', 'error', '-nostdin', '-i', png,
                               '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-'])
        actual = hashlib.sha256(raw).hexdigest()
        if len(raw) != 3840*2160*3 or actual != expected:
            sys.exit(f'Pixels differ. Inspect the PNG and GPU driver. Expected {expected}, got {actual}.')
        print('Exact D17 RGB24 match', actual)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['setup', 'compile', 'export', 'verify',
                                             'clearance', 'still', 'compare', 'preview'])
    parser.add_argument('frame', nargs='?', type=int, default=6796)
    parser.add_argument('last', nargs='?', type=int)
    parser.add_argument('--width', type=int, choices=[960, 1280, 1920], default=1920)
    args = parser.parse_args()
    if args.command == 'preview':
        if args.last is None:
            parser.error('preview requires first and last frame numbers')
        preview(args.frame, args.last, args.width)
    if args.command in ('setup', 'compile'):
        compile_renderer()
    if args.command in ('setup', 'export'):
        export(baseline=args.command == 'setup')
    if args.command in ('verify', 'clearance'):
        tool = 'verify16.py' if args.command == 'verify' else 'clearance.py'
        blender(D / 'verify/Scripts' / tool)
    if args.command in ('still', 'compare'):
        still(args.frame, args.command == 'compare')


if __name__ == '__main__':
    main()
