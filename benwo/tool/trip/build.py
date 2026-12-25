# 拼出每一段镜头的着色器：place_x（停在一处）、trip_a_b（从 a 到 b）。竖屏一套，宽屏一套（名字后面加 _w）
# 用法：build.py → 写 Flutter 的 shaders/、网页样子的 WebGL2、安卓换路页的 GLES、苹果换路页的 Metal
import os,sys,re; H=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,H); from places import P,PW,T,AIM,AIMW,CAB,CABW
rd=lambda n:open(H+n,encoding='utf-8').read(); scene=lambda n:open(H+'../scene/'+n,encoding='utf-8').read()
common=scene('common.glsl').split('// 铺满')[0]; rain=scene('rain.glsl').split('vec3 render')[0]
g=lambda x:(lambda s:s if '.' in s or 'e' in s else s+'.0')(f'{float(x):.6g}')
f=lambda t,n=4:','.join(g(x) for x in list(t)+[0]*(n-len(t)))
# 每个地方：前景从多近算起、前景最高到哪、主体的远近
S=dict(now=('0.24',.456,'0.41'),tired=('0.30',0.,'0.10'),bored=('0.17',.231,'0.60'),avoid=('0.26',.222,'0.44'),focus=('0.13',.219,'0.298'),mine=('0.26',.598,'0.52'))
SW=dict(now=('0.35',.495,'0.545'),tired=('0.30',.82,'0.10'),bored=('0.17',.215,'0.62'),avoid=('0.26',.245,'0.44'),focus=('0.13',.40,'0.235'),mine=('0.30',.615,'0.50'))
TINT=dict(now='0.34,0.40,0.47',tired='0.30,0.36,0.42',bored='0.55,0.62,0.72',avoid='0.33,0.35,0.38',focus='0.24,0.28,0.32',mine='0.34,0.39,0.46'); PUSH=dict(now=1.1,tired=2.9,bored=.7,avoid=.7,focus=1.0,mine=.6)
def slot(s,n,w):
    p=(PW if w else P)[n]; q=(SW if w else S)[n]; t=rd('slot.glsl')+rd(p['kind']+'.glsl')
    for k in('R0','R1','A','B','C'): t=t.replace('@'+k+')',f(p.get(k,(0,0,1,0) if k[0]=='R' else ()))+')')
    t=t.replace('@LD',q[2] if n=='focus' else '0.3')
    d=f"const vec2 F{s}=vec2({f(p['f'],2)}); const vec2 S{s}=vec2({f(p['s'],2)}); const float SD{s}={q[2]}; const float FG{s}={q[0]}; const float FT{s}={g(q[1])}; const vec2 FD{s}=vec2({f(p['fade'],2)}); const vec3 C{s}=vec3({f(p['close'],3)}); const bool CAB{s}={'true' if n=='now' else 'false'}; const bool UP{s}={'true' if n in('now','focus','mine') else 'false'};\n"
    return d+t.replace('@',s)
dq=lambda z:f'{(1/z-.045)/.955:.5f}'
def flat(tr,A):   # 推到很近的时候把主体压平：(A 从哪到哪, A 的远近, B 从哪到哪, B 的远近)
    v={'LIGHT':((.10,.30),dq(A['bulb'][2]),(.66,.90),dq(A['lamp'][2])),'PAGE':((.10,.30),dq(A['page'][2]),(.66,.90),dq(A['paper'][2]))}.get(tr)
    if not v: return '#define FLATA 0.0\n#define FQA 0.0\n#define FLATB 0.0\n#define FQB 0.0\n'
    cut=('*smoothstep(0.60,0.48,u.y)' if A is AIM else '*smoothstep(0.70,0.60,u.y)') if tr=='LIGHT' else ''
    return f'#define FLATA smoothstep({v[0][0]},{v[0][1]},uP){cut}\n#define FQA {v[1]}\n#define FLATB (1.0-smoothstep({v[2][0]},{v[2][1]},uP))\n#define FQB {v[3]}\n'
