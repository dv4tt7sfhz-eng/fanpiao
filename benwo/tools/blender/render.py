# 本我 3D：Blender 后台脚本。用法：blender -b -P render.py -- <what> [outdir]
import bpy, sys, math, os
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
WHAT = argv[0] if argv else 'orb'
OUT = argv[1] if len(argv) > 1 else '/home/claude/render_out'
SAMPLES = int(os.environ.get('SAMPLES', '96'))
RES = int(os.environ.get('RES', '840'))
TEX = os.environ.get('TEX', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'textures'))
TEX_TITAN = os.path.join(TEX, 'tex_titan.jpg')
TEX_STONE = os.path.join(TEX, 'tex_stone.jpg')
ENV = os.path.join(TEX, 'env_studio.jpg')
os.makedirs(OUT, exist_ok=True)

# 2.9.1 苹果系统色（深色模式那一套）：每页一个颜色，模型用「阳极氧化铝」上色
def _hex(h):
    h = h.lstrip('#'); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)
APPLE = {'orange': _hex('FF9F0A'), 'blue': _hex('0A84FF'), 'green': _hex('30D158'), 'mint': _hex('63E6E2'),
         'purple': _hex('BF5AF2'), 'pink': _hex('FF375F'), 'cyan': _hex('64D2FF'), 'indigo': _hex('5E5CE6')}
COVER_ACC = {'today': 'orange', 'plan': 'blue', 'guard': 'green', 'growth': 'mint', 'report': 'purple', 'self': 'pink'}
ACC = APPLE.get(os.environ.get('ACC', ''), None)
# 动起来：FRAMES 帧从 +SWAY 度转到 -SWAY 度（App 里来回播放，就是一个慢慢左右转的循环）
FRAMES = int(os.environ.get('FRAMES', '1'))
SWAY = float(os.environ.get('SWAY', '22'))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = False  # Ubuntu 的 Blender 没带降噪器，靠采样数+缩小来去噪
    sc.cycles.sample_clamp_indirect = 3.0
    sc.cycles.blur_glossy = 1.0
    sc.cycles.max_bounces = 16
    sc.cycles.transmission_bounces = 16
    sc.cycles.glossy_bounces = 8
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.render.film_transparent = True
    sc.cycles.film_transparent_glass = False
    sc.render.resolution_x = RES
    sc.render.resolution_y = RES
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Filmic' if 'Filmic' in [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'AgX'
    sc.view_settings.look = 'Medium High Contrast' if sc.view_settings.view_transform == 'Filmic' else 'None'
    sc.cycles.sample_clamp_direct = 8.0
    # 世界：生成的摄影棚全景图，只给反射用（背景透明）
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    nt = w.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputWorld')
    bg = nt.nodes.new('ShaderNodeBackground'); bg.inputs['Strength'].default_value = float(os.environ.get('ENVS', '0' if os.environ.get('COVER') else '1.2'))
    if os.path.exists(ENV):
        env = nt.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(ENV)
        nt.links.new(env.outputs['Color'], bg.inputs['Color'])
    else:
        bg.inputs['Color'].default_value = (0.05, 0.055, 0.065, 1)
    # 只有「反光」看得到摄影棚；穿过玻璃看到的是深色（App 是深色底）
    dark = nt.nodes.new('ShaderNodeBackground'); dark.inputs['Color'].default_value = (0.0, 0.0, 0.0, 1) if os.environ.get('COVER') else (0.012, 0.012, 0.013, 1)
    lp = nt.nodes.new('ShaderNodeLightPath')
    mix = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(lp.outputs['Is Glossy Ray'], mix.inputs['Fac'])
    nt.links.new(dark.outputs['Background'], mix.inputs[1]); nt.links.new(bg.outputs['Background'], mix.inputs[2])
    nt.links.new(mix.outputs['Shader'], out.inputs['Surface'])
    return sc


