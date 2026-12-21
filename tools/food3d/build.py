import bpy, bmesh, math, json, sys, os
from mathutils import Vector, noise
argv = sys.argv[sys.argv.index('--') + 1:]
OUT = argv[0]; MODE = argv[1] if len(argv) > 1 else 'build'
TEX = OUT
bpy.ops.wm.read_factory_settings(use_empty=True)
TAU = math.tau

def catmull(pts, n):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = [Vector(p) for p in P[i - 1:i + 3]]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)))
    out.append(pts[-1])
    return out

def lathe(name, prof, N=64, ku=1.0, kv=None, disp=None, planar=None, squash=(1, 1)):
    """prof: list of (r,z). r==0 -> pole. UV u=angle*ku, v=arc length (scaled kv or normalized)."""
    L = [0.0]
    for i in range(1, len(prof)):
        L.append(L[-1] + math.dist(prof[i], prof[i - 1]))
    tot = L[-1]
    vv = [l * kv if kv else l / tot for l in L]
    verts = []; ring = []
    for (r, z) in prof:
        if r < 1e-6:
            ring.append([len(verts)]); verts.append((0, 0, z))
        else:
            idx = []
            for j in range(N):
                a = TAU * j / N
                idx.append(len(verts)); verts.append((r * math.cos(a) * squash[0], r * math.sin(a) * squash[1], z))
            ring.append(idx)
    faces = []; uvs = []
    for i in range(len(prof) - 1):
        A, B = ring[i], ring[i + 1]
        for j in range(N):
            j2 = (j + 1) % N
            u0, u1 = j / N * ku, (j + 1) / N * ku
            if len(A) == 1 and len(B) == 1: continue
            if len(A) == 1:
                faces.append((A[0], B[j], B[j2])); uvs.append(((u0 + u1) / 2, vv[i]), (u0, vv[i + 1]), (u1, vv[i + 1])) if False else uvs.append([((u0 + u1) / 2, vv[i]), (u0, vv[i + 1]), (u1, vv[i + 1])])
            elif len(B) == 1:
                faces.append((A[j], B[0], A[j2])); uvs.append([(u0, vv[i]), ((u0 + u1) / 2, vv[i + 1]), (u1, vv[i])])
            else:
                faces.append((A[j], B[j], B[j2], A[j2])); uvs.append([(u0, vv[i]), (u0, vv[i + 1]), (u1, vv[i + 1]), (u1, vv[i])])
    if disp:
        verts = [disp(Vector(v)) for v in verts]
    me = bpy.data.meshes.new(name)
    # faces wound so normals point outward (profile goes bottom->top on outside)
    me.from_pydata(verts, [], [tuple(reversed(f)) for f in faces])
    uvl = me.uv_layers.new(name='st')
    k = 0
    for poly, fuv in zip(me.polygons, uvs):
        fuv = list(reversed(fuv))
        for li, uv in zip(poly.loop_indices, fuv):
            if planar:
                co = me.vertices[me.loops[li].vertex_index].co
                uvl.data[li].uv = (co.x * planar + 0.5, co.y * planar + 0.5)
            else:
                uvl.data[li].uv = uv
    for p in me.polygons: p.use_smooth = True
    me.update()
    return me

def obj(name, me, mat, parent=None, loc=(0, 0, 0)):
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    if parent: o.parent = parent
    o['mat'] = mat
    return o

def nz(scale, amp, seed=0, along=None):
    def f(v):
        n = noise.noise((v * scale) + Vector((seed, seed * 2, seed * 3)))
        d = Vector((v.x, v.y, 0)) if along == 'radial' else v.copy()
        if d.length < 1e-6: return v
        return v + d.normalized() * n * amp
    return f

objs = {}
# ---------- bowl
def bowl_profile():
    P = [(0.0, 0.05), (0.40, 0.05), (0.42, 0.012), (0.44, 0.0), (0.49, 0.0), (0.515, 0.015), (0.53, 0.04)]
    marks = {'foot': len(P) - 1}
    for k in range(1, 25):
        t = k / 24
        P.append((0.53 + 0.725 * math.sin(t * math.pi / 2) ** 1.0, 0.04 + 0.70 * (1 - math.cos(t * math.pi / 2)) ** 0.92))
    marks['rim_out'] = len(P) - 1
    P += [(1.262, 0.752), (1.255, 0.765), (1.24, 0.766), (1.228, 0.752)]
    marks['lip'] = len(P) - 2
    for k in range(23, -1, -1):
        t = k / 24
        r = 1.225 * math.sin(t * math.pi / 2) ** 0.85
        P.append((r, 0.10 + 0.645 * (1 - math.cos(t * math.pi / 2)) ** 0.95))
    return P, marks
