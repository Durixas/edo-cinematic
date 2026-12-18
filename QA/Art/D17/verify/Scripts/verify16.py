"""Audit authored animation curves after re-opening the saved project with factory settings."""
from pathlib import Path
import bpy,sys,numpy as np,json
s=bpy.context.scene
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'Scripts'))
import yghinges
qa=root.parent/'Cache';r=json.loads((root.parent/'ROUTE.json').read_text())
N=len(r['frames']);assert (s.frame_start,s.frame_end,s.render.fps)==(1,N,60)
def data(name):return np.fromfile(qa/(name+'.dat'),'<f4')
solar=data('solar');cover=data('cover');doors=data('club')
air=data('air').reshape(N,18,4);frames=np.arange(1,N+1)
audit={}
def verify(block,field,k,expected,offset=False):
 a=block.animation_data
 fc=a.action.layers[0].strips[0].channelbag(a.action_slot).fcurves.find(field,index=k)
 assert len(fc.keyframe_points)==N
 c=np.empty(N*2,'f');fc.keyframe_points.foreach_get('co',c);x,y=c.reshape(N,2).T
 assert np.array_equal(x,frames)
 err=np.max(np.abs(y.astype(float)-expected-(float(y[0])-float(expected[0]) if offset else 0)))
 audit[f'{block.name}.{field}.{k}']=round(float(err),8)
 assert err<.0002,(block.name,field,k,err)
for field,key in [('location','world_xyz'),('rotation_quaternion','rotation_wxyz')]:
 for i,row in enumerate(np.array([p[key] for p in r['frames']]).T):verify(s.camera,field,i,row)
verify(s.camera.data,'lens',0,np.array([p['lens_mm'] for p in r['frames']]))
for i,name in json.loads((qa/'air_objects.json').read_text()).items():
 obj=s.objects[name];track=air[:,int(i),:]
 for k in range(3):verify(obj,'location',k,track[:,k])
 verify(obj,'rotation_euler',2,track[:,3])
for obj in s.objects:
 if obj.type!='MESH' or obj.hide_render: continue
 name=obj.data.name
 if name in yghinges.LEAVES:
  spec=yghinges.LEAVES[name]
  verify(obj,'rotation_euler',2,yghinges.angles(spec,solar),True)
 if name.startswith('SM_YR_Cover_'):
  verify(obj,'location',0,cover*(1 if name.endswith('East') else -1),True)
assert len(audit)==98,len(audit)
assert len(s.timeline_markers)==len(r['events'])
assert all(doors[i-1]>.99 for i in [e['frame'] for e in r['events'] if e['label'] in ['TAKAMAGAHARA/Threshold','TAKAMAGAHARA/Exit']])
missing=[a.name for a in bpy.data.images if a.source=='FILE' and a.filepath and not a.packed_file and not Path(bpy.path.abspath(a.filepath)).is_file()]
print('Baked channels',len(audit),'samples',N*len(audit),'max error',max(audit.values()),'external images missing',missing)
(root/'reopen.json').write_text(json.dumps({'frames':N,'channels':len(audit),'checked':N*len(audit),'missing_files':missing,'maximum_error':max(audit.values()),'absolute_error':audit},indent=2))


assert not missing, missing