def area(name, loc, size, energy, color=(1, 1, 1), target=(0, 0, 0)):
    d = bpy.data.lights.new(name, 'AREA'); d.size = size; d.energy = energy; d.color = color
    o = bpy.data.objects.new(name, d); bpy.context.collection.objects.link(o)
    o.location = loc
    direction = Vector(target) - Vector(loc)
    o.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    return o


def studio(scale=1.0):
    area('key', (-3 * scale, -3 * scale, 4 * scale), 3 * scale, 700 * scale * scale)
    area('fill', (4 * scale, -2 * scale, 1.5 * scale), 2 * scale, 250 * scale * scale)
    area('rim', (0.5 * scale, 4 * scale, 3 * scale), 2.5 * scale, 600 * scale * scale)
    area('top', (0, 0, 6 * scale), 4 * scale, 300 * scale * scale)


def camera(target=(0, 0, 0), dist=6.0, elev=14, azim=-90, lens=70):
    c = bpy.data.cameras.new('cam'); c.lens = lens
    o = bpy.data.objects.new('cam', c); bpy.context.collection.objects.link(o)
    e, a = math.radians(elev), math.radians(azim)
    t = Vector(target)
    o.location = t + Vector((dist * math.cos(e) * math.cos(a), dist * math.cos(e) * math.sin(a), dist * math.sin(e)))
    o.rotation_euler = (t - o.location).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = o
    return o


def node_mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; p = nt.nodes['Principled BSDF']
    return m, nt, p


def set_in(p, names, v):
    for n in names:
        if n in p.inputs:
            p.inputs[n].default_value = v
            return