P, mk = bowl_profile()
L = [0.0]
for i in range(1, len(P)): L.append(L[-1] + math.dist(P[i], P[i - 1]))
T = L[-1]
f = lambda i: L[i] / T
reg = dict(foot=f(mk['foot']), rim=(f(mk['rim_out']) + f(mk['lip'] + 2)) / 2, rimw=(f(mk['lip'] + 2) - f(mk['rim_out'])) / 2 + 0.002,
           out_line=f(mk['rim_out']) - 0.055, in_line=f(mk['lip'] + 2) + 0.05, foot_line=f(mk['foot']) + 0.035)
open(os.path.join(OUT, 'bowl_regions.txt'), 'w').write(' '.join(f'{k}={v:.5f}' for k, v in reg.items()))
objs['bowl'] = obj('bowl', lathe('bowl', P, N=64), 'f_bowl')

# ---------- bun (rice)
prof = [(0.0, 0.0), (0.88, 0.0)]
for k in range(0, 21):
    t = k / 20
    prof.append((1.03 * math.cos(t * math.pi / 2) ** 0.55, 0.07 + 0.74 * math.sin(t * math.pi / 2) ** 0.9))
prof[-1] = (0.0, prof[-1][1])
objs['rice'] = obj('rice', lathe('rice', prof, N=72, disp=nz(1.6, 0.035, 3), planar=0.55), 'f_bun')

# ---------- egg
prof = []
for k in range(0, 33):
    t = math.pi * k / 32
    prof.append((0.30 * math.sin(t) * (1 + 0.10 * math.cos(t)), -0.39 * math.cos(t)))
prof[0] = (0.0, prof[0][1]); prof[-1] = (0.0, prof[-1][1])
objs['egg'] = obj('egg', lathe('egg', prof, N=64, ku=2.0, kv=1.4), 'f_egg')

# ---------- drumstick
ctrl = [(0.0, 0.44), (0.17, 0.42), (0.27, 0.35), (0.315, 0.2), (0.305, 0.03), (0.255, -0.15), (0.17, -0.3), (0.105, -0.40), (0.088, -0.47), (0.0, -0.47)]
prof = catmull(ctrl[:-1], 4) + [ctrl[-1]]
prof[0] = (0.0, prof[0][1])
d = objs['drumstick'] = obj('drumstick', lathe('drumstick', prof, N=64, ku=2.0, kv=1.2, disp=nz(3.2, 0.03, 5), squash=(1.0, 0.86)), 'f_chicken')
bp = [(0.0, -0.36), (0.072, -0.36), (0.068, -0.5), (0.064, -0.62), (0.072, -0.74), (0.0, -0.76)]
obj('drum_bone', lathe('drum_bone', bp, N=32, ku=1, kv=1.5), 'f_bone', d)
for nm, x in (('drum_knob', -0.06), ('drum_knob_001', 0.06)):
    sp = [(0.0, -0.09)] + [(0.09 * math.sin(math.pi * k / 12), -0.09 * math.cos(math.pi * k / 12)) for k in range(1, 12)] + [(0.0, 0.09)]
    obj(nm, lathe(nm, sp, N=24, kv=1.5), 'f_bone', d, loc=(x, 0, -0.81))

# ---------- broccoli
sp = [(0.0, -0.2), (0.07, -0.2), (0.072, -0.1), (0.078, 0.0), (0.095, 0.08), (0.13, 0.13), (0.0, 0.14)]
b = objs['broccoli'] = obj('broccoli', lathe('broccoli', sp, N=32, ku=1, kv=1.5), 'f_stem')
buds = [((0.026, -0.148, 0.194), 0.152), ((0.026, 0.148, 0.215), 0.160), ((-0.075, -0.130, 0.175), 0.149), ((0.115, 0.096, 0.217), 0.162),
        ((-0.141, 0.051, 0.199), 0.168), ((-0.141, -0.051, 0.167), 0.166), ((0.115, -0.096, 0.173), 0.131), ((0.0, 0.0, 0.205), 0.155), ((-0.075, 0.130, 0.188), 0.131)]
