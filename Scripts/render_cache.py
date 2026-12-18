"""Lossless vertex and per-instance transforms for Blender's offscreen NPR pass."""
import bpy,numpy as np,struct,json,os
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
s=bpy.context.scene
catalog={};s.frame_set(1)
for obj in s.objects:
    if obj.type=='MESH' and not obj.hide_render:
        catalog.setdefault(obj.data,[]).append(obj)
mat=json.loads((root/'Scripts/Materials.json').read_text())
for path in sorted((root/'Scripts').glob('*_materials.json')):mat.update(json.loads(path.read_text()))
def fetch(xs,k,n=1,typ='f'):
    out=np.empty(len(xs)*n,typ)
    xs.foreach_get(k,out)
    return out.reshape(-1,n) if n!=1 else out
def props(m,name):
    if name=='SM_ArtC08Relief':
        # World-space relief and grove shading are isolated from office paints
        # that also use MistHill. Keep diagnostic colour and roughness intact.
        code={'CedarHill':60,'MistHill':61,'HazePeak':62,'Moss':63,'Jade':63,'PineShadow':63,'Leaf':64}
        vals=mat[m.name]
        col=np.array(vals['color'])
        col=np.where(col>.00313,1.055*col**(1/2.4)-.055,12.92*col)
        return [*col,code[m.name[2:]],0.,vals['roughness']]
    if m.name=='M_ArtOlive':return [.400,.466,.364,4,0.,.84]
    if name.startswith(('SM_ArtSoft','SM_ArtB11Furn')) and m.name in ('M_OfficeBlue','M_OfficePlum'):
        return [*( (.263,.416,.59) if m.name=='M_OfficeBlue' else (.403,.268,.368) ),59,0.,.95]
    if name.startswith('SM_ArtNightStair') and m.name in ('M_Paver','M_OchreStone'):
        col=(.685,.612,.549) if m.name=='M_Paver' else (.748,.66,.482)
        return [*col,58,0.,.75]
    if (name.startswith('SM_ArtNightLamp') and m.name in ('M_Light','M_WarmWindow')) or (name.startswith('SM_ArtD06Chain') and m.name in ('M_Light','M_Parchment')):
        return [1.,.32 if m.name=='M_Light' else .65,.08,52,.6,.52]
    if name=='SM_HP21_WardStudy':
        custom={'M_HPChrome':41,'M_HPSteel':42,'M_HPPink':43,'M_HPFold':44,'M_HPSheet':45,'M_HPSilk':46,'M_HPLinen':47,'M_HPMaple':48,'M_HPBirch':48,'M_HPPorcelain':49,'M_HPBottle':50,'M_HPHoney':51}.get(m.name)
        if custom:return [.78,.81,.82,custom,0,.24]
    if m.name=='M_MeetingPaperReverse':return [.79,.713,.566,5,0,.81]
    if name=='SM_HP21_RoofLegend' and m.name=='M_HPSilk':return [.743,.799,.838,0,0,.68]
    if name in ('SM_HP21_Envelope','SM_HP21_Canopy','SM_HP21_TransferExit') and m.name in ('M_HPGlass','M_HPGlint'):
        return [.199,.324,.39,32,0,.13] if m.name=='M_HPGlass' else [.28,.423,.498,32,0,.13]
    if name=='SM_ST_Garden' and m.name in ('M_STPond','M_STDeep'):return [.17,.389,.39,33,0,.2]
    if name=='SM_HP21_Coffers' and m.name in ('M_HPTile','M_HPBlue','M_HPSeam'):
        return [.463,.454,.604,31,0,.52]
    if name=='SM_HP21_WardGlass':return [.491,.618,.716,14,0,.13]
    if m.name=='M_ECGlass':return [.574,.832,.94,14,0,.08]
    vals=mat[m.name]
    col=np.array(vals['color'])
    col=np.where(col>.00313,1.055*col**(1/2.4)-.055,12.92*col)
    kind=[None,'grain','stone','earth','lime','weave'].index(vals['texture'])
    if m.name in ['M_Leaf','M_Moss','M_Jade','M_Petal','M_Peach','M_Sakura','M_Lime']:kind=6
    if m.name in ['M_Glass','M_OfficeGlass','M_AeroSilver','M_AeroBlue','M_Steel']:kind=7
    k=m.name
    if k.startswith('M_HI'):
        kind=21 if k.startswith(('M_HITile','M_HISlab')) else 22 if k.startswith(('M_HIGold','M_HIBrass')) else 23 if k.startswith('M_HILux') else 24 if k.startswith('M_HIVelvet') else 20
    if k in ('M_HFLamp','M_HFCold'):kind=28
    if k=='M_HFRing':kind=25
    if k in ('M_HFGold','M_HFLustre','M_HFShadowGold'):kind=26
    if k in ('M_HFBulb','M_HFNeon'):kind=27
    if k.startswith('M_MPLeaf') or k in ('M_STLeaf','M_STJade','M_STFoliage'):kind=13
    if name in ('SM_Hall32_Bronze','SM_Hall32_Robe') and k in ('M_Iron','M_Slate'):kind=34 if k=='M_Slate' else 35
    if name=='SM_Hall32_Seating' and k in ('M_HallGlaze','M_HallRim','M_HallTea'):kind=36
    if m.name=='M_YGWashGlass':kind=17
    if m.name=='M_YGMirror':kind=15
    if name.startswith('SM_YGWashroom_'):
        if m.name=='M_YGFrame':kind=7
        if m.name in ('M_YGCeramic','M_YGEnamel'):kind=16
    if m.name=='M_Glass' and name=='SM_Delta':kind=8
    if m.name in ['M_CedarHill','M_MistHill','M_HazePeak']:kind=9
    if name=='SM_YoshiNeon' and m.name in ('M_Teal','M_OfficePlum','M_Ion','M_Petal','M_SunPaper','M_CoolPaper'):
        tone={'M_Teal':(.069,.744,.714),'M_OfficePlum':(.835,.252,.609),'M_Ion':(.49,.996,.82),'M_Petal':(1.,.673,.864),'M_SunPaper':(1.,.89,.215),'M_CoolPaper':(.889,.995,1.)}
        return [*tone[m.name],10,.62,.32]
    if name.startswith(('SM_QuarterUpper','SM_QuarterOuter','SM_ArtD06Chain')) and vals['emission']>.1 and m.name!='M_WarmWindow':
        return [*col,11,vals['emission'],.53]
    if name.startswith(('SM_BackLantern','SM_NeonTeahouse','SM_QuarterOuter','SM_QuarterUpper','SM_ArtD06Chain','SM_ArtD06Wing')) and (vals['emission']>.28 or m.name=='M_Paper'):
        return [*col,12,max(.42,vals['emission']),.47]
    if (name.startswith(('SM_Avenue','SM_ArtD03NurseryElm','SM_ArtD03NurseryPine','SM_ArtD04GardenFall','SM_ArtD04GardenMaple','SM_ArtD04GardenElm')) and m.name not in ('M_Bark','M_BarkDark','M_BarkLight')) or (name.startswith(('SM_Crown','SM_ArtC11VergeGrove','SM_ArtC11VergeSpray','SM_ArtD03VergeGrove')) and kind==6):
        return [*col,13,0,.72]
    rough=vals['roughness']
    if name.startswith(('SM_Art','SM_ST_Gates','SM_ST_Training','SM_ST_Vestibule','SM_HP21_Canopy','SM_HP21_Envelope')):
        if name in ('SM_ArtStreet_Interior','SM_ArtSoft_Interior','SM_ArtB11FurnInterior') and k in ('M_Teal','M_Cream','M_Jade'):
            kind,rough=54,.2
        elif k=='M_STPearl':kind,rough=55,.32
        elif k in ('M_HPSash','M_HPBronze'):kind,rough=56,.43
        elif name=='SM_ST_Training' and k in ('M_STIndigo','M_STIron'):kind,rough=57,.31
        elif k in ('M_STIron','M_STSteel','M_STBronze','M_HPChrome','M_HPFrame','M_Iron','M_Brass','M_Steel','M_Copper','M_HPSteel','M_Bronze'):
            kind,rough=53,.23 if k in ('M_Brass','M_HPChrome','M_STBronze') else .38
        elif k in ('M_HPPorcelain','M_Porcelain','M_Enamel','M_Bottle','M_Glaze','M_HallGlaze','M_HallRim','M_Ceramic','M_OfficeGlass'):
            kind,rough=54,.23
        elif kind==1:rough=.46 if k in ('M_Walnut','M_Cherry','M_BarkDark','M_STCedar') else .61
        elif kind==2:rough=.78
        elif kind==5 or k=='M_STIndigo':kind,rough=5,.91
        elif 'Tile' in k:rough=.54
    return [*col,kind,vals['emission'],rough]