def mat_titan(scale=1.0, dark=1.0):
    m, nt, p = node_mat('titan')
    tc = nt.nodes.new('ShaderNodeTexCoord')
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale, scale, scale)
    tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = bpy.data.images.load(TEX_TITAN)
    tx.projection = 'BOX'; tx.projection_blend = 0.3
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], tx.inputs['Vector'])
    mul = nt.nodes.new('ShaderNodeMixRGB'); mul.blend_type = 'MULTIPLY'; mul.inputs['Fac'].default_value = 1.0
    mul.inputs['Color2'].default_value = (0.92 * dark, 0.92 * dark, 0.93 * dark, 1)
    nt.links.new(tx.outputs['Color'], mul.inputs['Color1'])
    nt.links.new(mul.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Metallic'].default_value = 1.0
    p.inputs['Roughness'].default_value = 0.34
    # 拉丝纹理也做一点凹凸
    bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.03 if os.environ.get('COVER') else 0.08
    nt.links.new(tx.outputs['Color'], bump.inputs['Height']); nt.links.new(bump.outputs['Normal'], p.inputs['Normal'])
    return m


def mat_anod(col, scale=0.3, rough=0.3):
    m = mat_titan(scale)
    nt = m.node_tree; p = nt.nodes['Principled BSDF']
    mul = [n for n in nt.nodes if n.type == 'MIX_RGB'][0]
    mul.inputs['Color2'].default_value = (*[min(1, c * 1.05 + 0.02) for c in col], 1)
    p.inputs['Roughness'].default_value = rough
    set_in(p, ['Coat Weight', 'Clearcoat'], 0.35)
    return m


def mat_glass(rough=0.02, tint=(0.97, 0.97, 0.98)):
    m, nt, p = node_mat('glass')
    p.inputs['Base Color'].default_value = (*tint, 1)
    set_in(p, ['Transmission Weight', 'Transmission'], 1.0)
    p.inputs['Roughness'].default_value = rough
    p.inputs['IOR'].default_value = 1.45
    return m


def mat_liquid(glow=1.6, top=0.0, col=None):
    m, nt, p = node_mat('liquid')
    if top > 0:
        # 液面（朝上的面）发光更亮，侧面更像镜面水银
        geo = nt.nodes.new('ShaderNodeNewGeometry'); sep = nt.nodes.new('ShaderNodeSeparateXYZ')
        mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value = 0.9; mr.inputs['From Max'].default_value = 1.0
        mr.inputs['To Min'].default_value = glow; mr.inputs['To Max'].default_value = glow + top
        nt.links.new(geo.outputs['Normal'], sep.inputs['Vector']); nt.links.new(sep.outputs['Z'], mr.inputs['Value'])
        nt.links.new(mr.outputs['Result'], p.inputs['Emission Strength'])
    col = col or ACC
    p.inputs['Base Color'].default_value = (*(col or (0.86, 0.87, 0.9)), 1)
    p.inputs['Metallic'].default_value = 1.0 if col is None else 0.6
    p.inputs['Roughness'].default_value = 0.06 if col is None else 0.12
    set_in(p, ['Emission Color', 'Emission'], (*(col or (0.93, 0.95, 1.0)), 1))
    set_in(p, ['Emission Strength'], glow)
    set_in(p, ['Coat Weight', 'Clearcoat'], 0.6)
    return m


def mat_stone():
    m, nt, p = node_mat('stone')
    tc = nt.nodes.new('ShaderNodeTexCoord')
    tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = bpy.data.images.load(TEX_STONE)
    tx.projection = 'BOX'; tx.projection_blend = 0.5
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (0.7, 0.7, 0.7)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], tx.inputs['Vector'])
    nt.links.new(tx.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = 0.42
    set_in(p, ['Coat Weight', 'Clearcoat'], 0.25)
    bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.25
    nt.links.new(tx.outputs['Color'], bump.inputs['Height']); nt.links.new(bump.outputs['Normal'], p.inputs['Normal'])
    return m


def mat_pages():
    m, nt, p = node_mat('pages')
    tc = nt.nodes.new('ShaderNodeTexCoord')
    wv = nt.nodes.new('ShaderNodeTexWave'); wv.wave_type = 'BANDS'; wv.bands_direction = 'X'
    wv.inputs['Scale'].default_value = 260; wv.inputs['Distortion'].default_value = 0.5
    nt.links.new(tc.outputs['Object'], wv.inputs['Vector'])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.7, 0.72, 0.75, 1); ramp.color_ramp.elements[1].color = (0.93, 0.94, 0.96, 1)
    nt.links.new(wv.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], p.inputs['Base Color'])
    p.inputs['Roughness'].default_value = 0.55
    set_in(p, ['Emission Color', 'Emission'], (0.8, 0.88, 1.0, 1))
    set_in(p, ['Emission Strength'], 0.04)
    return m


def link(obj, mat):
    obj.data.materials.clear(); obj.data.materials.append(mat)
    return obj


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def pivot(center=(0, 0, 0), skip=()):
    e = bpy.data.objects.new('pivot', None); bpy.context.collection.objects.link(e); e.location = center
    bpy.context.view_layer.update()
    for o in list(bpy.context.scene.objects):
        if o is e or o.type not in ('MESH', 'CURVE') or o.name.startswith('Plane') or o in skip or o.parent:
            continue
        mw = o.matrix_world.copy(); o.parent = e; o.matrix_world = mw
    return e


def render_anim(name, piv, tilt=0.0, ripple=None):
    if FRAMES <= 1:
        return render(name)
    for f in range(FRAMES):
        k = math.cos(math.pi * f / (FRAMES - 1))  # +1 → -1，两头慢中间快
        piv.rotation_euler = (math.radians(tilt * k), math.radians(tilt * 0.6 * math.sin(math.pi * f / (FRAMES - 1))), math.radians(SWAY * k))
        if ripple is not None:
            ripple.location = (0.35 * k, 0.2 * math.sin(math.pi * f / (FRAMES - 1)), 0)
        bpy.context.view_layer.update()
        render('%s_%02d' % (name, f))


def render(name):
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(OUT, name + '.png')
    bpy.ops.render.render(write_still=True)
    print('RENDERED', sc.render.filepath)


# ---------- 物体 ----------

