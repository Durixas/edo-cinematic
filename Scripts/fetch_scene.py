"""Restore the unmodified, editable Blender scene. Never overwrite local edits."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys

URL = 'https://github.com/Durixas/edo-cinematic/releases/download/d17-scene-v1/Edo-D17.blend'
SHA256 = 'a72d5c3d89a2723ac291384834bb04524355b4fafb6f42138976c7306c9f2404'
SIZE = 1248934258
SCENE = Path(__file__).resolve().parents[1] / 'BlenderSource' / 'Edo-D17.blend'

def check(path):
    if path.stat().st_size != SIZE:
        return False
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest() == SHA256

def main():
    SCENE.parent.mkdir(parents=True, exist_ok=True)
    if SCENE.exists():
        if not check(SCENE):
            sys.exit(f'Local scene differs from the release. Preserved {SCENE}.')
    else:
        tmp = SCENE.with_suffix('.blend.partial')
        if not tmp.exists() or tmp.stat().st_size < SIZE:
            subprocess.run(['curl', '--fail', '--location', '--retry', '4', '--continue-at', '-',
                            '--proto', '=https', '--output', str(tmp), URL], check=True)
        if not check(tmp):
            sys.exit(f'Incomplete or mismatched download. Inspect {tmp} before retrying.')
        os.link(tmp, SCENE)  # Atomic and fails safely if another editor created the file.
        tmp.unlink()
    print('SHA-256 OK', SCENE)

if __name__ == '__main__':
    main()
