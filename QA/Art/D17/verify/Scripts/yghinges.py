"""Yagyu pivot animation and camera sweeps, in the same solar phase as the renderer."""
from math import ceil, radians, sqrt
from typing import NamedTuple

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


class Leaf(NamedTuple):
    hinge: tuple
    swing: float          # signed degrees about +Z, closed to open
    phase: tuple          # solar seconds, not film time


GATE = (104.42076, 104.728874)
from emb_motion30 import OPEN
LEAVES = {
    **{f'SM_EM30_{i:02d}':Leaf((0,0,0),spec[2],(-2,i)) for i,spec in enumerate(OPEN)},
    'SM_HF_Door_L': Leaf((-1.32,0,.72),85,(2044,2997)),
    'SM_HF_Door_R': Leaf((1.32,0,.72),-85,(2044,2997)),
    'SM_YG_Portal_LeafL': Leaf((-2.5, .064, 0), 70, GATE),
    'SM_YG_Portal_LeafR': Leaf((2.5, .064, 0), -70, GATE),
    **{f'SM_YGWashroom_Door_{i+1:02d}':Leaf((-2.544+1.72*i,3.205,0),96,(-1,i)) for i in range(4)},
}


def master_phase():
    """Recreate pacing.save then ygwalk.solar, including both float32 round trips."""
    import pacing
    import ygwalk
    x = np.arange(1, pacing.FRAMES+1)
    original = pacing.short((x-1)/30).astype('<f4')
    return np.interp(np.interp(x, ygwalk.dst, ygwalk.src), x, original).astype('<f4')


def angles(spec, phase):
    if spec.phase[0]==-2:
        from pathlib import Path
        return np.fromfile(Path(__file__).resolve().parents[2]/'Cache/embassy.dat','<f4').reshape(-1,8)[:,spec.phase[1]]
    if spec.phase[0]==-1:
        from pathlib import Path
        return np.fromfile(Path(__file__).resolve().parents[2]/'Cache/stalls.dat','<f4').reshape(-1,4)[:,spec.phase[1]]
    if spec.phase[0]==2044:
        from pathlib import Path
        return radians(spec.swing)*np.fromfile(Path(__file__).resolve().parents[2]/'Cache/club.dat','f')
    start, stop = np.asarray(spec.phase, dtype='<f4')
    u = np.clip((phase-start)/(stop-start), 0., 1.)
    return radians(spec.swing)*u*u*(3.-2.*u)


def attach(group):
    """Move the object origins to the pintles, then bake one Z track per leaf."""
    phase = master_phase()
    frames = np.arange(1, len(phase)+1)
    objects = {o.data.name: o for o in group.objects if o.type == 'MESH'}
    for name, spec in LEAVES.items():
        ob = objects[name]
        if ob.get('yg_hinged'):
            continue
        # The modelling scripts pose each leaf fully open in building coordinates.
        # Bring its vertices back to closed, keeping small local coordinates.
        pivot = Vector(spec.hinge)
        basis = ob.matrix_world.copy()
        local = Matrix.Rotation(-radians(spec.swing), 4, 'Z') @ Matrix.Translation(-pivot)
        ob.data.transform(local)
        ob.data.update()
        ob.rotation_mode = 'XYZ'
        ob.matrix_world = basis @ Matrix.Translation(pivot)
        ob['yg_hinged'] = True
        ob['yg_swing_degrees'] = spec.swing
        ob['yg_solar_seconds'] = spec.phase
        ob.keyframe_insert(data_path='rotation_euler', index=2, frame=1)
        anim = ob.animation_data
        bag = anim.action.layers[0].strips[0].channelbag(anim.action_slot)
        fc = bag.fcurves.find('rotation_euler', index=2)
        track = ob.rotation_euler.z + angles(spec, phase)
        fc.keyframe_points.add(len(phase)-1)
        fc.keyframe_points.foreach_set('co', np.column_stack((frames, track)).astype('f').ravel())
        for point in fc.keyframe_points:
            point.interpolation = 'LINEAR'
        fc.update()


def sweep(ob, scene, low, high, corners, phase, near, hits):
    """Cast camera rays in each rotating leaf's local frame, including subframes."""
    name = ob.data.name
    if not ob.get('yg_hinged'):
        raise ValueError(f'{name} has no pivot bake. Assemble with yghinges.attach first.')
    matrix = ob.matrix_world.copy()  # scene at frame 1
    pivot = np.array(matrix.translation)
    inv = matrix.to_3x3().inverted()
    angles_at = angles(LEAVES[name], phase).astype(float)
    # A swept cylinder covers all intermediate angles, including wide door arcs.
    bounds = np.asarray(ob.bound_box)
    radius = np.linalg.norm(bounds[:, :2], axis=1).max()
    lower = pivot + [-radius, -radius, bounds[:, 2].min()]
    upper = pivot + [radius, radius, bounds[:, 2].max()]
    candidates = np.flatnonzero(((low <= upper) & (high >= lower)).all(axis=1))
    bvh = BVHTree.FromObject(ob, scene.view_layers[0].depsgraph)
    count = 0

    def segment(a, b):
        nonlocal count
        d = b-a
        if d.length < 1e-8:
            return None
        count += 1
        depth = bvh.ray_cast(a, d.normalized(), d.length+1e-5)[3]
        return None if depth is None else min(1., depth/d.length)

    for idx in candidates:
        last = min(idx+1, len(phase)-1)
        # Interpolate angles just as the Blender linear keys do. The second
        # derivative of R(-angle)*(camera-pivot) is bounded by r*w² + 2*v*w.
        # Subdivide until the chord error of every probe is below 0.05 mm.
        a = np.array([path[idx] for path in corners]) - pivot
        b = np.array([path[last] for path in corners]) - pivot
        delta = angles_at[last]-angles_at[idx]
        speed = np.linalg.norm((b-a)[:, :2], axis=1).max()
        r = np.linalg.norm(np.vstack((a, b))[:, :2], axis=1).max()
        n = max(1, ceil(sqrt((r*delta**2+2*speed*abs(delta))/(8*.00005))))
        previous = None
        for step in range(n+1):
            t = step/n
            world = a+t*(b-a)
            inverse = inv @ Matrix.Rotation(-angles_at[idx]-delta*t, 3, 'Z')
            probes = [inverse @ Vector(x) for x in world]
            if step == 0:
                dst = bvh.find_nearest(probes[0], .45)[3]
                if dst is not None:
                    near[idx] = min(near[idx], dst)
            contact = None
            if previous is not None:
                for j, (src, dst) in enumerate(zip(previous, probes)):
                    f = segment(src, dst)
                    if f is not None:
                        at = (step-1+f)/n
                        contact = (at, j, a[j]+at*(b[j]-a[j]))
                        break
            if contact is None:
                for j in range(1, 5):
                    f = segment(probes[0], probes[j])
                    if f is not None:
                        contact = (t, 4+j, world[0]+f*(world[j]-world[0]))
                        break
            if contact is not None:
                at, ray, position = contact
                hits.append((int(idx+1), round(float(idx+at)/60, 4), ob.name, ray,
                             *np.round(position+pivot, 4).tolist()))
                break
            previous = probes
    return count
