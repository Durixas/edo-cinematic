from pathlib import Path
import json,subprocess as sp
import sys
if not __debug__:
    sys.exit("Checks must be enabled. Run without -O.")
final=Path(sys.argv[1])
src=final/'EDO-D17-4K60.mp4'
out=Path('muxed.mp4')
music=Path('fast3.m4a')
def probe(path,*opts):
    return json.loads(sp.check_output(['ffprobe','-v','error',*opts,'-of','json',path]))
def packets(path,stream):
    return probe(path,'-select_streams',stream,'-show_packets','-show_entries','packet=pts,dts,duration,size,pos')['packets']
def compare(old,new,stream,sz):
    a=packets(old,stream)
    b=packets(new,stream)
    assert len(b)==sz and len(a)<=len(b)
    if stream=='v:0':
        assert len(a)==22429
        assert sorted(p['pts'] for p in b)==list(range(0,22544000,1000))
        assert all((i-2)*1000==p['dts'] and p['duration']==1000 for i,p in enumerate(b))
    else:
        assert len(a)==len(b)
        assert b[-1]['pts']+b[-1]['duration']==16569840
    with old.open('rb') as f,new.open('rb') as g:
        for i,(p,q) in enumerate(zip(a,b)):
            assert all(p[k]==q[k] for k in ('pts','dts','duration','size')),(i,p,q)
            f.seek(int(p['pos']))
            g.seek(int(q['pos']))
            assert f.read(int(p['size']))==g.read(int(q['size'])),(i,p,q)
    print(stream,len(a),'packets match byte for byte, including timestamps.',flush=True)
    return len(a)
info=probe(out,'-show_streams','-show_format')
v,a=info['streams']
assert (v['width'],v['height'],v['avg_frame_rate'],v['time_base'],v['duration_ts'])==(3840,2160,'60/1','1/60000',22544000)
assert (a['sample_rate'],a['channels'],a['duration_ts'])==('44100',2,16569840)
assert a['start_pts']==v['start_pts']==0
assert 44100*v['duration_ts']==60000*a['duration_ts']
info['matched_audio']=compare(music,out,'a:0',int(a['nb_frames']))
info['matched_video']=compare(src,out,'v:0',22544)
crc=sp.check_output(['ffmpeg','-v','error','-xerror','-nostdin','-ss','372','-i',out,'-map','0:v:0','-fps_mode','passthrough','-f','framecrc','-'],text=True)
crcs=[line.split()[-1] for line in crc.splitlines() if not line.startswith('#')]
original=json.loads((final / 'Checks/22159-22429.json').read_text())['framecrc']
assert len(crcs)==224 and crcs==original[-109:]+115*[original[-1]]
info.update(held_crc=crcs[-1],identical_added_frames=115)

print('Verified hold frames and duration',info['format']['duration'])
