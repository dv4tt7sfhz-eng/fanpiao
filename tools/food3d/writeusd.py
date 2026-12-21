import json, sys, os, shutil
from pxr import Usd, UsdGeom, UsdShade, Sdf, Gf, Vt, UsdUtils
data = json.load(open(sys.argv[1])); old = sys.argv[2]; outdir = sys.argv[3]
usdc = os.path.join(outdir, 'food3d.usdc')
if os.path.exists(usdc): os.remove(usdc)
st = Usd.Stage.CreateNew(usdc)
UsdGeom.SetStageUpAxis(st, UsdGeom.Tokens.y); UsdGeom.SetStageMetersPerUnit(st, 1.0)
root = UsdGeom.Xform.Define(st, '/root'); root.AddRotateXYZOp().Set(Gf.Vec3f(-90, 0, 0))
st.SetDefaultPrim(root.GetPrim())
UsdGeom.Scope.Define(st, '/root/_materials')
mats = {}
fallback = dict(f_bowl=(0.95, 0.94, 0.92), f_bun=(0.93, 0.89, 0.8), f_egg=(0.8, 0.6, 0.45), f_chicken=(0.7, 0.35, 0.12), f_bone=(0.93, 0.87, 0.76),
                f_broc=(0.15, 0.4, 0.12), f_stem=(0.55, 0.68, 0.35), f_milk=(0.95, 0.96, 0.98))
def material(name):
    if name in mats: return mats[name]
    m = UsdShade.Material.Define(st, f'/root/_materials/{name}')
    sh = UsdShade.Shader.Define(st, f'/root/_materials/{name}/PreviewSurface'); sh.CreateIdAttr('UsdPreviewSurface')
    sh.CreateInput('diffuseColor', Sdf.ValueTypeNames.Color3f).Set(Gf.Vec3f(*fallback[name]))
    sh.CreateInput('roughness', Sdf.ValueTypeNames.Float).Set(0.5)
    m.CreateSurfaceOutput().ConnectToSource(sh.ConnectableAPI(), 'surface')
    mats[name] = m; return m
paths = {}
for o in data:  # parents come before children in blender order? ensure
    pass
order = [o for o in data if not o['parent']] + [o for o in data if o['parent']]
for o in order:
    base = paths[o['parent']] if o['parent'] else '/root'
    xp = f"{base}/{o['name']}"; paths[o['name']] = xp
    x = UsdGeom.Xform.Define(st, xp)
    if any(abs(v) > 1e-9 for v in o['loc']): x.AddTranslateOp().Set(Gf.Vec3d(*o['loc']))
    m = UsdGeom.Mesh.Define(st, f"{xp}/{o['mesh']}_geo")
    m.CreatePointsAttr(Vt.Vec3fArray([Gf.Vec3f(*p) for p in o['points']]))
    m.CreateFaceVertexCountsAttr(Vt.IntArray(o['counts'])); m.CreateFaceVertexIndicesAttr(Vt.IntArray(o['indices']))
    m.CreateSubdivisionSchemeAttr('none')
    m.CreateNormalsAttr(Vt.Vec3fArray([Gf.Vec3f(*n) for n in o['normals']])); m.SetNormalsInterpolation('faceVarying')
    pv = UsdGeom.PrimvarsAPI(m).CreatePrimvar('st', Sdf.ValueTypeNames.TexCoord2fArray, UsdGeom.Tokens.faceVarying)
    pv.Set(Vt.Vec2fArray([Gf.Vec2f(*u) for u in o['st']]))
    m.CreateExtentAttr(UsdGeom.PointBased.ComputeExtent(m.GetPointsAttr().Get()))
    UsdShade.MaterialBindingAPI.Apply(m.GetPrim()).Bind(material(o['mat']))
# ticket from old file
src = Sdf.Layer.FindOrOpen(old)
Sdf.CopySpec(src, '/root/ticket', st.GetRootLayer(), '/root/ticket')
for mn in ('red', 'gold'):
    Sdf.CopySpec(src, f'/root/_materials/{mn}', st.GetRootLayer(), f'/root/_materials/{mn}')
st.GetRootLayer().Save()
usdz = os.path.join(outdir, 'food3d.usdz')
if os.path.exists(usdz): os.remove(usdz)
print('pkg', UsdUtils.CreateNewUsdzPackage(Sdf.AssetPath(usdc), usdz))
