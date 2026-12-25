# 一份动画代码 → Flutter .frag、Metal、WebGL2。用法：gen.py [输出到哪个 benwo 文件夹]
import re,sys,os
U=[('vec2','uSize'),('float','uTime'),('float','uMix'),('vec2','uTilt'),('vec2','uFocus'),('vec2','uImg'),('float','uExpo'),('float','uGlow'),('vec4','uFade'),('vec3','uInk'),('float','uPhase'),('vec4','uA'),('vec4','uB'),('vec4','uC'),('vec4','uR0'),('vec4','uR1'),('vec4','uR2'),('vec4','uR3')]
N={'float':1,'vec2':2,'vec3':3,'vec4':4}
FX=['air','rain','water','sea','lamp']
D=os.path.dirname(os.path.abspath(__file__)); rd=lambda n:open(f'{D}/{n}.glsl',encoding='utf-8').read()
strip=lambda s:re.sub(r'[ \t]*//.*','',s)
def body(fx): return strip(rd('common'))+strip(rd(fx))
def keep(): # 每个参数都用到，免得编译时被删掉、后面的位置全错
    t=[]
    for ty,n in U: t.append(n if ty=='float' else f'dot({n},{ty}(1.0))')
    return '('+'+'.join(t)+')*1.0e-9'
def tex(s,f): return re.sub(r'TEX\(\s*(IMG|IM2|MAP)\s*,',f,s)
def flutter(fx):
    s='#version 460 core\n#include <flutter/runtime_effect.glsl>\nprecision highp float;\n// 由 tool/scene/gen.py 生成，改 tool/scene/*.glsl\n'
    s+=''.join(f'uniform {t} {n};\n' for t,n in U)+'uniform sampler2D tIMG;\nuniform sampler2D tIM2;\nuniform sampler2D tMAP;\nout vec4 fragColor;\n'
    s+=tex(body(fx),r'texture(t\1,'); return s+f'\nvoid main(){{ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+{keep()},1.0); }}\n'
def webgl(fx):
    s='#version 300 es\nprecision highp float;\nprecision highp int;\n'+''.join(f'uniform {t} {n};\n' for t,n in U)+'uniform sampler2D tIMG,tIM2,tMAP;\nout vec4 fragColor;\n'
    return s+tex(body(fx),r'texture(t\1,')+'\nvoid main(){ vec2 fc=vec2(gl_FragCoord.x,uSize.y-gl_FragCoord.y); fragColor=vec4(render(fc/uSize,fc),1.0); }\n'
def metal():
    o='// 由 tool/scene/gen.py 生成，改 tool/scene/*.glsl\n#include <metal_stdlib>\nusing namespace metal;\nconstexpr sampler sm(filter::linear, address::clamp_to_edge);\nstruct SceneU { float v[%d]; };\nstruct SceneV { float4 pos [[position]]; };\nvertex SceneV scene_v(uint i [[vertex_id]]){ float2 p=float2((i<<1)&2,i&2); SceneV o; o.pos=float4(p*2.0-1.0,0.0,1.0); return o; }\n'%sum(N[t] for t,_ in U)
    for fx in FX:
        b=tex(body(fx),r't\1.sample(sm,'); b=re.sub(r'\bvec([234])\b',r'float\1',b); b=re.sub(r'\bmod\(',r'fmod(',b)
        k=0; dec='';ini=''
        for t,n in U:
            mt=t.replace('vec','float'); dec+=f'  {mt} {n};\n'; c=N[t]; ini+=f'  s.{n}='+(f'u.v[{k}]' if c==1 else f'{mt}('+','.join(f'u.v[{k+j}]' for j in range(c))+')')+';\n'; k+=c
        o+=f'struct S_{fx} {{\n{dec}  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP;\n{b}\n}};\n'
        o+=f'fragment float4 scene_{fx}(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){{\n  S_{fx} s;\n{ini}  s.tIMG=a; s.tIM2=b; s.tMAP=m; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }}\n'
    return o