def build_orb(fill):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=1.0)
    shell = bpy.context.object; smooth(shell)
    sol = shell.modifiers.new('s', 'SOLIDIFY'); sol.thickness = 0.035; sol.offset = -1
    link(shell, mat_glass())
    bpy.ops.mesh.primitive_torus_add(major_radius=1.04, minor_radius=0.075, major_segments=128, minor_segments=32)
    ring = bpy.context.object; smooth(ring); link(ring, mat_titan(2.0))
    # 环上下两条细亮线
    for z in (0.045, -0.045):
        bpy.ops.mesh.primitive_torus_add(major_radius=1.07, minor_radius=0.006, major_segments=128, minor_segments=12, location=(0, 0, z))
        line = bpy.context.object; smooth(line); link(line, mat_liquid(0.35, col=(0.9, 0.9, 0.92)))
    if fill > 0.005:
        r = 0.955
        bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=r)
        liq = bpy.context.object; smooth(liq)
        h = -r + 2 * r * fill  # 液面高度
        bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, h - 1.5))
        cut = bpy.context.object; cut.scale = (1.5, 1.5, 1.5)
        b = liq.modifiers.new('b', 'BOOLEAN'); b.operation = 'INTERSECT'; b.object = cut
        try:
            b.solver = 'EXACT'
        except Exception:
            pass
        cut.hide_render = True; cut.hide_viewport = True
        link(liq, mat_liquid(0.08 + 0.12 * fill, top=0.5)); liq['liquid'] = 1
        globals()['LIQ'] = liq
    else:
        # 空的时候底部一点很弱的光
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=0.25, location=(0, 0, -0.86))
        g = bpy.context.object; g.scale = (1.6, 1.6, 0.25); smooth(g); link(g, mat_liquid(0.6))


def build_stones():
    st = mat_stone()
    spec = [((0, 0, 0), (1.05, 0.95, 0.42), 8), ((0.06, -0.04, 0.62), (0.78, 0.7, 0.34), -14),
            ((-0.03, 0.03, 1.1), (0.55, 0.5, 0.26), 22), ((0.02, 0.0, 1.45), (0.34, 0.31, 0.18), -6)]
    for i, (loc, sc_, rot) in enumerate(spec):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=1.0, location=loc)
        o = bpy.context.object; o.scale = sc_; o.rotation_euler = (math.radians(3 * (i % 2 * 2 - 1)), math.radians(2), math.radians(rot)); smooth(o)
        tx = bpy.data.textures.new('n%d' % i, 'CLOUDS'); tx.noise_scale = 0.9
        d = o.modifiers.new('d', 'DISPLACE'); d.texture = tx; d.strength = 0.06; d.mid_level = 0.5
        link(o, st)
    # 顶上悬一小颗钛金属珠，点题「科幻」
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=0.11, location=(0.02, 0, 1.78))
    o = bpy.context.object; smooth(o); link(o, mat_liquid(0.3))


