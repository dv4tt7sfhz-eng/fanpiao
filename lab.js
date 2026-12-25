const {chromium}=require('playwright-core'),fs=require('fs');
(async()=>{
  fs.mkdirSync('out',{recursive:true}); const sh=JSON.parse(fs.readFileSync('shaders.json','utf8'));
  const b=await chromium.launch({channel:'msedge',headless:true,args:['--use-angle=d3d11-warp','--ignore-gpu-blocklist','--enable-unsafe-swiftshader','--disable-gpu-shader-disk-cache','--disable-gpu-program-cache','--disable-gpu-watchdog']});
  const p=await b.newPage(); await p.setContent('<canvas id=c width=64 height=64></canvas>');
  console.log(await p.evaluate(()=>{ const g=c.getContext('webgl2'); window.g=g; const e=g.getExtension('WEBGL_debug_renderer_info'); return e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'?'; }));
  const rows=[];
  for(const round of [0,1]) for(const [k,f] of Object.entries(sh)){
    const r=await p.evaluate(({f,round})=>{ const g=window.g, mk=(t,s)=>{const o=g.createShader(t); g.shaderSource(o,s); g.compileShader(o); return o;};
      const t0=performance.now(); const v=mk(g.VERTEX_SHADER,'#version 300 es\nout vec2 _fragCoord;void main(){vec2 p=vec2(float((gl_VertexID<<1)&2),float(gl_VertexID&2));_fragCoord=p*32.0;gl_Position=vec4(p*2.0-1.0,0.0,1.0);}'), s=mk(g.FRAGMENT_SHADER,f+'\n//'+round);
      const ok=g.getShaderParameter(s,g.COMPILE_STATUS), log=g.getShaderInfoLog(s); const t1=performance.now(); const P=g.createProgram(); g.attachShader(P,v); g.attachShader(P,s); g.linkProgram(P); const lk=g.getProgramParameter(P,g.LINK_STATUS); const t2=performance.now();
      g.useProgram(P); const set=(n,...a)=>{const l=g.getUniformLocation(P,n); if(l) g['uniform'+a.length+'f'](l,...a);}; set('uSize',64,64); set('uExpo',1); set('uP',.5); set('uTime',3); g.drawArrays(g.TRIANGLES,0,3); const q=new Uint8Array(4); g.readPixels(0,0,1,1,g.RGBA,g.UNSIGNED_BYTE,q); const t3=performance.now();
      const d=g.getExtension('WEBGL_debug_shaders'); const h=d?d.getTranslatedShaderSource(s):''; g.deleteProgram(P); return {ok,lk,log,plog:lk?'':g.getProgramInfoLog(P),a:t1-t0,b:t2-t1,c:t3-t2,h}; },{f,round});
    const line=`${k} | 翻译 ${r.a.toFixed(0)} | 编译 ${r.b.toFixed(0)} | 画 ${r.c.toFixed(0)} | ${r.ok&&r.lk?'':'坏 '+r.log+r.plog}`; console.log(line); rows.push(line);
    if(!round) fs.writeFileSync('out/'+k.replace(/ /g,'_')+'.hlsl',r.h||'');
  }
  fs.writeFileSync('out/rows.txt',rows.join('\n')); await b.close();
})().catch(e=>{console.error(e);process.exit(1)});