def body(name,steps=28):
    if name.startswith('lamp'): return lampin(name)
    w=name.endswith('_w'); k=(name[:-2] if w else name).split('_'); Q=PW if w else P; A=AIMW if w else AIM; c=CABW if w else CAB; need={Q[x]['kind'] for x in k[1:]}
    o=f'const vec3 INK=vec3(0.043,0.047,0.055);\n#define STEPS {steps}\n'+common+rd('core.glsl')+(rain if 'RAIN' in need else '')
    if k[0]=='place': o+=(f"#define FLATA smoothstep(0.25,0.85,uClose)\n#define FQA {dq(A['lamp'][2])}\n" if k[1]=='focus' else '#define FLATA 0.0\n#define FQA 0.0\n')+slot('A',k[1],w)+rd('shot_place.glsl')
    else:
        tr=T[(k[1],k[2])]; o+=flat(tr,A)+slot('A',k[1],w)+slot('B',k[2],w)+f'const vec3 TINTA=vec3({TINT[k[1]]}); const vec3 TINTB=vec3({TINT[k[2]]}); const float PUSHA={PUSH[k[1]]}; const float BACKB={"1.55" if k[2]=="tired" else "0.40"}; const float LIFTA={"0.62" if k[1]!="mine" else "0.50"}; const float LIFTB={"0.42" if k[2]=="mine" else "0.48"};\n'
        if w: o=o.replace('const float LIFTA=0.62','const float LIFTA=0.72').replace('const float LIFTA=0.50','const float LIFTA=0.62').replace('const float LIFTB=0.42','const float LIFTB=0.60').replace('const float LIFTB=0.48','const float LIFTB=0.62')
        if tr=='FOG': o+=rd('cloud.glsl')
        o+=rd({'WIN':'shot_win.glsl','FOG':'shot_fog.glsl','PAGE':'shot_page.glsl','LIGHT':'shot_light.glsl','SKY':'shot_sky.glsl','STAR':'shot_sky.glsl'}[tr])
    W=A['win']; m={'K':'0.62' if w else '0.93','IA':'1.777778' if w else '0.75','WR':f(W[:4]),'WM':g(W[4]),'WC':f(W[5:],2),
       'CAB':''.join(f'const float {a}={g(b)}; ' for a,b in zip(('CX','CD','CS','CE','LX','LD','LS','TL','TC','TS','CF'),(*c['r'],*c['l'],*c['top'],c['foot'])))}
    for a in('page','paper','bulb','lamp'): m[a.upper()]=f(A[a][:2],2); m[a.upper()+'Z']=g(A[a][2])
    return re.sub(r'%([A-Z]+)%',lambda x:m[x[1]],o)
LAMP={'':(.789,.503,.424+(.789-.734)*-.4541),'_w':(.2612,.551,.566+(.2612-.2338)*-.671)}
# 窗：右墙那扇、左墙那扇（左,右,上,下）
WINS={'':((.7422,.8046,.4832,.5298),(.6872,.7310,.4836,.5284)),'_w':((.2380,.2683,.5270,.5752),(.2114,.2326,.5266,.5736))}
def lampin(name):   # 换路页的开头：光球从湖上飞进小屋，盖在 place_now 上面
    w='_w' if name.endswith('_w') else ''; p=(PW if w else P)['now']; q=(SW if w else S)['now']
    c=CABW if w else CAB; m=''.join(f'const float {a}={g(b)}; ' for a,b in zip(('CX','CD','CS','CE','LX','LD','LS','TL','TC','TS','CF'),(*c['r'],*c['l'],*c['top'],c['foot'])))
    core=rd('core.glsl'); core=core.split('vec3 finish(')[0]+'%CAB%\n'+core.split('%CAB%')[1].split('float cabTop')[0]+core[core.index('vec4 wall('):core.index('vec4 cabin(')]
    core=core.replace('%CAB%',m).replace('%K%','0.62' if w else '0.93').replace('%IA%','1.777778' if w else '0.75')
    return common+core+f"const vec2 FA=vec2({f(p['f'],2)}); const vec2 SA=vec2({f(p['s'],2)}); const float SDA={q[2]}; const vec3 LAMPAT=vec3({f(LAMP[w],3)}); const vec4 WINR=vec4({f(WINS[w][0])}); const vec4 WINL=vec4({f(WINS[w][1])});\n"+rd('lamp_in.glsl')
NAMES=[n+w for w in('','_w') for n in ['place_'+n for n in P]+['trip_'+a+'_'+b for a,b in T]]
def parts(name): k=name.replace('_w','').split('_'); return k[1:]
def used(name):
    if name.startswith('lamp'): return ['IMGA','AUXA','IMGB']
    two=name.startswith('trip'); return ['IMGA','AUXA']+(['IMGB','AUXB'] if two else [])+(['CLOUD'] if two and T[tuple(parts(name))]=='FOG' else [])
tex=lambda b,r:re.sub(r'TEX\(\s*(IMGA|AUXA|IMGB|AUXB|CLOUD)\s*,',r,b)
strip=lambda b:re.sub(r'[ \t]*//.*','',b)
def webgl(name,steps=28):
    u='uniform vec2 uSize,uTilt;uniform float uTime,uP,uClose,uGlow,uExpo;\nuniform sampler2D '+','.join(used(name))+';\n'
    return '#version 300 es\nprecision highp float;precision highp int;precision highp sampler2D;\n'+u+'#define TEX(t,u) textureLod(t,u,0.0)\n'+body(name,steps)+'\nuniform float uH;out vec4 o;void main(){vec2 fc=vec2(gl_FragCoord.x,uH-gl_FragCoord.y);o='+('render4(fc/uSize,fc)' if name.startswith('lamp') else 'vec4(render(fc/uSize,fc),1.0)')+';}\n'
