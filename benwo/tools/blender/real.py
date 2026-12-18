# 本我 2.9.1「写实电影感」：真实材质（木头、陶瓷、泥土、植物、纸、玻璃、水）+ 暖色电影灯光 + 景深，每个物体都会动。
# 用法：blender -b -P real.py -- <场景名> [输出目录]
# 场景：cover_today/plan/guard/growth/report/self（封面，不透明）、art_focus/night/brain（方形大图，不透明）、
#       orb_00..orb_10、stones、book、meet、wave（透明底小模型，带地面阴影）
# 环境变量：FRAMES（帧数）、SAMPLES、PREVIEW=1（只渲第 0 帧、低分辨率）
import bpy, bmesh, sys, math, os, random
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
WHAT = argv[0] if argv else 'cover_today'
OUT = argv[1] if len(argv) > 1 else '/home/claude/real_out'
SAMPLES = int(os.environ.get('SAMPLES', '80'))
FRAMES = int(os.environ.get('FRAMES', '12'))
PREVIEW = os.environ.get('PREVIEW') == '1'
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'textures')
os.makedirs(OUT, exist_ok=True)
random.seed(7)


def _hex(h):
    h = h.lstrip('#'); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


# 苹果系统色：用在「真实物体」的釉色、布面上（橙色马克杯、蓝色亚麻笔记本……），不是发光
AC = {'orange': _hex('FF9F0A'), 'blue': _hex('0A84FF'), 'green': _hex('30D158'), 'mint': _hex('63E6E2'),
      'purple': _hex('BF5AF2'), 'pink': _hex('FF375F'), 'cyan': _hex('64D2FF'), 'indigo': _hex('5E5CE6'), 'red': _hex('FF453A')}
WARM = (1.0, 0.70, 0.42)     # 暖色主光（约 3000K）
AMBER = (1.0, 0.56, 0.25)
COOL = (0.55, 0.68, 1.0)     # 窗外蓝调的轮廓光


def tex(n):
    return os.path.join(TEX, n)


# ---------- 场景、灯光、相机 ----------

def reset(opaque=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    sc.cycles.samples = 24 if PREVIEW else SAMPLES
    sc.cycles.use_denoising = False
    sc.cycles.sample_clamp_direct = 10.0; sc.cycles.sample_clamp_indirect = 2.5
    sc.cycles.blur_glossy = 1.0
    sc.cycles.max_bounces = 12; sc.cycles.transmission_bounces = 12; sc.cycles.glossy_bounces = 6
    sc.cycles.caustics_reflective = False; sc.cycles.caustics_refractive = False
    sc.render.film_transparent = not opaque
    sc.cycles.film_transparent_glass = False
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
    vt = [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items]
    sc.view_settings.view_transform = 'Filmic' if 'Filmic' in vt else 'AgX'
    if sc.view_settings.view_transform == 'Filmic':
        sc.view_settings.look = os.environ.get('LOOK', 'High Contrast')
    sc.view_settings.exposure = float(os.environ.get('EXPO', EXPO_DEF))
    # 世界：生成的「傍晚暖光客厅」全景图——反光里是台灯、书架、窗户，背景被景深虚化成光斑
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    nt = w.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputWorld')
    bg = nt.nodes.new('ShaderNodeBackground'); bg.inputs['Strength'].default_value = float(os.environ.get('ENVS', ENVS_DEF))
    env = nt.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(tex('env_room.jpg'))
    mp = nt.nodes.new('ShaderNodeMapping'); tc = nt.nodes.new('ShaderNodeTexCoord')
    mp.inputs['Rotation'].default_value[2] = math.radians(float(os.environ.get('ENVROT', '200')))
    nt.links.new(tc.outputs['Generated'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], env.inputs['Vector'])
    nt.links.new(env.outputs['Color'], bg.inputs['Color']); nt.links.new(bg.outputs['Background'], out.inputs['Surface'])
    return sc


def area(name, loc, size, energy, color=(1, 1, 1), target=(0, 0, 0.5)):
    d = bpy.data.lights.new(name, 'AREA'); d.size = size; d.energy = energy; d.color = color
    o = bpy.data.objects.new(name, d); bpy.context.collection.objects.link(o)
    o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return o


def point(name, loc, energy, color, radius=0.05):
    d = bpy.data.lights.new(name, 'POINT'); d.energy = energy; d.color = color; d.shadow_soft_size = radius
    o = bpy.data.objects.new(name, d); bpy.context.collection.objects.link(o); o.location = loc
    return o


def cine_lights(s=1.0, key=900, rim=700, fill=90, rimcol=COOL, tgt=(0, 0, 0.6)):
    # 电影三点光：左前上方的暖色大柔光（像窗边台灯），右后方的轮廓光勾边，正面很弱的补光
    area('key', (-2.6 * s, -2.2 * s, 2.8 * s), 2.2 * s, key * s * s, WARM, tgt)
    area('rim', (2.4 * s, 2.6 * s, 1.9 * s), 1.2 * s, rim * s * s, rimcol, tgt)
    area('fill', (1.8 * s, -3.0 * s, 0.9 * s), 2.5 * s, fill * s * s, (1.0, 0.86, 0.72), tgt)


CAM = {}
ENVS_DEF = '0.35'
EXPO_DEF = '-0.35'


def camera(target, dist, elev, azim, lens, fstop=2.2, focus=None):
    c = bpy.data.cameras.new('cam'); c.lens = lens
    c.dof.use_dof = True; c.dof.aperture_fstop = fstop
    o = bpy.data.objects.new('cam', c); bpy.context.collection.objects.link(o)
    bpy.context.scene.camera = o
    CAM.update(obj=o, target=Vector(target), dist=dist, elev=elev, azim=azim, focus=Vector(focus or target))
    place_cam(0, 0)
    return o


def place_cam(da, dd):
    o = CAM['obj']; t = CAM['target']
    e, a, d = math.radians(CAM['elev']), math.radians(CAM['azim'] + da), CAM['dist'] * (1 + dd)
    o.location = t + Vector((d * math.cos(e) * math.cos(a), d * math.cos(e) * math.sin(a), d * math.sin(e)))
    o.rotation_euler = (t - o.location).to_track_quat('-Z', 'Y').to_euler()
    o.data.dof.focus_distance = (CAM['focus'] - o.location).length


# ---------- 材质 ----------

def mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; p = nt.nodes['Principled BSDF']
    return m, nt, p


def setp(p, names, v):
    for n in (names if isinstance(names, (list, tuple)) else [names]):
        if n in p.inputs:
            p.inputs[n].default_value = v
            return


def img_node(nt, path, scale=1.0, rot=0.0, coord='UV', noncolor=False):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path, check_existing=True)
    if noncolor:
        t.image.colorspace_settings.name = 'Non-Color'
    tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (scale, scale, scale); mp.inputs['Rotation'].default_value[2] = rot
    if coord == 'BOX':
        t.projection = 'BOX'; t.projection_blend = 0.3
        nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    else:
        nt.links.new(tc.outputs['UV' if coord == 'UV' else 'Generated'], mp.inputs['Vector'])
    nt.links.new(mp.outputs['Vector'], t.inputs['Vector'])
    t.extension = 'REPEAT' if coord != 'UV' else 'MIRROR'
    return t


def bump_from(nt, p, color_out, strength=0.25, dist=0.02):
    b = nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = strength; b.inputs['Distance'].default_value = dist
    bw = nt.nodes.new('ShaderNodeRGBToBW'); nt.links.new(color_out, bw.inputs['Color'])
    nt.links.new(bw.outputs['Val'], b.inputs['Height']); nt.links.new(b.outputs['Normal'], p.inputs['Normal'])
    return b