def build_book():
    import bmesh
    titan = mat_anod(ACC, 0.35) if ACC else mat_titan(0.35, 1.0); pages = mat_pages(); glow = mat_liquid(0.8)
    W, D = 1.35, 1.9

    def half(sign):
        me = bpy.data.meshes.new('p'); o = bpy.data.objects.new('p', me); bpy.context.collection.objects.link(o)
        bm = bmesh.new(); nu, nv = 60, 4; vs = []
        for i in range(nu + 1):
            x = i / nu * W
            z = 0.2 * (1 - (1 - x / W) ** 3) - 0.03 * (x / W) ** 2
            vs.append([bm.verts.new((sign * x, (j / nv - 0.5) * D, z)) for j in range(nv + 1)])
        for i in range(nu):
            for j in range(nv):
                f = (vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1])
                bm.faces.new(f if sign > 0 else f[::-1])
        bm.to_mesh(me); bm.free(); smooth(o)
        so = o.modifiers.new('s', 'SOLIDIFY'); so.thickness = 0.16; so.offset = -1
        link(o, pages)
        # 封面：书页下面一块钛板
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sign * (W / 2 + 0.03), 0, -0.02))
        c = bpy.context.object; c.scale = (W + 0.06, D + 0.1, 0.04); c.rotation_euler = (0, sign * math.radians(-3), 0)
        bv = c.modifiers.new('bv', 'BEVEL'); bv.width = 0.015; bv.segments = 3
        link(c, titan)
    half(1); half(-1)
    # 书脊
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.07, depth=D + 0.1, location=(0, 0, -0.03), rotation=(math.radians(90), 0, 0))
    sp = bpy.context.object; smooth(sp); link(sp, titan)
    # 书页中间升起的几颗光点
    for (x, y, z, r) in [(0.1, -0.2, 0.55, 0.05), (-0.25, 0.3, 0.8, 0.035), (0.35, 0.15, 1.0, 0.03), (-0.05, -0.05, 1.25, 0.022)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r, location=(x, y, z))
        d = bpy.context.object; smooth(d); link(d, glow)
    # 一条发光书签
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.05, -D / 2 - 0.25, -0.05)); b = bpy.context.object
    b.scale = (0.07, 0.5, 0.006); b.rotation_euler = (math.radians(-12), 0, math.radians(4)); link(b, glow)


def bubble(loc, w, h, mat, flip=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o = bpy.context.object; o.scale = (w, 0.42, h)
    bv = o.modifiers.new('bv', 'BEVEL'); bv.width = min(w, h) * 0.45; bv.segments = 12; bv.limit_method = 'NONE'
    sd = o.modifiers.new('sd', 'SUBSURF'); sd.levels = 2; sd.render_levels = 2
    smooth(o); link(o, mat)
    sx = -1 if flip else 1
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=0.2, radius2=0.0, depth=0.5,
                                    location=(loc[0] + sx * w * 0.28, loc[1], loc[2] - h / 2 - 0.12))
    c = bpy.context.object; c.rotation_euler = (math.radians(180), math.radians(-sx * 25), 0); c.scale = (1, 0.8, 1)
    smooth(c); link(c, mat)


def build_bubbles():
    bubble((-0.35, 0.35, 0.35), 1.7, 1.05, mat_anod(ACC, 0.35, 0.22) if ACC else mat_titan(0.35))
    bubble((0.45, -0.35, -0.45), 1.5, 0.95, mat_glass(0.08), flip=True)
    # 三个发光的小点（在打字…）
    for i in range(3):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.085, location=(0.15 + 0.3 * i, -0.62, -0.45))
        o = bpy.context.object; smooth(o); link(o, mat_liquid(0.6, col=(0.95, 0.95, 0.96)))


def build_wave():
    import bmesh
    me = bpy.data.meshes.new('wave'); o = bpy.data.objects.new('wave', me); bpy.context.collection.objects.link(o)
    bm = bmesh.new()
    nu, nv = 220, 40
    verts = []
    for i in range(nu + 1):
        u = i / nu
        row = []
        for j in range(nv + 1):
            v = j / nv - 0.5
            ang = u * math.pi * 2.2
            # 一条卷起来的丝带：沿 x 前进，上下起伏，并且绕自身扭转
            x = (u - 0.5) * 3.4
            y = 0.35 * math.sin(ang * 0.5)
            z = 0.55 * math.sin(ang) + 0.18 * math.sin(ang * 2 + 1)
            tw = ang * 0.45 + 0.4
            row.append(bm.verts.new((x, y + v * 0.9 * math.cos(tw), z + v * 0.9 * math.sin(tw))))
        verts.append(row)
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((verts[i][j], verts[i + 1][j], verts[i + 1][j + 1], verts[i][j + 1]))
    bm.to_mesh(me); bm.free(); smooth(o)
    sol = o.modifiers.new('s', 'SOLIDIFY'); sol.thickness = 0.1
    sd = o.modifiers.new('sd', 'SUBSURF'); sd.levels = 1; sd.render_levels = 2
    link(o, mat_liquid(0.3))
    # 几颗溅起来的水珠
    for (x, y, z, r) in [(1.55, 0.1, 0.85, 0.07), (1.35, -0.2, 1.05, 0.045), (-1.6, 0.2, -0.75, 0.06)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x, y, z))
        d = bpy.context.object; smooth(d); link(d, mat_liquid(0.4))