# TX：图没有缩小版，直接取原图。Windows 的编译器看到循环里的 texture() 会把循环整个摊开，编译慢一倍
def flutter(name,steps=28):   # 九个数：uSize2 uTilt2 uTime uP uClose uGlow uExpo
    s='#version 460 core\n#include <flutter/runtime_effect.glsl>\nprecision highp float;\n// 由 tool/trip/build.py 生成\nuniform vec2 uSize;\nuniform vec2 uTilt;\nuniform float uTime;\nuniform float uP;\nuniform float uClose;\nuniform float uGlow;\nuniform float uExpo;\n'
    s+=''.join(f'uniform sampler2D t{x};\n' for x in used(name))+'out vec4 fragColor;\n#ifdef SKIA_GRAPHICS_BACKEND\n#define TX(t,u) texture(t,u)\n#else\n#define TX(t,u) textureLod(t,u,0.0)\n#endif\n'+tex(strip(body(name,steps)),r'TX(t\1,')
    return s+'\nvoid main(){ vec2 fc=FlutterFragCoord().xy; '+('vec4 c=render4(fc/uSize,fc); fragColor=c+vec4((uTilt.x+uTilt.y+uTime+uP+uClose+uGlow+uExpo)*1.0e-9); }' if name.startswith('lamp') else 'vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(uTilt.x+uTilt.y+uTime+uP+uClose+uGlow+uExpo)*1.0e-9,1.0); }')+'\n'
# 原生换路页只用这几段：小屋 → 推窗/穿云 → 三个地方，书页 → 纸
ROAD=['lamp_in','place_now','place_tired','place_bored','place_avoid','trip_now_tired','trip_now_bored','trip_now_avoid','trip_bored_avoid']
def metal(names,steps=28):   # 苹果原生换路页：每段一个结构体，数和图当成员
    o='// 由 tool/trip/build.py 生成，改 tool/trip/*.glsl\n#include <metal_stdlib>\nusing namespace metal;\nconstexpr sampler tripSm(filter::linear, address::clamp_to_edge);\n// uSize2 uTilt2 uTime uP uClose uGlow uExpo\nstruct TripU { float v[9]; };\nstruct TripV { float4 pos [[position]]; };\nvertex TripV trip_v(uint i [[vertex_id]]){ float2 p=float2((i<<1)&2,i&2); TripV o; o.pos=float4(p*2.0-1.0,0.0,1.0); return o; }\n'
    for n in names:
        t=used(n); b=tex(strip(body(n,steps)),r't\1.sample(tripSm,'); d=re.findall(r'^#define (\w+)',b,re.M)
        b=re.sub(r'\bvec([234])\b',r'float\1',b); b=re.sub(r'\bmat2\b','float2x2',b); b=re.sub(r'\bmod\(','fmod(',b); b=re.sub(r'\batan\(','atan2(',b); b=re.sub(r'^\s*precision .*$','',b,flags=re.M)
        b=b.replace('max(abs(q)-1.0,0.0)','max(abs(q)-1.0,float2(0.0))')   # Metal 里向量和数放一起容易认不出是哪个 max
        o+=f'struct T_{n} {{\n  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;\n  '+' '.join(f'texture2d<float> t{x};' for x in t)+f'\n{b}\n}};\n'+''.join(f'#undef {x}\n' for x in d)
        o+=f'fragment float4 f_{n}(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],'+','.join(f'texture2d<float> a{i} [[texture({i})]]' for i in range(len(t)))+f'){{\n  T_{n} s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];\n  '+' '.join(f's.t{x}=a{i};' for i,x in enumerate(t))+' float2 fc=in.pos.xy; return '+('s.render4(fc/s.uSize,fc)' if n.startswith('lamp') else 'float4(s.render(fc/s.uSize,fc),1.0)')+'; }\n'
    return o
if __name__=='__main__':
    A=H+'../../'; W=os.environ.get('WEB','')
    for n in NAMES+['lamp_in','lamp_in_w']: open(A+f'shaders/{n}.frag','w',encoding='utf-8').write(flutter(n))
    open(A+'lib/ui/kit/trip_table.dart','w',encoding='utf-8').write('// 由 tool/trip/build.py 生成\n/// 有哪几段镜头（从哪_到哪）。反过来走就是倒着放\nconst tripShots = {\n'+''.join(f"  '{a}_{b}',\n" for a,b in T)+'};\n\n/// 穿云的那几段，要多一张云\nconst tripClouds = {\n'+''.join(f"  '{a}_{b}',\n" for (a,b),k in T.items() if k=='FOG')+'};\n\n/// 每个地方的取景：中心，下面从哪暗到哪\nconst tripAim = {\n'+''.join(f"  '{n}{w}': ({','.join(g(v) for v in (*Q[n]['f'],*Q[n]['fade'])).replace(',',', ')}),\n" for w,Q in (('',P),('_w',PW)) for n in P)+'};\n')
    K=A+'android/app/src/main/assets/trip'
    os.makedirs(K,exist_ok=True)
    for n in ROAD:
        for w in('','_w'): open(f'{K}/{n}{w}.frag','w',encoding='utf-8').write(webgl(n+w,24))
    open(A+'ios/Runner/Trip.metal','w',encoding='utf-8').write(metal(ROAD))
    if W:
        os.makedirs(W,exist_ok=True)
        for n in NAMES+['lamp_in','lamp_in_w']: open(f'{W}/{n}.frag','w',encoding='utf-8').write(webgl(n))
    print(len(NAMES),'段')
