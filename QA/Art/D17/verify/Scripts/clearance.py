"""Broad-phase swept bounds, per-prototype BVH rays, 4 near-plane corners and centre, continuous tracks."""
import bpy,numpy as np,sys,json,os,csv
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'Scripts'))
import yghinges
s=bpy.context.scene
def test():
    C=np.fromfile(root.parent/'Cache/camera.dat',dtype='f').reshape(-1,7).astype(float)
    frames=len(C);p=C[:,:3].copy();forward=C[:,3:6].copy()
    w=np.cross(forward,[0,0,1]);w/=np.linalg.norm(w,axis=1)[:,None]
    u=np.cross(w,forward)
    corners=[p]+[p+.042*(forward+18/C[:,6,None]*(i*w+j*.5625*u)) for i,j in [(-1,-1),(-1,1),(1,1),(1,-1)]]
    hits=[]
    near=np.full(frames,10.)
    low=np.minimum(p,np.roll(p,-1,0))-.45;high=np.maximum(p,np.roll(p,-1,0))+.45
    low[-1]=p[-1]-.45;high[-1]=p[-1]+.45
    s.frame_set(1)
    cover=np.fromfile(root.parent/'Cache/cover.dat',dtype='f')
    air=np.fromfile(root.parent/'Cache/air.dat',dtype='f').reshape(frames,18,4)
    phase=np.fromfile(root.parent/'Cache/solar.dat',dtype='<f4')[:frames]
    if len(phase)!=frames or not np.isfinite(phase).all():
        raise ValueError('Missing or invalid solar phase samples for hinge motion')
    still=np.zeros_like(p)
    east=still.copy();east[:,0]=cover
    west=-east
    cache={};count=0;hinges={}
    for o in s.objects:
        if o.type!='MESH' or o.hide_render: continue
        model=o.data
        if model.name in yghinges.LEAVES:
            spec=yghinges.LEAVES[model.name]
            rays=yghinges.sweep(o,s,low,high,corners,phase,near,hits)
            hinges[model.name]=dict(pivot_xyz=list(o.location),swing_deg=spec.swing,
                phase_s=spec.phase,frames=(np.searchsorted(phase,np.asarray(spec.phase,'f'))+1).tolist(),
                rays_after_culling=rays)
            if model.name.startswith('SM_HF_Door'):
                hinges[model.name].update(phase_s=None,frames=np.rint(np.interp([[2044,2085],[2150,2196],[2844,2891],[2954,2997]],np.loadtxt(root.parent/"Cache/clock16.csv"),np.arange(1,frames+1))).astype(int).tolist())
            if model.name.startswith(('SM_YGWashroom_Door','SM_EM30_')):
                track=np.abs(yghinges.angles(spec,phase))
                hinges[model.name].update(phase_s=None,frames=[int(np.argmax(track>0)+1),int(np.argmax(track)+1)],swing_deg=round(float(np.degrees(track.max())),3))
            count+=rays
            continue
        matrix=o.matrix_world.copy()
        if model.name.startswith('SM_Cloud16_'):
            j=int(model.name[-2:])
            radius=max((matrix.to_3x3()@Vector(pt)).length for pt in o.bound_box)
            assert np.linalg.norm(air[:,j,:3]-p,axis=1).min()>radius+10
            continue
        dynamic=False
        bounds=np.array([list(matrix@Vector(v)) for v in o.bound_box])
        b0,b1=bounds.min(axis=0),bounds.max(axis=0)
        step=air if dynamic else east if model.name=='SM_YR_Cover_East' else west if model.name=='SM_YR_Cover_West' else still
        if step is not still:b0+=step.min(0);b1+=step.max(0)
        cand=np.where(((low<=b1)&(high>=b0)).all(axis=1))[0]
        if len(cand)==0:continue
        if model.name not in cache:
            cache[model.name]=BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get())
        bvh=cache[model.name];inv=matrix.inverted()
        for idx in cand:
            a=inv@Vector(p[idx]-step[idx])
            dst=bvh.find_nearest(a,.45)[3]
            if dst is not None:near[idx]=min(near[idx],dst)
            if idx+1>=frames:continue
            for j,track in enumerate(corners):
                base=inv@Vector(track[idx]-step[idx]); end=inv@Vector(track[idx+1]-step[idx+1])
                v=end-base;length=v.length
                point,n,face,depth=bvh.ray_cast(base,v.normalized(),length+.0001)
                count+=1
                if point is not None:
                    hits.append((int(idx+1),round(float(idx)/60,4),o.name,j,*[round(x,4) for x in matrix@point+Vector(step[idx])]))
                    break
            if dst is not None and dst<.16:
                for j,track in enumerate(corners[1:]):
                    v=inv@Vector(track[idx]-step[idx])-a
                    if bvh.ray_cast(a,v.normalized(),v.length)[0] is not None:
                        hits.append((int(idx+1),round(float(idx)/60,4),o.name,5+j,*p[idx].tolist()))
                        break
    s.frame_set(1)
    hits.sort()
    report={'frames':frames,'hinge_sweeps':hinges,'segments_tested_after_culling':count,'collisions':len(hits),'nearest_at_frame_m':float(min(near)),'points_nearer_than_15cm':int(sum(near<.15)),'near_frame':int(near.argmin()+1),'hits':hits}
    (root/'clearance.json').write_text(json.dumps(report,indent=1))
    with (root/'clearance.csv').open('w') as f:
        out=csv.writer(f);out.writerow(['frame','distance_capped_at_0.45m']);out.writerows((i+1,round(min(.45,x),5)) for i,x in enumerate(near))
    print('BVH',report['segments_tested_after_culling'],'hits',len(hits),'min',near.min(),near.argmin()+1,flush=True)
    for r in hits[:40]:print('HIT',r,flush=True)
    assert not hits, hits[:3]
test()