bm_c = bmesh.new(); bm_b = bmesh.new()
for i, (p, rr) in enumerate(buds):
    s = rr / 0.155 * 1.15
    cp = [(0.0, -0.05 * s), (0.09 * s, -0.05 * s), (0.135 * s, -0.01 * s)]
    for k in range(1, 13):
        t = k / 12
        cp.append((0.15 * s * math.cos(t * math.pi / 2) ** 0.7, -0.01 * s + 0.12 * s * math.sin(t * math.pi / 2)))
    cp[-1] = (0.0, cp[-1][1])
    ctr = Vector(p) * 1.05 + Vector((0, 0, 0.03))
    me = lathe('tmpc', cp, N=40, disp=nz(14, 0.012 * s, 10 + i), planar=1.6)
    me.transform(__import__('mathutils').Matrix.Translation(ctr) @ (Vector((p[0], p[1], 0.35)).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()))
    for poly in me.polygons:
        for li in poly.loop_indices:
            uvv = me.uv_layers['st'].data[li].uv
            me.uv_layers['st'].data[li].uv = (uvv[0] + i * 0.37, uvv[1] + i * 0.61)
    bm_c.from_mesh(me); bpy.data.meshes.remove(me)
    # branch from stem top to cap
    a = Vector((0, 0, 0.1)); bvec = ctr - Vector((0, 0, 0.04)) - a
    br = lathe('tmpb', [(0.0, 0.0), (0.035, 0.0), (0.028, bvec.length), (0.0, bvec.length)], N=12, ku=0.5, kv=1.5)
    br.transform(__import__('mathutils').Matrix.Translation(a) @ bvec.to_track_quat('Z', 'Y').to_matrix().to_4x4())
    bm_b.from_mesh(br); bpy.data.meshes.remove(br)
mc = bpy.data.meshes.new('broc_crown'); bm_c.to_mesh(mc); mb = bpy.data.meshes.new('broc_branch'); bm_b.to_mesh(mb)
for m_ in (mc, mb):
    for p_ in m_.polygons: p_.use_smooth = True
obj('broc_crown', mc, 'f_broc', b); obj('broc_branch', mb, 'f_stem', b)

# ---------- milk carton (gable top)
w = 0.19; hgt = 0.57; roof = 0.12; fin = 0.045
V = [(-w, -w, 0), (w, -w, 0), (w, w, 0), (-w, w, 0), (-w, -w, hgt), (w, -w, hgt), (w, w, hgt), (-w, w, hgt), (-w, 0, hgt + roof), (w, 0, hgt + roof),
     (-w, 0, hgt + roof + fin), (w, 0, hgt + roof + fin)]
W0 = (0.03, 0.93); W1 = (0.12, 0.985)   # white patch of artwork
def wp(n): return [(W0[0] + (W1[0] - W0[0]) * (k % 2), W0[1] + (W1[1] - W0[1]) * (k // 2 % 2)) for k in range(n)]
F = []; FU = []
side = [(0, 0), (1, 0), (1, 1), (0, 1)]
F += [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]; FU += [side] * 4
F += [(4, 5, 9, 8), (6, 7, 8, 9)]; FU += [wp(4), wp(4)]
F += [(5, 6, 9), (7, 4, 8)]; FU += [wp(3), wp(3)]
F += [(8, 9, 11, 10), (9, 8, 10, 11)]; FU += [wp(4), wp(4)]
F += [(3, 2, 1, 0)]; FU += [wp(4)]
me = bpy.data.meshes.new('milk'); me.from_pydata(V, [], F)
uvl = me.uv_layers.new(name='st')
for poly, fu in zip(me.polygons, FU):
    for li, uv in zip(poly.loop_indices, fu): uvl.data[li].uv = uv
me.update()
objs['milk'] = obj('milk', me, 'f_milk')

# ---------- dump
def dump():
    data = []
    for o in bpy.data.objects:
        me = o.data
        if hasattr(me, 'use_auto_smooth'):
            me.use_auto_smooth = True; me.auto_smooth_angle = math.radians(40)
        me.calc_normals_split()
        uvl = me.uv_layers['st']
        data.append(dict(name=o.name, mesh=me.name, parent=o.parent.name if o.parent else None, loc=list(o.location), mat=o['mat'],
                         points=[list(v.co) for v in me.vertices], counts=[len(p.vertices) for p in me.polygons],
                         indices=[l.vertex_index for l in me.loops], normals=[list(l.normal) for l in me.loops], st=[list(uvl.data[i].uv) for i in range(len(me.loops))]))
    json.dump(data, open(os.path.join(OUT, 'food.json'), 'w'))
    print('dumped', len(data))
if MODE == 'build':
    dump()
