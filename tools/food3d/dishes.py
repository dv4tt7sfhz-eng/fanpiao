import bpy, math, sys, os, bmesh
from mathutils import Vector
OUT = '/home/user/work/out'; DEST = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 128; sc.cycles.use_denoising = False
sc.render.resolution_x = 1100; sc.render.resolution_y = 800
sc.view_settings.view_transform = 'Filmic'; sc.view_settings.look = 'Medium High Contrast'
names = ['pork', 'tomegg', 'greens', 'kungpao', 'rice', 'ribs']; rough = [0.28, 0.4, 0.3, 0.3, 0.55, 0.26]
def mound(r, h, seed):
    rings, segs = 14, 40; V = []; UV = []
    def bump(a, t):
        s = seed * 1.7; return 1 + 0.07 * math.sin(a * 5 + s) * t + 0.05 * math.sin(a * 9 + s * 2.3) * t + 0.04 * math.cos(a * 3 - s) * t
    def hh(t, a):
        dome = max(0, 1 - t * t) ** 0.55
        return h * dome * (1 + 0.12 * math.sin(a * 6 + seed) * math.sin(t * 7) + 0.08 * math.cos(a * 11 + seed * 3) * math.sin(t * 5))
    V.append((0, 0, hh(0, 0))); UV.append((0.5, 0.5))
    for i in range(1, rings + 1):
        t = i / rings
        for j in range(segs):
            a = j / segs * math.tau; rr = r * t * bump(a, t); x, y = math.cos(a) * rr, math.sin(a) * rr
            V.append((x, y, hh(t, a))); UV.append((0.5 + x / (r * 2.4), 0.5 + y / (r * 2.4)))
    F = [(0, 1 + j, 1 + (j + 1) % segs) for j in range(segs)]
    for i in range(rings - 1):
        a0, b0 = 1 + i * segs, 1 + (i + 1) * segs
        for j in range(segs):
            j2 = (j + 1) % segs; F.append((a0 + j, b0 + j, b0 + j2, a0 + j2))
    me = bpy.data.meshes.new('m'); me.from_pydata(V, [], F); uvl = me.uv_layers.new()
    for p in me.polygons:
        p.use_smooth = True
        for li in p.loop_indices: uvl.data[li].uv = UV[me.loops[li].vertex_index]
    return me
def mat(k):
    m = bpy.data.materials.new(names[k]); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{OUT}/DishTex/dtex_{names[k]}.jpg'); nt.links.new(t.outputs[0], bs.inputs['Base Color'])
    n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(f'{OUT}/DishTex/dtex_{names[k]}_n.jpg'); n.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 0.7; nt.links.new(n.outputs[0], nm.inputs['Color']); nt.links.new(nm.outputs[0], bs.inputs['Normal'])
    bs.inputs['Roughness'].default_value = rough[k]
    if k != 4: bs.inputs['Coat Weight'].default_value = 0.35; bs.inputs['Coat Roughness'].default_value = 0.12
    return m
def simple(name, col, r, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = col; b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = metal; return m
white = simple('plate', (0.86, 0.86, 0.86, 1), 0.25); gold = simple('gold', (0.9, 0.62, 0.2, 1), 0.25, 0.9)
table = simple('table', (0.04, 0.04, 0.045, 1), 0.35)
bpy.ops.mesh.primitive_cylinder_add(radius=2.0, depth=0.12, location=(0, 0, -0.06), vertices=96); bpy.context.object.data.materials.append(table)
for i in range(6):
    a = i / 6 * math.tau; c = Vector((math.cos(a) * 0.92, math.sin(a) * 0.92, 0.0))
    bpy.ops.mesh.primitive_cylinder_add(radius=0.27, depth=0.035, location=c + Vector((0, 0, 0.0175)), vertices=48); bpy.context.object.data.materials.append(white)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.27, minor_radius=0.012, location=c + Vector((0, 0, 0.035))); bpy.context.object.data.materials.append(gold)
    o = bpy.data.objects.new('d', mound(0.2, 0.09, i)); sc.collection.objects.link(o); o.location = c + Vector((0, 0, 0.035)); o.rotation_euler.z = i * 1.3
    o.data.materials.append(mat(i))
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
env = w.node_tree.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load('/mnt/project-files/benwo/raw/env_room.png')
w.node_tree.links.new(env.outputs[0], w.node_tree.nodes['Background'].inputs[0]); w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
l = bpy.data.lights.new('k', 'AREA'); l.energy = 500; l.size = 3; lo = bpy.data.objects.new('k', l); sc.collection.objects.link(lo); lo.location = (-2, -3, 4)
lo.rotation_euler = (Vector((0, 0, 0)) - lo.location).to_track_quat('-Z', 'Y').to_euler()
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (0, -3.4, 2.6); cam.data.lens = 40; cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.filepath = DEST; bpy.ops.render.render(write_still=True); print('rendered')
