import bpy, sys, math, os
from mathutils import Vector, Euler
argv = sys.argv[sys.argv.index('--') + 1:]
OUT = argv[0]; SHOT = argv[1]; RES = int(argv[2]); SAMPLES = int(argv[3]); DEST = argv[4]
sys.argv = [sys.argv[0], '--', OUT, 'render']
exec(open('/home/user/work/bl/build.py').read())
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = False
sc.cycles.max_bounces = 6; sc.cycles.glossy_bounces = 3; sc.cycles.transmission_bounces = 2
sc.render.resolution_x = RES; sc.render.resolution_y = RES
sc.view_settings.view_transform = 'Filmic' if 'Filmic' in [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Standard'
sc.view_settings.look = 'Medium High Contrast' if sc.view_settings.view_transform == 'Filmic' else 'None'
def img(n, non_color=False):
    im = bpy.data.images.load(os.path.join(OUT, n)); 
    if non_color: im.colorspace_settings.name = 'Non-Color'
    return im
def mat(name, tex, rough, nrm=None, nstr=0.5, coat=0.0, sss=0.0, rough_map=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img(tex); nt.links.new(t.outputs['Color'], bs.inputs['Base Color'])
    bs.inputs['Roughness'].default_value = rough
    if rough_map:
        r = nt.nodes.new('ShaderNodeTexImage'); r.image = img(rough_map, True); nt.links.new(r.outputs['Color'], bs.inputs['Roughness'])
    if nrm:
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = img(nrm, True)
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = nstr
        nt.links.new(n.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bs.inputs['Normal'])
    if coat: bs.inputs['Coat Weight'].default_value = coat; bs.inputs['Coat Roughness'].default_value = 0.05
    if sss:
        bs.inputs['Subsurface Weight'].default_value = sss; bs.inputs['Subsurface Radius'].default_value = (0.3, 0.2, 0.12); bs.inputs['Subsurface Scale'].default_value = 0.05
    return m
M = dict(f_bowl=mat('f_bowl', 'ftex_bowl.png', 0.15, coat=0.6, rough_map='ftex_bowl_r.png'),
         f_bun=mat('f_bun', 'ftex_bun.png', 0.78, 'ftex_bun_n.png', 0.6, sss=0.15),
         f_egg=mat('f_egg', 'ftex_egg.png', 0.62, 'ftex_egg_n.png', 0.35),
         f_chicken=mat('f_chicken', 'ftex_chicken.png', 0.32, 'ftex_chicken_n.png', 0.6, coat=0.25),
         f_bone=mat('f_bone', 'ftex_bone.png', 0.5),
         f_broc=mat('f_broc', 'ftex_broc.png', 0.72, 'ftex_broc_n.png', 0.9),
         f_stem=mat('f_stem', 'ftex_stem.png', 0.55, sss=0.1),
         f_milk=mat('f_milk', 'ftex_milk.png', 0.42))
for o in bpy.data.objects: o.data.materials.append(M[o['mat']])
# world
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
env = w.node_tree.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load('/mnt/project-files/benwo/raw/env_room.png')
bg = w.node_tree.nodes['Background']; bg.inputs['Strength'].default_value = 0.9
w.node_tree.links.new(env.outputs['Color'], bg.inputs['Color'])
def area(loc, power, size, color=(1, 0.95, 0.88)):
    l = bpy.data.lights.new('a', 'AREA'); l.energy = power; l.size = size; l.color = color
    o = bpy.data.objects.new('a', l); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector((0, 0, 0.5)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); return o
area((-3, -4, 5), 650, 3); area((4, -2, 3), 250, 2, (0.85, 0.9, 1)); area((0, 5, 4), 400, 2.5)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
O = {o.name: o for o in bpy.data.objects}
def place(n, loc, rot=(0, 0, 0), s=1.0):
    o = O[n]; o.location = loc; o.rotation_euler = rot; o.scale = (s, s, s)
if SHOT == 'hero':
    # like the app: bowl with bun, items tumbling in; camera 3/4 from front
    place('bowl', (0, 0, 0)); place('rice', (-0.05, 0.05, 0.40), s=0.78)
    place('egg', (0.62, -0.42, 0.78), (0.4, 1.2, 0.3), 1.0)
    place('drumstick', (-0.62, -0.05, 1.55), (2.3, 0.2, 0.9), 1.0)
    place('broccoli', (0.55, 0.45, 0.95), (0.3, -0.5, 0.2), 1.25)
    place('milk', (-0.2, 0.75, 1.45), (0.5, 0.35, 0.7), 1.25)
    cam.location = (-0.9, -6.9, 2.6); cam.data.lens = 46
    cam.rotation_euler = (Vector((0, 0, 0.55)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.film_transparent = True
elif SHOT == 'lineup':
    place('bowl', (-1.6, 0.9, 0)); place('rice', (1.25, 1.0, 0), s=0.75)
    place('egg', (-1.35, -1.25, 0.37), (0, 0.2, 0.4)); place('drumstick', (-0.2, -1.2, 0.3), (0, 1.35, 0.4))
    place('broccoli', (1.0, -1.2, 0.2), (0, 0, 0.3), 1.4); place('milk', (2.2, -0.1, 0), (0, 0, -0.5), 1.3)
    pl = bpy.data.meshes.new('pl'); import bmesh; bmp = bmesh.new(); bmesh.ops.create_grid(bmp, x_segments=1, y_segments=1, size=12); bmp.to_mesh(pl)
    po = bpy.data.objects.new('floor', pl); sc.collection.objects.link(po); fm = bpy.data.materials.new('fl'); fm.use_nodes = True
    fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.05, 0.035, 0.025, 1); fm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.6
    pl.materials.append(fm)
    cam.location = (0.2, -6.5, 4.8); cam.data.lens = 38
    cam.rotation_euler = (Vector((0.2, -0.1, 0.2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.filepath = DEST
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
bpy.ops.render.render(write_still=True)
print('rendered', DEST)