def frame(margin=1.12, elev=14, azim=-90, lens=70):
    pts = []
    for o in bpy.context.scene.objects:
        if o.type == 'MESH' and not o.hide_render:
            pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2; rad = (hi - lo).length / 2
    fov = 2 * math.atan(36 / 2 / lens)
    dist = rad * margin / math.sin(fov / 2)
    camera(ctr, dist, elev, azim, lens)
    studio(max(1.0, rad / 1.2))


# ---------- 2.8 封面：像苹果官网产品图，一个物体 + 黑色镜面地面，不发光 ----------

FLOOR_R = 1.5


def floor():
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    f = bpy.context.object
    m, nt, p = node_mat('floor')
    p.inputs['Base Color'].default_value = (0.0, 0.0, 0.0, 1)
    p.inputs['Roughness'].default_value = 0.18
    # 反光从物体脚下往外慢慢变黑，和黑背景接上，看不到地平线
    tc = nt.nodes.new('ShaderNodeTexCoord')
    ln = nt.nodes.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'
    mr = nt.nodes.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = FLOOR_R * 0.5; mr.inputs['From Max'].default_value = FLOOR_R * 1.6
    mr.inputs['To Min'].default_value = 0.3; mr.inputs['To Max'].default_value = 0.0
    nt.links.new(tc.outputs['Object'], ln.inputs[0]); nt.links.new(ln.outputs['Value'], mr.inputs['Value'])
    for n in ('Specular IOR Level', 'Specular'):
        if n in p.inputs:
            nt.links.new(mr.outputs['Result'], p.inputs[n]); break
    link(f, m)


def mat_polish():
    m, nt, p = node_mat('polish')
    p.inputs['Base Color'].default_value = (0.9, 0.9, 0.91, 1)
    p.inputs['Metallic'].default_value = 1.0
    p.inputs['Roughness'].default_value = 0.08
    return m


def cover_today():
    bpy.ops.mesh.primitive_cylinder_add(vertices=128, radius=0.62, depth=0.22, location=(0, 0, 0.11))
    c = bpy.context.object; bv = c.modifiers.new('bv', 'BEVEL'); bv.width = 0.03; bv.segments = 6; smooth(c); link(c, mat_titan(0.25))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=128, ring_count=64, radius=0.55, location=(0, 0, 0.22 + 0.55))
    sp = bpy.context.object; smooth(sp); link(sp, mat_anod(COL, 0.9, 0.26))


def cover_plan():
    t = mat_anod(COL, 0.3)
    for i in range(5):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-1.0 + i * 0.5, 0, (i + 1) * 0.16))
        o = bpy.context.object; o.scale = (0.5, 1.2, (i + 1) * 0.32)
        bv = o.modifiers.new('bv', 'BEVEL'); bv.width = 0.02; bv.segments = 4; link(o, t)


def cover_guard():
    t = mat_anod(COL, 0.3)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.55)); b = bpy.context.object; b.scale = (1.1, 0.42, 0.9)
    bv = b.modifiers.new('bv', 'BEVEL'); bv.width = 0.14; bv.segments = 10; smooth(b); link(b, t)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.075, major_segments=96, minor_segments=24, location=(0, 0, 1.0), rotation=(math.radians(90), 0, 0))
    sh = bpy.context.object; smooth(sh)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.75)); cut = bpy.context.object; cut.scale = (1.2, 1.2, 0.5); cut.hide_render = True
    bo = sh.modifiers.new('b', 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cut
    link(sh, mat_polish())
    for x in (-0.36, 0.36):
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.075, depth=0.25, location=(x, 0, 1.0 - 0.06))
        l = bpy.context.object; smooth(l); link(l, mat_polish())
    # 锁孔
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.07, depth=0.05, location=(0, -0.215, 0.6), rotation=(math.radians(90), 0, 0))
    k = bpy.context.object; m, nt, p = node_mat('hole'); p.inputs['Base Color'].default_value = (0.01, 0.01, 0.01, 1); link(k, m)