def table(lang):
    from scenes import SC
    q=lambda t,n:list(t)+[0]*(n-len(t)); f=lambda l:','.join(repr(round(float(x),5)) for x in l); o=''
    for n,s in SC.items():
        v=f(s['f'])+','+f(s['fade'])+','+f(q(s.get('A',()),4))+','+f(q(s.get('B',()),4))+','+f(q(s.get('C',()),4))+','+f(q(s.get('R0',(0,0,-1,0)),4))+','+f(q(s.get('R1',(0,0,-1,0)),4))
        im=s['im']; i2=s.get('im2',''); mp=s.get('map',n)
        o+=(f"  '{n}': SceneDef('{s['fx']}','{im}','{i2}','{mp}',[{v}]),\n" if lang=='dart' else f'    "{n}": SceneDef(fx:"{s["fx"]}",im:"{im}",im2:"{i2}",map:"{mp}",v:[{v}]),\n')
    if lang=='dart': return "// 由 tool/scene/gen.py 生成，改 tool/scene/scenes.py\n// v：主体位置 2、变暗 4、A 4、B 4、C 4、R0 4、R1 4\nclass SceneDef {\n  final String fx, im, im2, map;\n  final List<double> v;\n  const SceneDef(this.fx, this.im, this.im2, this.map, this.v);\n}\n\nconst sceneTable = <String, SceneDef>{\n"+o+"};\n"
    return "// 由 tool/scene/gen.py 生成，改 tool/scene/scenes.py\nstruct SceneDef { let fx: String, im: String, im2: String, map: String, v: [Float] }\nenum SceneTable {\n  static let all: [String: SceneDef] = [\n"+o+"  ]\n}\n"
def kotlin():
    from scenes import SC
    q=lambda t,n:list(t)+[0]*(n-len(t)); f=lambda l:', '.join(repr(round(float(x),5))+'f' for x in l); o=''
    for n,s in SC.items():
        if n.endswith('_w'): continue
        v=list(s['f'])+list(s['fade'])+q(s.get('A',()),4)+q(s.get('B',()),4)+q(s.get('C',()),4)+q(s.get('R0',(0,0,-1,0)),4)+q(s.get('R1',(0,0,-1,0)),4)
        o+=f'        "{n}" to SceneDef("{s["fx"]}", "{s["im"]}", "{s.get("im2","")}", "{s.get("map",n)}", floatArrayOf({f(v)})),\n'
    return 'package com.benwo.benwo\n\n// 由 tool/scene/gen.py 生成，改 tool/scene/scenes.py\n// v：主体位置 2、变暗 4、A 4、B 4、C 4、R0 4、R1 4\nclass SceneDef(val fx: String, val im: String, val im2: String, val map: String, val v: FloatArray)\n\nobject SceneTable {\n    val all = mapOf(\n'+o+'    )\n}\n'
if __name__=='__main__':
    if len(sys.argv)>1:
        T=sys.argv[1]; os.makedirs(T+'/shaders',exist_ok=True)
        for f in FX: open(f'{T}/shaders/scene_{f}.frag','w',encoding='utf-8').write(flutter(f))
        os.makedirs(T+'/lib/ui/kit',exist_ok=True); open(T+'/lib/ui/kit/scene_table.dart','w',encoding='utf-8').write(table('dart'))
        K=T+'/android/app/src/main'
        if os.path.isdir(K):
            os.makedirs(K+'/assets/scene',exist_ok=True); open(K+'/kotlin/com/benwo/benwo/SceneTable.kt','w',encoding='utf-8').write(kotlin())
            for f in FX: open(f'{K}/assets/scene/{f}.frag','w',encoding='utf-8').write(webgl(f))
        if os.path.isdir(T+'/ios/Runner'): open(T+'/ios/Runner/Scene.metal','w',encoding='utf-8').write(metal()); open(T+'/ios/Runner/SceneTable.swift','w',encoding='utf-8').write(table('swift'))
    W=os.environ.get('WEB','/tmp/scene_web'); os.makedirs(W,exist_ok=True)
    for f in FX: open(f'{W}/{f}.frag','w',encoding='utf-8').write(webgl(f))
    print('ok',sum(N[t] for t,_ in U),'个参数')