def save(fp):
    fp.write(struct.pack('I',len(catalog)))
    total=0
    for m,objs in catalog.items():
        m.calc_loop_triangles()
        verts=fetch(m.vertices,'co',3)[fetch(m.loops,'vertex_index',1,'i')]
        pid=np.repeat(np.arange(len(m.polygons)),fetch(m.polygons,'loop_total',1,'i'))
        norm=fetch(m.polygons,'normal',3)[pid]
        if m.name in ('SM_HP21_WardStudy','SM_HQNeighbourGradeB9','SM_MoonBronze','SM_MP_Discards') or m.name.startswith(('SM_Art','SM_ST_Gates','SM_ST_Training','SM_ST_Vestibule','SM_HP21_Canopy','SM_HF_Wing_','SM_Hall32','SM_Grave32_','SM_Dojo32_','SM_Meeting')):
            norm=fetch(m.corner_normals,'vector',3)
        uv=fetch(m.uv_layers.active.data,'uv',2)
        lut=np.array([props(x,m.name) for x in m.materials],'f')
        info=lut[fetch(m.polygons,'material_index',1,'i')[pid]]
        indices=fetch(m.loop_triangles,'loops',3,'i')
        data=np.column_stack([verts,norm,uv,info]).astype('f')
        assert data.shape[1]==14 and np.isfinite(data).all(),m.name
        # Preserve the shadow-cascade exclusion of the distant shell.
        key='SM_Foothills' if m.name=='SM_ArtC08Relief' else m.name
        fp.write(struct.pack('64sIII',key.encode(),len(data),indices.size,len(objs)))
        fp.write(data.tobytes());fp.write(indices.tobytes())
        for obj in objs:
            matrix=obj.matrix_world
            bounds=np.array([list(matrix@Vector(p)) for p in obj.bound_box])
            lo,hi=bounds.min(0),bounds.max(0)
            rows=np.array(matrix)[:3]
            fp.write(np.r_[rows.ravel(),(lo+hi)*.5,(hi-lo)*.5].astype('f').tobytes())
        total+=len(objs)*len(indices)
    lights=[o for o in s.objects if o.type=='LIGHT' and o.data.type=='POINT' and not o.hide_render]
    fp.write(struct.pack('I',len(lights)))
    for o in lights:fp.write(struct.pack('8f',*o.location,o.data.energy,*o.data.color,o.data.shadow_soft_size*(-1 if o.get("baked_volume") else 1)))
    print(len(catalog),'prototypes',total,'triangles',len(lights),'point lights',fp.tell(),'cache bytes')
with open(Path(os.getenv('CACHE_DIR',root/'QA'))/'scene.bin','wb') as fp: save(fp)