def cover_growth():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=1.0, location=(0, 0, 0.32))
    st = bpy.context.object; st.scale = (0.95, 0.8, 0.34); smooth(st)
    tx = bpy.data.textures.new('n', 'CLOUDS'); tx.noise_scale = 0.9
    d = st.modifiers.new('d', 'DISPLACE'); d.texture = tx; d.strength = 0.05; link(st, mat_stone())
    t = mat_anod(COL, 0.6, 0.22)
    bpy.ops.curve.primitive_bezier_curve_add(location=(0, 0, 0))
    cu = bpy.context.object; sp = cu.data.splines[0]
    pts = [(0.05, 0, 0.6), (-0.02, 0, 1.25)]
    for bp, co in zip(sp.bezier_points, pts):
        bp.co = co; bp.handle_left_type = bp.handle_right_type = 'AUTO'
    cu.data.bevel_depth = 0.025; cu.data.bevel_resolution = 6
    cu.data.materials.append(t)
    for sgn in (1, -1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=0.3, location=(sgn * 0.27, 0, 1.25 + (0.05 if sgn > 0 else 0)))
        lf = bpy.context.object; lf.scale = (1.0, 0.5, 0.12); lf.rotation_euler = (0, math.radians(-sgn * 28), math.radians(sgn * 10)); smooth(lf); link(lf, t)


def cover_report():
    import bmesh
    t = mat_anod(COL, 0.3)
    for z in (0.06, 1.94):
        bpy.ops.mesh.primitive_cylinder_add(vertices=128, radius=0.62, depth=0.12, location=(0, 0, z))
        c = bpy.context.object; bv = c.modifiers.new('bv', 'BEVEL'); bv.width = 0.02; bv.segments = 4; smooth(c); link(c, t)
    for a in range(3):
        ang = a * 2 * math.pi / 3 + 0.5
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.035, depth=1.8, location=(0.56 * math.cos(ang), 0.56 * math.sin(ang), 1.0))
        r = bpy.context.object; smooth(r); link(r, t)
    # 玻璃：车削出来的沙漏形
    me = bpy.data.meshes.new('g'); o = bpy.data.objects.new('g', me); bpy.context.collection.objects.link(o)
    bm = bmesh.new(); prof = []
    for i in range(41):
        z = 0.12 + i / 40 * 1.76; u = (z - 1.0) / 0.88
        prof.append((0.06 + 0.4 * abs(u) ** 0.8, z))
    rings = []
    for (r, z) in prof:
        rings.append([bm.verts.new((r * math.cos(k * 2 * math.pi / 64), r * math.sin(k * 2 * math.pi / 64), z)) for k in range(64)])
    for i in range(len(rings) - 1):
        for k in range(64):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % 64], rings[i + 1][(k + 1) % 64], rings[i + 1][k]))
    bm.to_mesh(me); bm.free(); smooth(o)
    so = o.modifiers.new('s', 'SOLIDIFY'); so.thickness = 0.02
    link(o, mat_glass())
    # 下面一堆银沙，上面剩一点
    bpy.ops.mesh.primitive_cone_add(vertices=96, radius1=0.38, radius2=0.02, depth=0.32, location=(0, 0, 0.28))
    sd = bpy.context.object; smooth(sd); link(sd, mat_liquid(0.05, col=COL))
    bpy.ops.mesh.primitive_cone_add(vertices=96, radius1=0.02, radius2=0.22, depth=0.25, location=(0, 0, 1.22))
    sd2 = bpy.context.object; smooth(sd2); link(sd2, mat_liquid(0.05, col=COL))


