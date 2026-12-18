"""Lossless 115-frame hold for the last shot in D17. Only the new samples use P-skip."""
import struct, re, subprocess, hashlib, sys
from pathlib import Path
if not __debug__:
    sys.exit("Checks must be enabled. Run without -O.")
final=Path(sys.argv[1])
source = (final / 'Parts/22159-22429.mp4').read_bytes()
assert hashlib.sha256(source).hexdigest()=='e6f38d3b1ec1e1173694d79c52a28567cc711d75d4508c43bcee1c75486627ef'
def boxes(b):
    pos=0
    while pos<len(b):
        size,t=struct.unpack_from('>I4s',b,pos)
        assert size>=8 and pos+size<=len(b)
        yield t,b[pos+8:pos+size]
        pos+=size
def u(*args): return struct.pack('>'+'I'*len(args),*args)
def box(t,b): return u(len(b)+8)+t+b
src=dict(boxes(source))
ftyp=box(b'ftyp',src[b'ftyp'])
# x264 P-skip slice payload for 240 x 135 macroblocks, CABAC 0, QP 18.
subprocess.run([
    'ffmpeg','-nostdin','-v','error','-xerror','-n','-f','lavfi','-i',
    'color=c=black:s=3840x2160:r=60:d=0.1','-frames:v','3','-c:v','libx264',
    '-preset','fast','-threads','4','-qp','18','-x264-params',
    'bframes=0:ref=1:weightp=0:scenecut=0','-pix_fmt','yuv420p',
    '-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709',
    '-f','h264','skip.h264'
],check=True)
template=[s for s in re.split(b'\x00\x00\x00?\x01',Path('skip.h264').read_bytes()) if s and s[0]&31==1]
assert len(template)==2 and template[0][4:-1]==template[1][4:-1]
def repeat(i):
    # Reference the preceding P in the original D17 SPS/PPS, disable deblocking.
    bits='01000001'+'1'+'00110'+'1'+f'{(i-1)%16:04b}{(60+2*i)%64:06b}'+'11'+'0'+'11'+'00'+'0'+'1'+'0001010'+'010'
    bits+='1'*(-len(bits)%8)
    nal=int(bits,2).to_bytes(len(bits)//8,'big')+template[-1][4:]
    return u(len(nal))+nal
hold=[repeat(i) for i in range(1,116)]
N=271+len(hold)
ms=(N*1000+59)//60
def patch(t,b):
    if t in b'moov trak mdia minf stbl edts'.split(): return b''.join(box(k,patch(k,v)) for k,v in boxes(b))
    if t in (b'mvhd',b'tkhd',b'mdhd',b'elst'):
        p={b'mvhd':16,b'tkhd':20,b'mdhd':16,b'elst':8}[t]
        assert b[0]==0
        return b[:p]+u(N*1000 if t==b'mdhd' else ms)+b[p+4:]
    if t==b'stsz':
        assert b[:12]==u(0,0,271) and sum(struct.unpack('>271I',b[12:]))==len(src[b'mdat'])
        return u(0,0,N)+b[12:]+u(*map(len,hold))
    if t==b'stsc': return u(0,1,1,N,1)
    if t==b'stco': return u(0,1,len(ftyp)+8)
    if t==b'stts': return u(0,1,N,1000)
    if t==b'ctts': return u(0,struct.unpack_from('>I',b,4)[0]+1)+b[8:]+u(len(hold),2000)
    return b
Path('endpiece.mp4').write_bytes(ftyp+box(b'mdat',src[b'mdat']+b''.join(hold))+box(b'moov',patch(b'moov',src[b'moov'])))
subprocess.run('ffmpeg -n -nostdin -v error -xerror -i endpiece.mp4 -map 0:v -fps_mode passthrough -f framecrc endpiece.crc'.split(),check=True)
crcs=[line.split()[-1] for line in Path('endpiece.crc').read_text().splitlines() if not line.startswith('#')]

assert len(crcs)==N and set(crcs[270:])=={'0xb15cd53a'}