def noise_bump(nt, p, scale=60, strength=0.08):
    n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 6
    b = nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = strength
    nt.links.new(n.outputs['Fac'], b.inputs['Height']); nt.links.new(b.outputs['Normal'], p.inputs['Normal'])
    return n


def m_wood(dark=1.0, scale=1.0, rot=0.0, rough=0.42, coord='BOX'):
    # 生成的「橡木桌面」照片贴图 + 用它自己的明暗做凹凸，再上一层薄油（清漆反光）
    m, nt, p = mat('wood')
    t = img_node(nt, tex('tex_wood.jpg'), scale, rot, coord)
    if dark != 1.0:
        mul = nt.nodes.new('ShaderNodeMixRGB'); mul.blend_type = 'MULTIPLY'; mul.inputs['Fac'].default_value = 1.0
        mul.inputs['Color2'].default_value = (dark, dark * 0.86, dark * 0.75, 1)
        nt.links.new(t.outputs['Color'], mul.inputs['Color1']); nt.links.new(mul.outputs['Color'], p.inputs['Base Color'])
    else:
        nt.links.new(t.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough
    setp(p, ['Coat Weight', 'Clearcoat'], 0.25); setp(p, ['Coat Roughness', 'Clearcoat Roughness'], 0.25)
    bump_from(nt, p, t.outputs['Color'], 0.18, 0.01)
    return m


def m_tex(name, file, rough=0.8, scale=1.0, coord='BOX', bump=0.3, tint=None, sss=0.0):
    m, nt, p = mat(name)
    t = img_node(nt, tex(file), scale, 0.0, coord)
    col = t.outputs['Color']
    if tint:
        mul = nt.nodes.new('ShaderNodeMixRGB'); mul.blend_type = 'MULTIPLY'; mul.inputs['Fac'].default_value = 1.0
        mul.inputs['Color2'].default_value = (*tint, 1); nt.links.new(col, mul.inputs['Color1']); col = mul.outputs['Color']
    nt.links.new(col, p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = rough
    if sss:
        setp(p, ['Subsurface Weight', 'Subsurface'], sss); setp(p, 'Subsurface Radius', (0.3, 0.15, 0.08))
    bump_from(nt, p, t.outputs['Color'], bump, 0.02)
    return m


def m_ceramic(col, rough=0.12, speck=True):
    col = sat(col)
    # 上釉陶瓷：颜色 + 很亮的釉面反光 + 一点手工的不平整
    m, nt, p = mat('ceramic')
    p.inputs['Base Color'].default_value = (*col, 1)
    p.inputs['Roughness'].default_value = rough
    setp(p, ['Coat Weight', 'Clearcoat'], 0.35); setp(p, ['Coat Roughness', 'Clearcoat Roughness'], 0.05)
    setp(p, ['Subsurface Weight', 'Subsurface'], 0.05)
    n = noise_bump(nt, p, 18, 0.06)
    if speck:
        # 釉面上颜色深浅有点变化，像真的手工杯子
        cr = nt.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].color = (*[c * 0.78 for c in col], 1); cr.color_ramp.elements[1].color = (*[min(1, c * 1.08) for c in col], 1)
        n2 = nt.nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 4
        nt.links.new(n2.outputs['Fac'], cr.inputs['Fac']); nt.links.new(cr.outputs['Color'], p.inputs['Base Color'])
    return m


def sat(col, k=1.35):
    # 胶片色调会把颜色冲淡一点，釉色先加点饱和度
    l = 0.2126 * col[0] + 0.7152 * col[1] + 0.0722 * col[2]
    return tuple(max(0.0, min(1.0, l + (c - l) * k)) for c in col)


def shadow_clear(m):
    # 玻璃、水、果汁让光直接穿过去（不然罩子里的植物、碗里的水底都是黑的）
    nt = m.node_tree; out = nt.nodes['Material Output']
    src = out.inputs['Surface'].links[0].from_socket
    lp = nt.nodes.new('ShaderNodeLightPath'); tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mx = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(lp.outputs['Is Shadow Ray'], mx.inputs['Fac']); nt.links.new(src, mx.inputs[1]); nt.links.new(tr.outputs['BSDF'], mx.inputs[2])
    nt.links.new(mx.outputs['Shader'], out.inputs['Surface'])
    return m


def m_glass(rough=0.0, tint=(0.98, 0.99, 0.98)):
    m, nt, p = mat('glass')
    p.inputs['Base Color'].default_value = (*tint, 1)
    p.inputs['Roughness'].default_value = rough
    setp(p, ['Transmission Weight', 'Transmission'], 1.0); p.inputs['IOR'].default_value = 1.47
    return shadow_clear(m)


def m_liquid(col, rough=0.03, trans=1.0, ior=1.34):
    m, nt, p = mat('liquid')
    p.inputs['Base Color'].default_value = (*col, 1)
    p.inputs['Roughness'].default_value = rough
    setp(p, ['Transmission Weight', 'Transmission'], trans); p.inputs['IOR'].default_value = ior
    if False:
        # 果汁/水的「厚度感」：越厚颜色越深
        va = nt.nodes.new('ShaderNodeVolumeAbsorption'); va.inputs['Color'].default_value = (*col, 1); va.inputs['Density'].default_value = 1.2
        nt.links.new(va.outputs['Volume'], nt.nodes['Material Output'].inputs['Volume'])
    return shadow_clear(m) if trans > 0.5 else m


def m_plain(col, rough=0.5, metal=0.0, sss=0.0, name='plain'):
    m, nt, p = mat(name)
    p.inputs['Base Color'].default_value = (*col, 1); p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    if sss:
        setp(p, ['Subsurface Weight', 'Subsurface'], sss); setp(p, 'Subsurface Radius', (0.5, 0.25, 0.12))
    return m, nt, p


def m_leaf(col=(0.10, 0.32, 0.06), var=0.25):
    # 叶子：透光（逆光时叶子会亮）+ 叶面细纹 + 深浅变化
    m, nt, p = mat('leaf')
    p.inputs['Roughness'].default_value = 0.38
    setp(p, ['Subsurface Weight', 'Subsurface'], 0.25); setp(p, 'Subsurface Radius', (0.2, 0.5, 0.1))
    setp(p, ['Transmission Weight', 'Transmission'], 0.12)
    setp(p, ['Coat Weight', 'Clearcoat'], 0.2)
    n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3
    cr = nt.nodes.new('ShaderNodeValToRGB')
    cr.color_ramp.elements[0].color = (*[c * (1 - var) for c in col], 1); cr.color_ramp.elements[1].color = (*[min(1, c * (1 + var * 1.6)) for c in col], 1)
    nt.links.new(n.outputs['Fac'], cr.inputs['Fac']); nt.links.new(cr.outputs['Color'], p.inputs['Base Color'])
    w = nt.nodes.new('ShaderNodeTexWave'); w.inputs['Scale'].default_value = 14; w.inputs['Distortion'].default_value = 2
    b = nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = 0.08
    nt.links.new(w.outputs['Fac'], b.inputs['Height']); nt.links.new(b.outputs['Normal'], p.inputs['Normal'])
    return m


def m_paper(col=(0.86, 0.82, 0.74), lines=None):
    m, nt, p = mat('paper')
    p.inputs['Roughness'].default_value = 0.85
    setp(p, ['Subsurface Weight', 'Subsurface'], 0.15)
    base = nt.nodes.new('ShaderNodeRGB'); base.outputs[0].default_value = (*col, 1)
    out = base.outputs[0]
    if lines:
        # 横线本：淡蓝色横线
        tc = nt.nodes.new('ShaderNodeTexCoord'); sep = nt.nodes.new('ShaderNodeSeparateXYZ')
        nt.links.new(tc.outputs['Object'], sep.inputs['Vector'])
        mth = nt.nodes.new('ShaderNodeMath'); mth.operation = 'MULTIPLY'; mth.inputs[1].default_value = lines
        nt.links.new(sep.outputs['X'], mth.inputs[0])
        fr = nt.nodes.new('ShaderNodeMath'); fr.operation = 'FRACT'; nt.links.new(mth.outputs[0], fr.inputs[0])
        st = nt.nodes.new('ShaderNodeMath'); st.operation = 'LESS_THAN'; st.inputs[1].default_value = 0.06; nt.links.new(fr.outputs[0], st.inputs[0])
        mix = nt.nodes.new('ShaderNodeMixRGB'); mix.inputs['Color2'].default_value = (0.35, 0.5, 0.8, 1)
        nt.links.new(st.outputs[0], mix.inputs['Fac']); nt.links.new(out, mix.inputs['Color1']); out = mix.outputs['Color']
    # 书页侧面一层层的纸边（按高度的细条纹，正面看不到）
    tc2 = nt.nodes.new('ShaderNodeTexCoord'); wv = nt.nodes.new('ShaderNodeTexWave'); wv.wave_type = 'BANDS'; wv.bands_direction = 'Z'
    wv.inputs['Scale'].default_value = 90; wv.inputs['Distortion'].default_value = 0.6
    nt.links.new(tc2.outputs['Object'], wv.inputs['Vector'])
    ed = nt.nodes.new('ShaderNodeMixRGB'); ed.blend_type = 'MULTIPLY'; ed.inputs['Color2'].default_value = (0.78, 0.72, 0.62, 1)
    nt.links.new(wv.outputs['Fac'], ed.inputs['Fac']); nt.links.new(out, ed.inputs['Color1'])
    nt.links.new(ed.outputs['Color'], p.inputs['Base Color'])
    noise_bump(nt, p, 220, 0.04)
    return m


def m_emit(col, strength, name='emit'):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.remove(nt.nodes['Principled BSDF'])
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs['Color'].default_value = (*col, 1); e.inputs['Strength'].default_value = strength
    nt.links.new(e.outputs['Emission'], nt.nodes['Material Output'].inputs['Surface'])
    return m, e


def m_flame():
    # 火苗：底部偏蓝、中间亮黄、尖上橙红，边缘半透明
    m = bpy.data.materials.new('flame'); m.use_nodes = True
    nt = m.node_tree; nt.nodes.remove(nt.nodes['Principled BSDF'])
    tc = nt.nodes.new('ShaderNodeTexCoord'); sep = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Generated'], sep.inputs['Vector'])
    cr = nt.nodes.new('ShaderNodeValToRGB'); r = cr.color_ramp
    # 2.9.3：火苗以前太亮，Filmic 压成一团白；现在降亮度、颜色更饱和，能看出蓝底、黄心、橙尖
    r.elements[0].position = 0.0; r.elements[0].color = (0.15, 0.3, 1.0, 1)
    r.elements[1].position = 0.8; r.elements[1].color = (1.0, 0.3, 0.04, 1)
    e2 = r.elements.new(0.18); e2.color = (1.0, 0.62, 0.18, 1)
    e3 = r.elements.new(0.45); e3.color = (1.0, 0.8, 0.35, 1)
    nt.links.new(sep.outputs['Z'], cr.inputs['Fac'])
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs['Strength'].default_value = 3.2
    nt.links.new(cr.outputs['Color'], e.inputs['Color'])
    lw = nt.nodes.new('ShaderNodeLayerWeight'); lw.inputs['Blend'].default_value = 0.35
    tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mx = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(lw.outputs['Facing'], mx.inputs['Fac']); nt.links.new(e.outputs['Emission'], mx.inputs[1]); nt.links.new(tr.outputs['BSDF'], mx.inputs[2])
    nt.links.new(mx.outputs['Shader'], nt.nodes['Material Output'].inputs['Surface'])
    return m, e


def m_metal(col=(0.95, 0.93, 0.9), rough=0.08):
    m, nt, p = m_plain(col, rough, 1.0, name='metal')
    return m


# ---------- 造型工具 ----------

def link(o, m):
    o.data.materials.clear(); o.data.materials.append(m)
    return o


def smooth(o):
    for f in o.data.polygons:
        f.use_smooth = True
    return o


def mesh_obj(name, verts, faces):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return o


def revolve(name, prof, seg=72, cap_bottom=True, loc=(0, 0, 0), sub=1, solid=0.0, uv=True):
    # 车床：把 (半径, 高度) 轮廓转一圈，做杯子、花瓶、花盆、沙漏玻璃
    verts, faces = [], []
    n = len(prof)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for r, z in prof:
            verts.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(seg):
        j = (i + 1) % seg
        for k in range(n - 1):
            faces.append((i * n + k, j * n + k, j * n + k + 1, i * n + k + 1))
    if cap_bottom and prof[0][0] > 0:
        verts.append((0, 0, prof[0][1])); c = len(verts) - 1
        for i in range(seg):
            faces.append((c, ((i + 1) % seg) * n, i * n))
    o = mesh_obj(name, verts, faces); o.location = loc
    if uv:
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.cylinder_project(scale_to_bounds=True); bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    if solid:
        s = o.modifiers.new('solid', 'SOLIDIFY'); s.thickness = solid; s.offset = -1; s.use_even_offset = True
    if sub:
        m = o.modifiers.new('sub', 'SUBSURF'); m.levels = sub; m.render_levels = sub
    return smooth(o)


def cyl(name, r, h, loc, seg=64, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.object; o.name = name
    if bevel:
        b = o.modifiers.new('bv', 'BEVEL'); b.width = bevel; b.segments = 4; b.limit_method = 'ANGLE'
    return smooth(o)


def box(name, size, loc, bevel=0.01, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        b = o.modifiers.new('bv', 'BEVEL'); b.width = bevel; b.segments = 3
    return o


def blob(name, r, loc, scale=(1, 1, 1), noise=0.0, sub=3, seed=0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.object; o.name = name; o.scale = scale
    if noise:
        t = bpy.data.textures.new(name + 'n', 'CLOUDS'); t.noise_scale = 0.6 + seed * 0.07
        d = o.modifiers.new('d', 'DISPLACE'); d.texture = t; d.strength = noise; d.mid_level = 0.5
        d.texture_coords = 'OBJECT'
        e = bpy.data.objects.new(name + 'e', None); bpy.context.collection.objects.link(e); e.location = (seed * 3.1, seed * 1.7, seed * 0.9)
        d.texture_coords_object = e
        m = o.modifiers.new('s', 'SUBSURF'); m.levels = 1; m.render_levels = 1
    return smooth(o)


def polar_disk(name, r, z, rings=26, seg=96):
    # 液面：一圈圈同心圆的网格，方便每一帧用 Python 推出涟漪
    verts = [(0, 0, z)]; faces = []
    for k in range(1, rings + 1):
        rr = r * k / rings
        for i in range(seg):
            a = 2 * math.pi * i / seg; verts.append((rr * math.cos(a), rr * math.sin(a), z))
    for i in range(seg):
        faces.append((0, 1 + i, 1 + (i + 1) % seg))
    for k in range(1, rings):
        b0, b1 = 1 + (k - 1) * seg, 1 + k * seg
        for i in range(seg):
            j = (i + 1) % seg
            faces.append((b0 + i, b1 + i, b1 + j, b0 + j))
    o = mesh_obj(name, verts, faces)
    o['base'] = [v.co.z for v in o.data.vertices]
    return smooth(o)


def ripple(o, t, amp=0.006, k=26.0, src=(0.0, 0.0), mode='rings'):
    # 涟漪：从一点往外扩散的圆波（t 从 0 到 1 正好一个周期，首尾接得上）
    base = o['base']
    for v, z0 in zip(o.data.vertices, base):
        x, y = v.co.x - src[0], v.co.y - src[1]
        r = math.hypot(x, y)
        if mode == 'rings':
            v.co.z = z0 + amp * math.sin(k * r - 2 * math.pi * t) * math.exp(-r * 1.2)
        else:  # 轻轻晃：整个液面前后倾一点 + 细小波纹
            v.co.z = z0 + amp * (math.sin(2 * math.pi * t) * v.co.x * 3 + 0.4 * math.sin(k * r - 2 * math.pi * t))
    o.data.update()


def table(size=40.0, z=0.0, rot=0.0, scale=0.55, dark=0.72):
    # 木桌面：一大块平面，生成的橡木贴图横着铺
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    o = bpy.context.object; o.name = 'table'
    return link(o, m_wood(dark, scale, rot))


def shadow_catcher(z=0.0, size=8.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    o = bpy.context.object; o.name = 'catcher'; o.is_shadow_catcher = True
    link(o, m_plain((0.5, 0.5, 0.5), 0.6)[0])
    return o


def parent_to(child, parent):
    bpy.context.view_layer.update()
    mw = child.matrix_world.copy(); child.parent = parent; child.matrix_world = mw


def empty(name, loc=(0, 0, 0)):
    e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = loc
    return e


# ---------- 场景 ----------
# 每个场景返回一个 anim(t, k) 函数：t 是 0→1 的进度（循环），k = cos(πt') 用在来回播放的动作上

def leaf_blade(name, length, width, loc, rot, bend=0.4, m=None):
    # 一片叶子：压扁的椭球 + 往下弯
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1, location=(0, 0, 0))
    o = bpy.context.object; o.name = name
    o.scale = (width, width * 0.08, length / 2)
    bpy.ops.object.transform_apply(scale=True)
    for v in o.data.vertices:
        v.co.z += length / 2
        v.co.y += bend * (v.co.z / length) ** 2 * length * 0.5
        v.co.x *= 1 - 0.65 * max(0, v.co.z / length - 0.55) / 0.45 if v.co.z > 0.55 * length else 1
    o.location = loc; o.rotation_euler = rot
    if m:
        link(o, m)
    return smooth(o)


def scene_today():
    # 早晨的木桌上，一只橙色手工陶瓷马克杯，咖啡面轻轻荡漾，旁边一个小碟和勺子
    table(rot=math.radians(90))
    mug = revolve('mug', [(0.0, 0.0), (0.36, 0.0), (0.40, 0.02), (0.42, 0.08), (0.44, 0.55), (0.455, 0.95), (0.46, 1.0)], solid=0.055, loc=(0, 0, 0))
    link(mug, m_ceramic(AC['orange'], 0.1))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.055, location=(0.5, 0, 0.52), rotation=(math.radians(90), 0, 0), major_segments=48, minor_segments=16)
    h = smooth(bpy.context.object); h.scale = (0.85, 1.0, 1.15); link(h, mug.data.materials[0])
    cof = polar_disk('coffee', 0.41, 0.86)
    m, nt, p = m_plain((0.055, 0.022, 0.008), 0.04, name='coffee'); setp(p, ['Coat Weight', 'Clearcoat'], 1.0); link(cof, m)
    # 咖啡边缘一圈奶泡色（克丽玛）
    cr = revolve('crema', [(0.39, 0.858), (0.41, 0.862)], seg=72, cap_bottom=False, sub=0); link(cr, m_plain((0.36, 0.2, 0.09), 0.3)[0])
    sau = revolve('saucer', [(0.0, 0.0), (0.42, 0.0), (0.55, 0.03), (0.72, 0.075), (0.74, 0.085)], loc=(0, 0, 0.0), solid=0.03)
    link(sau, m_ceramic((0.92, 0.88, 0.80), 0.12))
    mug.location.z = h.location.z = 0
    for o in (mug, h, cof, cr):
        o.location.z += 0.06
    sp = box('spoon', (0.75, 0.05, 0.012), (0.2, -0.62, 0.075), 0.006, rot=(0, 0, math.radians(-18))); link(sp, m_metal((0.9, 0.86, 0.8), 0.18))
    # 背景里一本书和一小盆绿植，被景深虚化
    b = box('book', (1.2, 0.85, 0.16), (-1.5, 1.4, 0.08), 0.02, rot=(0, 0, math.radians(14))); link(b, m_tex('linen', 'tex_linen.jpg', 0.85, 2.0, tint=(0.75, 0.62, 0.5)))
    pot = revolve('pot', [(0.0, 0.0), (0.2, 0.0), (0.26, 0.42), (0.28, 0.44)], loc=(1.7, 1.6, 0), solid=0.03); link(pot, m_tex('terra', 'tex_terracotta.jpg', 0.85, 2.0))
    for i in range(7):
        a = i / 7 * 2 * math.pi
        leaf_blade('lf%d' % i, 0.55, 0.12, (1.7 + 0.05 * math.cos(a), 1.6 + 0.05 * math.sin(a), 0.4), (math.radians(25), 0, a), 0.6, m_leaf())
    cine_lights(1.0, key=750, rim=800)
    camera((0, 0, 0.5), 4.6, 24, -100, 75, 2.0, (0, -0.2, 0.7))

    def anim(t, k):
        ripple(cof, t, 0.004, 30, (0.12, -0.08), 'rings')
        place_cam(5 * k, 0.03 * (1 - abs(k)))
    return anim


def notebook(cover_col, page_col=(0.9, 0.87, 0.8), lines=22, cover_file='tex_linen.jpg', W=1.0, H=1.4):
    # 摊开的本子：两块硬封面（亚麻布面）+ 两叠纸页成浅 V 字 + 中间一页在慢慢翻
    cm = m_tex('cover', cover_file, 0.9, 3.0, tint=cover_col, bump=0.4)
    pm = m_paper(page_col, lines)
    parts = []
    for s in (-1, 1):
        c = box('cv%d' % s, (W * 1.04, H * 1.04, 0.03), (s * W * 0.52, 0, 0.015), 0.01, rot=(0, s * math.radians(-4), 0)); link(c, cm)
        pg = box('pg%d' % s, (W, H, 0.09), (s * W * 0.5, 0, 0.07), 0.025, rot=(0, s * math.radians(-6), 0)); link(pg, pm)
        parts += [c, pg]
    # 正在翻的那一页：细分的平面绕书脊转、带一点弯
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=24, y_subdivisions=6, size=1, location=(0, 0, 0))
    pg = bpy.context.object; pg.name = 'turn'; pg.scale = (W, H, 1); bpy.ops.object.transform_apply(scale=True)
    for v in pg.data.vertices:
        v.co.x += W / 2
    sd = pg.modifiers.new('bend', 'SIMPLE_DEFORM'); sd.deform_method = 'BEND'; sd.deform_axis = 'Y'; sd.angle = math.radians(-35)
    so = pg.modifiers.new('so', 'SOLIDIFY'); so.thickness = 0.004
    link(pg, pm); smooth(pg)
    hinge = empty('hinge', (0, 0, 0.12)); pg.location = (0, 0, 0); pg.parent = hinge
    return hinge, parts


def scene_plan():
    # 木桌上摊开一本蓝色亚麻封面的横线本，一支铅笔，一页纸慢慢掀起又落下
    table(rot=math.radians(90))
    hinge, parts = notebook(AC['blue'])
    pc = cyl('pencil', 0.032, 1.25, (0.55, -0.95, 0.035), 6, rot=(0, math.radians(90), math.radians(12))); link(pc, m_plain((0.85, 0.62, 0.25), 0.5, name='pencil')[0])
    tip = bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.032, depth=0.12, location=(0, 0, 0)); tp = smooth(bpy.context.object)
    tp.rotation_euler = (0, math.radians(90), math.radians(12)); tp.location = Vector((0.55, -0.95, 0.035)) + Vector((math.cos(math.radians(12)), math.sin(math.radians(12)), 0)) * 0.68
    link(tp, m_tex('woodtip', 'tex_wood.jpg', 0.6, 4.0, tint=(1.0, 0.9, 0.75)))
    mug = revolve('mug', [(0.0, 0.0), (0.3, 0.0), (0.34, 0.06), (0.36, 0.75), (0.37, 0.8)], solid=0.04, loc=(-1.55, 1.25, 0)); link(mug, m_ceramic((0.93, 0.9, 0.84), 0.1))
    cine_lights(1.1, key=1100)
    camera((0, 0, 0.2), 4.4, 32, -96, 60, 2.4, (0.1, -0.1, 0.15))

    def anim(t, k):
        hinge.rotation_euler = (0, math.radians(-8 - 22 * (1 - k) / 2), 0)
        place_cam(4 * k, 0.02 * k)
    return anim


def scene_guard():
    # 玻璃罩里一盆小绿植：木底座，罩子反着窗户的光，叶子轻轻摆
    table(rot=math.radians(90), dark=0.8)
    base = cyl('base', 0.75, 0.12, (0, 0, 0.06), 96, 0.02); link(base, m_wood(0.55, 2.5, coord='BOX'))
    pot = revolve('pot', [(0.0, 0.0), (0.24, 0.0), (0.29, 0.34), (0.32, 0.36), (0.32, 0.4)], loc=(0, 0, 0.12), solid=0.03); link(pot, m_ceramic(AC['green'], 0.14))
    soil = cyl('soil', 0.29, 0.02, (0, 0, 0.47), 64); link(soil, m_tex('soil', 'tex_soil.jpg', 0.95, 3.0))
    leaves = []
    lm = m_leaf((0.16, 0.46, 0.08))
    for i in range(14):
        a = i / 9 * 2 * math.pi + random.uniform(-0.2, 0.2)
        L = random.uniform(0.55, 0.9)
        lf = leaf_blade('lf%d' % i, L, random.uniform(0.09, 0.13), (0.06 * math.cos(a), 0.06 * math.sin(a), 0.46), (math.radians(random.uniform(8, 26)), 0, a), 0.35, lm)
        leaves.append((lf, lf.rotation_euler.copy(), random.uniform(0, 6.28)))
    prof = [(0.70, 0.12)] + [(0.70 * math.cos(math.radians(a)) * 1.0, 0.12 + 0.9 + 0.62 * math.sin(math.radians(a))) for a in range(0, 91, 6)]
    prof = [(0.70, 0.12), (0.70, 1.02)] + prof[2:]
    cl = revolve('cloche', prof, cap_bottom=False, solid=0.012, sub=1); link(cl, m_glass())
    kn = blob('knob', 0.07, (0, 0, 1.78), (1, 1, 0.8)); link(kn, m_glass())
    cine_lights(1.2, key=900, rim=1100)
    camera((0, 0, 0.9), 5.6, 10, -92, 70, 2.2, (0, 0, 0.8))

    def anim(t, k):
        for lf, r0, ph in leaves:
            lf.rotation_euler = (r0.x + math.radians(3.5) * math.sin(2 * math.pi * t + ph), r0.y, r0.z + math.radians(2) * math.cos(2 * math.pi * t + ph))
        place_cam(6 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_growth():
    # 薄荷绿釉的小花盆，真实泥土，一棵小苗在晨光里慢慢舒展
    table(rot=math.radians(90))
    pot = revolve('pot', [(0.0, 0.0), (0.36, 0.0), (0.40, 0.05), (0.46, 0.62), (0.5, 0.66), (0.5, 0.74), (0.47, 0.75)], solid=0.035); link(pot, m_ceramic(AC['mint'], 0.16))
    soil = polar_disk('soil', 0.45, 0.68, 12, 64); link(soil, m_tex('soil', 'tex_soil.jpg', 0.95, 2.5, bump=0.8))
    for v in soil.data.vertices:
        v.co.z += 0.03 * math.exp(-(v.co.x ** 2 + v.co.y ** 2) * 6)
    sp = empty('sprout', (0, 0, 0.7))
    stem = cyl('stem', 0.018, 0.55, (0, 0, 0.97), 16); link(stem, m_leaf((0.32, 0.5, 0.15), 0.1))
    sd = stem.modifiers.new('b', 'SIMPLE_DEFORM'); sd.deform_method = 'BEND'; sd.deform_axis = 'X'; sd.angle = math.radians(18)
    lm = m_leaf((0.18, 0.48, 0.08), 0.18)
    parent_to(stem, sp)
    lvs = []
    for s, ang in ((1, 35), (-1, 35)):
        lf = leaf_blade('cot%d' % s, 0.34, 0.15, (0, 0, 1.22), (math.radians(90 - ang) * s, 0, math.radians(90)), 0.15, lm)
        parent_to(lf, sp); lvs.append(lf)
    small = leaf_blade('new', 0.16, 0.07, (0, 0, 1.24), (math.radians(8), 0, 0), 0.1, lm); parent_to(small, sp)
    # 旁边一把旧木铲、一个小水壶（虚化）
    can = revolve('can', [(0.0, 0.0), (0.32, 0.0), (0.34, 0.5), (0.2, 0.62), (0.08, 0.66)], loc=(-1.5, 1.3, 0)); link(can, m_metal((0.75, 0.6, 0.45), 0.35))
    cine_lights(1.0, key=1000, rim=900, rimcol=(1.0, 0.8, 0.6))
    camera((0, 0, 0.8), 4.2, 12, -95, 80, 2.0, (0, 0, 1.0))

    def anim(t, k):
        sp.rotation_euler = (math.radians(3 * math.sin(2 * math.pi * t)), math.radians(2.5 * math.cos(2 * math.pi * t)), 0)
        s = 1 + 0.03 * math.sin(2 * math.pi * t)
        sp.scale = (s, s, s)
        place_cam(5 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_report():
    # 胡桃木框的沙漏，紫色细沙一直往下流（沙流纹理一圈正好一个循环）
    table(rot=math.radians(90))
    wd = m_wood(0.5, 2.0)
    for z in (0.04, 1.66):
        d = cyl('cap', 0.5, 0.08, (0, 0, z), 64, 0.015); link(d, wd)
    for i in range(3):
        a = i / 3 * 2 * math.pi + 0.5
        p = cyl('post', 0.03, 1.54, (0.42 * math.cos(a), 0.42 * math.sin(a), 0.85), 24); link(p, wd)
    def gr(z):
        u = max(-0.999, min(0.999, (z - 0.85) / 0.77))
        return max(0.03, 0.05 + 0.31 * (abs(u) ** 0.7) * (1 - abs(u) ** 6) ** 0.5)
    prof = [(gr(0.08 + 1.54 * i / 40), 0.08 + 1.54 * i / 40) for i in range(41)]
    gl = revolve('glass', prof, cap_bottom=False, solid=0.01); link(gl, m_glass())
    sand_m, snt, spp = m_plain((AC['purple'][0] * 0.8, AC['purple'][1] * 0.8, AC['purple'][2] * 0.9), 0.9, name='sand')
    noise_bump(snt, spp, 400, 0.3)
    # 下面的沙堆、上面剩的沙（漏斗形）
    pz = [0.1 + i * 0.02 for i in range(13)]
    pile = revolve('pile', [(0.0, 0.42)] + [((gr(z) - 0.012) * min(1.0, (0.42 - z) / 0.12), z) for z in reversed(pz)], cap_bottom=False); link(pile, sand_m)
    tz = [0.98 + i * 0.025 for i in range(13)]
    top = revolve('top', [(0.0, 0.96)] + [(gr(z) - 0.012, z) for z in tz] + [(0.0, tz[-1] + 0.03)], cap_bottom=False); link(top, sand_m)
    st = cyl('stream', 0.008, 0.6, (0, 0, 0.71), 16)
    sm, nt2, p2 = m_plain((0.5, 0.25, 0.6), 0.9, name='stream')
    nz = nt2.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 40
    tc = nt2.nodes.new('ShaderNodeTexCoord'); mp = nt2.nodes.new('ShaderNodeMapping'); mp.name = 'flow'
    nt2.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt2.links.new(mp.outputs['Vector'], nz.inputs['Vector'])
    cr = nt2.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position = 0.45
    nt2.links.new(nz.outputs['Fac'], cr.inputs['Fac'])
    nt2.links.new(cr.outputs['Color'], p2.inputs['Base Color'])
    link(st, sm)
    cine_lights(1.1, key=1000, rim=1200)
    camera((0, 0, 0.85), 5.4, 8, -94, 75, 2.2, (0, 0, 0.85))

    def anim(t, k):
        mp.inputs['Location'].default_value[2] = t * 0.5  # 纹理每圈往下走一段，像沙子在流
        place_cam(7 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_self():
    # 两本叠着的旧书上，一只粉色釉花瓶，插一枝尤加利，叶子轻轻晃
    table(rot=math.radians(90))
    b1 = box('b1', (1.4, 1.0, 0.2), (0, 0, 0.1), 0.02); link(b1, m_tex('lin1', 'tex_linen.jpg', 0.85, 2.0, tint=(0.55, 0.42, 0.32)))
    b2 = box('b2', (1.2, 0.9, 0.16), (0.05, 0.02, 0.28), 0.02, rot=(0, 0, math.radians(-8))); link(b2, m_tex('lin2', 'tex_linen.jpg', 0.85, 2.0, tint=(0.85, 0.8, 0.7)))
    vase = revolve('vase', [(0.0, 0.0), (0.2, 0.0), (0.26, 0.12), (0.27, 0.32), (0.14, 0.6), (0.085, 0.75), (0.1, 0.82), (0.11, 0.84)], loc=(0, 0, 0.36), solid=0.02)
    link(vase, m_ceramic(AC['pink'], 0.1))
    br = empty('branch', (0, 0, 1.0))
    stem = cyl('stem', 0.01, 1.1, (0.08, 0, 1.55), 12, rot=(0, math.radians(8), 0)); link(stem, m_plain((0.35, 0.3, 0.2), 0.6)[0]); parent_to(stem, br)
    lm = m_leaf((0.26, 0.42, 0.30), 0.15)
    for i in range(11):
        z = 1.2 + i * 0.085; sgn = 1 if i % 2 else -1
        x = 0.08 + (z - 1.0) * 0.14
        lf = blob('eu%d' % i, 0.09 - i * 0.003, (x + sgn * 0.08, 0, z), (1, 0.12, 1)); lf.rotation_euler = (math.radians(20), sgn * math.radians(25), sgn * math.radians(60))
        link(lf, lm); parent_to(lf, br)
    cine_lights(1.1, key=900, rim=1000)
    camera((0, 0, 0.9), 5.2, 10, -92, 70, 2.0, (0, 0, 0.9))

    def anim(t, k):
        br.rotation_euler = (math.radians(1.8 * math.sin(2 * math.pi * t)), math.radians(2.5 * math.sin(2 * math.pi * t + 1)), 0)
        place_cam(6 * math.sin(2 * math.pi * t), 0)
    return anim


def candle(loc=(0, 0, 0), holder_col=AC['red'], h=0.7):
    hold = revolve('holder', [(0.0, 0.0), (0.3, 0.0), (0.34, 0.05), (0.35, 0.3), (0.36, 0.32)], loc=loc, solid=0.03); link(hold, m_ceramic(holder_col, 0.12))
    wax = cyl('wax', 0.27, h, (loc[0], loc[1], loc[2] + 0.04 + h / 2), 64, 0.02)
    m, nt, p = m_plain((0.95, 0.9, 0.8), 0.45, sss=0.6, name='wax'); setp(p, 'Subsurface Radius', (1.0, 0.6, 0.3)); link(wax, m)
    # 2.9.3：点着的蜡烛上半截被火苗照透，发暖光（用高度渐变的自发光假装透光）
    tc = nt.nodes.new('ShaderNodeTexCoord'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Generated'], sp.inputs['Vector'])
    gr = nt.nodes.new('ShaderNodeValToRGB'); g = gr.color_ramp
    g.elements[0].position = 0.5; g.elements[0].color = (0, 0, 0, 1)
    g.elements[1].position = 1.0; g.elements[1].color = (1.0, 0.42, 0.12, 1)
    nt.links.new(sp.outputs['Z'], gr.inputs['Fac'])
    ec = p.inputs.get('Emission Color') or p.inputs.get('Emission')
    nt.links.new(gr.outputs['Color'], ec); setp(p, 'Emission Strength', 2.2)
    top = loc[2] + 0.04 + h
    wick = cyl('wick', 0.008, 0.09, (loc[0], loc[1], top + 0.03), 8); link(wick, m_plain((0.05, 0.04, 0.03), 0.8)[0])
    fl = blob('flame', 0.05, (loc[0], loc[1], top + 0.14), (1, 1, 2.6), sub=3)
    fm, fe = m_flame(); link(fl, fm)
    lt = point('flamelight', (loc[0], loc[1], top + 0.16), 60, (1.0, 0.55, 0.22), 0.04)
    # 2.9.3：蜡烛顶上一圈被火苗照透的暖光（真蜡烛点着时上半截会发亮）
    return fl, fe, lt, top


def scene_focus():
    # 专注：红釉烛台里一根蜡烛，火苗一直在轻轻跳
    table(rot=math.radians(90), dark=0.7)
    fl, fe, lt, top = candle()
    cine_lights(1.0, key=180, rim=260, fill=20)
    camera((0, 0, 0.6), 3.6, 10, -92, 80, 1.8, (0, 0, 0.7))

    def anim(t, k):
        r = random.Random(int(t * 1000))
        sx = 1 + 0.08 * math.sin(2 * math.pi * t * 3) + r.uniform(-0.04, 0.04)
        fl.scale = (sx, sx, 2.6 * (1 + 0.1 * math.sin(2 * math.pi * t * 2 + 1)))
        fl.location.x = 0.008 * math.sin(2 * math.pi * t * 2)
        e = 0.85 + 0.15 * math.sin(2 * math.pi * t * 3)
        fe.inputs['Strength'].default_value = 6 * e; lt.data.energy = 60 * e
        place_cam(4 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_night():
    # 夜晚：床头柜上一盏月球灯，暖光慢慢呼吸，窗外一点蓝
    table(rot=math.radians(90), dark=0.6)
    st = cyl('stand', 0.32, 0.06, (0, 0, 0.03), 64, 0.01); link(st, m_wood(0.5, 3.0))
    moon = blob('moon', 0.55, (0, 0, 0.62), sub=5)
    m, nt, p = mat('moon')
    n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3.5; n.inputs['Detail'].default_value = 8
    vo = nt.nodes.new('ShaderNodeTexVoronoi'); vo.inputs['Scale'].default_value = 5
    cr = nt.nodes.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position = 0.3; cr.color_ramp.elements[1].position = 0.7; cr.color_ramp.elements[0].color = (0.35, 0.27, 0.18, 1); cr.color_ramp.elements[1].color = (1.0, 0.86, 0.62, 1)
    nt.links.new(n.outputs['Fac'], cr.inputs['Fac']); nt.links.new(cr.outputs['Color'], p.inputs['Base Color'])
    b = nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = 0.25
    mxb = nt.nodes.new('ShaderNodeMath'); mxb.operation = 'ADD'; nt.links.new(vo.outputs['Distance'], mxb.inputs[0]); nt.links.new(n.outputs['Fac'], mxb.inputs[1]); nt.links.new(mxb.outputs[0], b.inputs['Height']); nt.links.new(b.outputs['Normal'], p.inputs['Normal'])
    setp(p, ['Subsurface Weight', 'Subsurface'], 1.0); setp(p, 'Subsurface Radius', (1.0, 0.8, 0.5)); p.inputs['Roughness'].default_value = 0.7
    em = nt.nodes.new('ShaderNodeEmission'); em.inputs['Color'].default_value = (1.0, 0.72, 0.4, 1); em.inputs['Strength'].default_value = 1.6
    nt.links.new(cr.outputs['Color'], em.inputs['Color'])
    lw = nt.nodes.new('ShaderNodeLayerWeight'); lw.inputs['Blend'].default_value = 0.4
    ad = nt.nodes.new('ShaderNodeAddShader')
    nt.links.new(p.outputs['BSDF'], ad.inputs[0]); nt.links.new(em.outputs['Emission'], ad.inputs[1])
    nt.links.new(ad.outputs['Shader'], nt.nodes['Material Output'].inputs['Surface'])
    link(moon, m)
    inner = point('inner', (0, 0, 0.62), 120, (1.0, 0.7, 0.4), 0.3)
    area('window', (1.5, 2.6, 1.6), 2.0, 600, (0.4, 0.45, 1.0), (0, 0, 0.6))
    area('key', (-2.4, -2.0, 2.4), 2.0, 35, WARM, (0, 0, 0.6))
    camera((0, 0, 0.6), 4.2, 10, -94, 75, 2.0, (0, 0, 0.6))

    def anim(t, k):
        e = 1 + 0.18 * math.sin(2 * math.pi * t)
        em.inputs['Strength'].default_value = 1.6 * e; inner.data.energy = 120 * e
        moon.rotation_euler = (0, 0, math.radians(20 * t))
        place_cam(5 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_brain():
    # 想清楚再行动：靛蓝漆木底座的牛顿摆，钢珠来回碰撞
    table(rot=math.radians(90))
    base = box('base', (1.7, 0.9, 0.12), (0, 0, 0.06), 0.03)
    m, nt, p = m_plain(tuple(c * 0.7 for c in AC['indigo']), 0.2, name='lacquer'); setp(p, ['Coat Weight', 'Clearcoat'], 1.0); link(base, m)
    met = m_metal((0.92, 0.9, 0.87), 0.06)
    H = 1.15
    for y in (-0.32, 0.32):
        for x in (-0.75, 0.75):
            link(cyl('post', 0.018, H, (x, y, 0.12 + H / 2), 16), met)
        link(cyl('bar', 0.018, 1.5, (0, y, 0.12 + H), 16, rot=(0, math.radians(90), 0)), met)
    R = 0.1; pend = []
    for i in range(5):
        x = (i - 2) * 2 * R * 1.002
        pv = empty('pv%d' % i, (x, 0, 0.12 + H))
        ball = blob('ball%d' % i, R, (x, 0, 0.12 + H - 0.78), sub=4); link(ball, met); parent_to(ball, pv)
        for y in (-0.32, 0.32):
            ln = Vector((0, y, 0.78))
            s = cyl('str', 0.003, ln.length, (x, y / 2, 0.12 + H - 0.39), 6)
            s.rotation_euler = (-math.atan2(y, 0.78), 0, 0); link(s, m_plain((0.85, 0.85, 0.85), 0.4)[0]); parent_to(s, pv)
        pend.append(pv)
    cine_lights(1.1, key=900, rim=1100)
    camera((0, 0, 0.75), 4.8, 12, -98, 70, 2.4, (0, 0, 0.7))

    def anim(t, k):
        c = math.cos(2 * math.pi * t)
        a = math.radians(32)
        pend[0].rotation_euler = (0, -a * max(0.0, c) ** 0.9 if c > 0 else 0, 0)
        pend[4].rotation_euler = (0, a * max(0.0, -c) ** 0.9 if c < 0 else 0, 0)
        place_cam(4 * math.sin(2 * math.pi * t), 0)
    return anim


# ---- 透明底小模型 ----

def scene_orb(fill):
    # 进度：一只圆玻璃罐慢慢装满鲜榨橙汁，橙汁轻轻晃（fill 0~1）
    shadow_catcher()
    co = cyl('coaster', 0.48, 0.05, (0, 0, 0.025), 64, 0.015); link(co, m_wood(0.75, 3.0))
    R, c0 = 0.62, 0.05 + 0.62
    prof = []
    for i in range(0, 34):
        a = math.radians(-80 + i * 5)
        prof.append((R * math.cos(a), c0 + R * math.sin(a)))
    prof = [(0.0, prof[0][1])] + prof + [(0.32, prof[-1][1] + 0.08), (0.34, prof[-1][1] + 0.1)]
    jar = revolve('jar', prof, cap_bottom=False, solid=0.018); link(jar, m_glass())
    liq = None
    if fill > 0.01:
        Ri = R - 0.025
        zb = c0 - Ri * math.sin(math.radians(80)) + 0.01
        zt = zb + (c0 + Ri * 0.86 - zb) * fill
        lp = [(0.0, zb)]
        n = 24
        for i in range(n + 1):
            z = zb + (zt - zb) * i / n
            lp.append((math.sqrt(max(0.0, Ri * Ri - (z - c0) ** 2)) - 0.004, z))
        body = revolve('juice', lp, cap_bottom=False, sub=1); juice = m_liquid((1.0, 0.48, 0.06), 0.04, 0.85)
        link(body, juice)
        rt = math.sqrt(max(0.0, Ri * Ri - (zt - c0) ** 2)) - 0.004
        liq = polar_disk('juicetop', rt, zt, 16, 72); link(liq, juice)
        # 果肉小颗粒浮在表面附近
        pm = m_plain((1.0, 0.62, 0.15), 0.3, sss=0.5, name='pulp')[0]
        for i in range(10):
            a = random.uniform(0, 6.28); r = random.uniform(0, rt * 0.8)
            bb = blob('pulp%d' % i, 0.012, (r * math.cos(a), r * math.sin(a), zt - random.uniform(0.01, 0.12)), (1, 0.5, 0.5), sub=1); link(bb, pm)
    cine_lights(1.0, key=900, rim=900)
    camera((0, 0, 0.7), 4.8, 14, -92, 70, 5.6, (0, 0, 0.7))

    def anim(t, k):
        if liq is not None:
            ripple(liq, t, 0.012, 18, (0, 0), 'slosh')
        place_cam(8 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_stones():
    # 空白时刻：一小堆河边鹅卵石叠在苔藓上
    shadow_catcher()
    moss = blob('moss', 0.9, (0, 0, -0.55), (1, 0.8, 0.7), noise=0.12, sub=4, seed=2)
    link(moss, m_tex('moss', 'tex_moss.jpg', 0.9, 1.5, bump=0.6))
    stm = []
    z = 0.06
    specs = [(0.42, 0.17, (0.62, 0.6, 0.56)), (0.34, 0.15, (0.48, 0.45, 0.42)), (0.27, 0.13, (0.7, 0.66, 0.6)), (0.2, 0.11, (0.42, 0.4, 0.37)), (0.13, 0.09, (0.66, 0.62, 0.55))]
    for i, (r, h, col) in enumerate(specs):
        s = blob('st%d' % i, r, (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), z + h * 0.5), (1, 0.85, h / r * 0.62), noise=0.04, sub=4, seed=i)
        s.rotation_euler = (0, 0, random.uniform(0, 3))
        link(s, m_tex('stone%d' % i, 'tex_stone.jpg', 0.6, 2.0, bump=0.25, tint=col))
        z += h * 0.88
    cine_lights(1.0, key=900, rim=1000)
    camera((0, 0, 0.45), 4.0, 10, -92, 70, 5.6, (0, 0, 0.45))

    def anim(t, k):
        place_cam(14 * math.sin(2 * math.pi * t), 0.02 * math.cos(2 * math.pi * t))
    return anim


def scene_book():
    # 读书：一本摊开的旧书（橙色布面精装），书页一张一张轻轻翻动
    shadow_catcher()
    hinge, parts = notebook(AC['orange'], (0.86, 0.78, 0.62), 0)
    cine_lights(1.0, key=450, rim=700)
    camera((0, 0, 0.1), 4.0, 34, -96, 60, 5.6, (0, 0, 0.1))

    def anim(t, k):
        hinge.rotation_euler = (0, math.radians(-10 - 40 * (1 - k) / 2), 0)
        place_cam(5 * k, 0)
    return anim


def scene_meet():
    # 见面：木托盘上两杯咖啡面对面，一杯绿釉一杯米白
    shadow_catcher()
    tray = box('tray', (2.0, 1.1, 0.06), (0, 0, 0.03), 0.02); link(tray, m_wood(0.85, 2.0))
    cups = []
    for x, col in ((-0.48, AC['green']), (0.48, (0.93, 0.9, 0.84))):
        cp = revolve('cup', [(0.0, 0.0), (0.18, 0.0), (0.22, 0.05), (0.3, 0.38), (0.32, 0.42)], loc=(x, 0, 0.06), solid=0.03); link(cp, m_ceramic(col, 0.1))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.03, location=(x + (0.3 if x > 0 else -0.3), 0, 0.3), rotation=(math.radians(90), 0, 0)); h = smooth(bpy.context.object); link(h, cp.data.materials[0])
        cf = polar_disk('cof', 0.29, 0.06 + 0.36, 14, 72); cf.location.x = x
        m, nt, p = m_plain((0.06, 0.025, 0.01), 0.04, name='cof'); setp(p, ['Coat Weight', 'Clearcoat'], 1.0); link(cf, m)
        cups.append(cf)
    cine_lights(1.0, key=1000, rim=900)
    camera((0, 0, 0.3), 4.2, 22, -90, 60, 5.6, (0, 0, 0.3))

    def anim(t, k):
        ripple(cups[0], t, 0.004, 30, (0.1, 0), 'rings'); ripple(cups[1], (t + 0.5) % 1, 0.004, 30, (-0.1, 0), 'rings')
        place_cam(7 * math.sin(2 * math.pi * t), 0)
    return anim


def scene_wave(on_table=False):
    # 冲动来了像水波：一只青色釉的浅碗里，一滴水落下，涟漪一圈圈散开
    table() if on_table else shadow_catcher()
    # 碗做深一点、釉色压暗（深青），水底放几颗鹅卵石：有东西在水下被涟漪扭动，水才看得出来
    bowl = revolve('bowl', [(0.0, 0.0), (0.3, 0.0), (0.42, 0.05), (0.6, 0.24), (0.7, 0.4), (0.72, 0.42)], solid=0.035)
    link(bowl, m_ceramic((0.03, 0.32, 0.4), 0.08))
    for i, (x, y, r) in enumerate([(-0.12, 0.08, 0.09), (0.14, -0.05, 0.07), (0.02, -0.18, 0.06), (0.2, 0.16, 0.05)]):
        pb = blob('peb%d' % i, r, (x, y, 0.035 + r * 0.35), (1.25, 1, 0.55), noise=0.02, seed=i + 1)
        link(pb, m_plain([(0.55, 0.5, 0.44), (0.2, 0.2, 0.22), (0.75, 0.72, 0.66), (0.35, 0.3, 0.27)][i], 0.35)[0])
    water = polar_disk('water', 0.63, 0.32, 56, 128); link(water, m_liquid((0.9, 0.97, 1.0), 0.0, 1.0, 1.33))
    cine_lights(1.0, key=1000, rim=900)
    camera((0, 0, 0.15), 3.0 if on_table else 4.2, 30 if on_table else 34, -92, 60, 2.8 if on_table else 5.6, (0, 0, 0.25))

    def anim(t, k):
        ripple(water, t, 0.02, 20, (0, 0), 'rings')
        place_cam(6 * math.sin(2 * math.pi * t), 0)
    return anim


SCENES = {
    'cover_today': (scene_today, True, 'pingpong'), 'cover_plan': (scene_plan, True, 'pingpong'),
    'cover_guard': (scene_guard, True, 'loop'), 'cover_growth': (scene_growth, True, 'loop'),
    'cover_report': (scene_report, True, 'loop'), 'cover_self': (scene_self, True, 'loop'),
    'art_focus': (scene_focus, True, 'loop'), 'art_night': (scene_night, True, 'loop'), 'art_brain': (scene_brain, True, 'loop'),
    'art_wave': (lambda: scene_wave(True), True, 'loop'),
    'stones': (scene_stones, False, 'loop'), 'book': (scene_book, False, 'pingpong'),
    'meet': (scene_meet, False, 'loop'), 'wave': (scene_wave, False, 'loop'),
}


if __name__ == '__main__':
    if WHAT == 'art_night':
        os.environ.setdefault('ENVS', '0.08')
    if WHAT.startswith('orb_'):
        lv = int(WHAT[4:]); opaque = False; reset(False); anim = scene_orb(lv / 10.0); mode = 'loop'
    else:
        fn, opaque, mode = SCENES[WHAT]
        reset(opaque); anim = fn()
    sc = bpy.context.scene
    if WHAT.startswith('cover_'):
        sc.render.resolution_x, sc.render.resolution_y = (360, 312) if PREVIEW else (600, 520)
    elif WHAT.startswith('art_'):
        sc.render.resolution_x = sc.render.resolution_y = 300 if PREVIEW else 480
    else:
        sc.render.resolution_x = sc.render.resolution_y = 300 if PREVIEW else 500
    n = 1 if PREVIEW else FRAMES
    start = int(os.environ.get('START', '0'))
    for f in range(start, n):
        if mode == 'loop':
            t = f / n; k = math.cos(2 * math.pi * t)
        else:
            t = f / max(1, n - 1); k = math.cos(math.pi * t)
        anim(t, k)
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(OUT, '%s_%02d.png' % (WHAT, f))
        bpy.ops.render.render(write_still=True)
        print('RENDERED', sc.render.filepath, flush=True)