def cover_self():
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.0)); o = bpy.context.object; o.scale = (0.9, 0.18, 2.0)
    bv = o.modifiers.new('bv', 'BEVEL'); bv.width = 0.04; bv.segments = 6; link(o, mat_anod(COL, 0.3))


def render_cover(name):
    sc = bpy.context.scene
    sc.render.film_transparent = False
    sc.render.resolution_x = int(os.environ.get('CW', '1200')); sc.render.resolution_y = int(os.environ.get('CH', '1040'))
    global FLOOR_R
    pts = []
    for o in sc.objects:
        if o.type in ('MESH', 'CURVE') and not o.hide_render and o.name != 'Plane':
            pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), 0)); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2; rad = (hi - lo).length / 2
    FLOOR_R = max(hi.x - lo.x, hi.y - lo.y, 1.0)
    floor()
    lens = 85
    w, h = sc.render.resolution_x, sc.render.resolution_y
    fov_v = 2 * math.atan(36 / 2 / lens * min(1.0, h / w))
    fov_h = 2 * math.atan(36 / 2 / lens * min(1.0, w / h))
    need = max((hi.z) / 2 / math.tan(fov_v / 2), (hi.x - lo.x) / 2 / math.tan(fov_h / 2))
    camera(Vector((ctr.x, ctr.y, hi.z * 0.62)), need * 2.0, 8, -90, lens)
    studio(max(1.0, rad / 1.2))
    piv = pivot(Vector((ctr.x, ctr.y, 0)))
    render_anim('cover_' + name, piv)


if __name__ == '__main__':
    if WHAT == 'orb':
        levels = [int(x) for x in os.environ.get('LEVELS', '0,1,2,3,4,5,6,7,8,9,10').split(',')]
        for lv in levels:
            reset(); globals()['LIQ'] = None; build_orb(lv / 10.0)
            liq = globals().get('LIQ'); rip = None
            if liq is not None:
                # 液面轻轻晃：一张噪声纹理跟着一个空物体移动
                rip = bpy.data.objects.new('rip', None); bpy.context.collection.objects.link(rip)
                tx = bpy.data.textures.new('rip', 'CLOUDS'); tx.noise_scale = 0.55
                d = liq.modifiers.new('rip', 'DISPLACE'); d.texture = tx; d.strength = 0.035; d.texture_coords = 'OBJECT'; d.texture_coords_object = rip
            piv = pivot(skip=(liq,) if liq is not None else ())
            camera((0, 0, 0), 5.0, 16, -90, 70); studio()
            render_anim('orb_%02d' % lv, piv, tilt=7.0, ripple=rip)
    elif WHAT.startswith('cover_'):
        os.environ['COVER'] = '1'
        nm = WHAT[6:]; os.environ.setdefault('ACC', COVER_ACC[nm]); globals()['COL'] = APPLE[os.environ['ACC']]
        reset(); globals()[WHAT]()
        render_cover(nm)
    else:
        reset()
        {'stones': build_stones, 'book': build_book, 'bubbles': build_bubbles, 'wave': build_wave}[WHAT]()
        bpy.context.view_layer.update()
        pts = [o.matrix_world @ Vector(c) for o in bpy.context.scene.objects if o.type == 'MESH' and not o.hide_render for c in o.bound_box]
        ctr = sum(pts, Vector()) / len(pts)
        frame(elev={'stones': 10, 'book': 24, 'bubbles': 8, 'wave': 12}[WHAT],
              azim={'stones': -90, 'book': -80, 'bubbles': -100, 'wave': -95}[WHAT], margin=1.25 if FRAMES > 1 else 1.12)
        piv = pivot(ctr)
        render_anim(WHAT, piv, tilt={'stones': 0, 'book': 6, 'bubbles': 5, 'wave': 8}[WHAT])
