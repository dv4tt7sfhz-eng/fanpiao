"""饭票那一半：真的开服务器，再用饭票的引擎（core.js）当手机，一条条写、照做、撤回。CORE=…/core.js python3 test_fp.py"""
import json,os,subprocess,sys,time,urllib.request,urllib.error,datetime as dt,tempfile
D=tempfile.mkdtemp();P=8792;B=f"http://127.0.0.1:{P}";H=os.path.dirname(os.path.abspath(__file__));CORE=os.environ["CORE"]
import atexit
pr=subprocess.Popen([sys.executable,"-W","ignore",os.path.join(H,"shanggang.py")],env=dict(os.environ,SG_DB=D+"/t.db",SG_PORT=str(P),SG_PUBLIC=B,SG_RATE="9999"));time.sleep(1.2)
open(D+"/phone.cjs","w").write("""
const vm=require("vm"),fs=require("fs"),rl=require("readline").createInterface({input:process.stdin});const g={console};g.globalThis=g;vm.createContext(g);vm.runInContext(fs.readFileSync(process.argv[2],"utf8"),g);
const FP=(n,...a)=>{const r=JSON.parse(g.FP(n,JSON.stringify(a)));if(r.error)throw new Error(n+": "+r.error);return r.ok};const x=new Date(Date.now()-144e5),T=x.toISOString().slice(0,10),day=k=>new Date(x.getTime()+k*864e5).toISOString().slice(0,10);
let S=JSON.parse(FP("blank").S);S.profile={sex:"m",age:18,height:175,weight:65,goal:"gain",activity:1.375};Object.assign(S.prefs,{month:1500,payday:1});S.ai.key="sk-secret";S.stock={egg:10,whey:12};S=JSON.parse(FP("home",S,T).S);S=JSON.parse(FP("eatSlot",S,T,"b").S);S.says=[{t:"少油",d:T}];S.weights=[{d:day(-2),kg:64.8,at:1}];
for(const k of[-1,-2])S=JSON.parse(FP("aiDo",S,T,"meal",{date:day(k),slot:"b",add:[{id:"milk",qty:2,done:true}]},"X"+k,{note:true}).S);
let can={food:true,body:true,note:true,plan:true,set:true},log={};const ui=[{k:"ud.look",n:"配色",t:"enum",v:"ti",o:{ti:"真材料",gold:"金"}}];
rl.on("line",l=>{const m=JSON.parse(l);let o={};if(m.can)can=m.can;if(m.todo){o.results=m.todo.map(t=>{if(t.kind==="undo"){const L=log[t.body.target];if(!L)return{id:t.id,ok:false,why:"找不到"};const u=FP("aiUndo",S,T,L);if(!u.ok)return{id:t.id,ok:false,why:"后来又改过了"};S=JSON.parse(u.S);return{id:t.id,ok:true}}if(t.kind==="setting"&&t.body.key.startsWith("ud.")){ui[0].v=t.body.value;return{id:t.id,ok:true}}const r=FP("aiDo",S,T,t.kind,t.body,t.id,can);S=JSON.parse(r.S);log[t.id]=r.patch;return{id:t.id,ok:r.ok,why:r.why}})}
o.snap=JSON.parse(FP("aiSnap",S,T,can,ui,0).text);o.home=FP("home",S,T).v;process.stdout.write(JSON.stringify(o)+"\\n")});
""")
ph=subprocess.Popen(["node",D+"/phone.cjs",CORE],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,env=dict(os.environ,TZ="UTC"))
atexit.register(lambda:(pr.kill(),ph.kill()))
def phone(**k): ph.stdin.write(json.dumps(k)+"\n");ph.stdin.flush();return json.loads(ph.stdout.readline())
n=[0]
def ok(c,w):
    n[0]+=1
    if not c: print("✗",w); pr.kill(); ph.kill(); sys.exit(1)
def go(path,p=None,key=None):
    r=urllib.request.Request(B+path,data=json.dumps(p or {}).encode(),headers={"Authorization":"Bearer "+(key or "")},method="POST")
    try:
        with urllib.request.urlopen(r,timeout=9) as x: b=x.read();return x.status,json.loads(b) if b else None
    except urllib.error.HTTPError as e: return e.code,json.loads(e.read())
T=(dt.datetime.utcnow()-dt.timedelta(hours=4)).date();d=lambda k:(T+dt.timedelta(k)).isoformat()
A=go("/v1/new",{"kind":"fp"})[1]["key"];K=go("/v1/link",{"app":"doubao"},A)[1]["key"];ok(go("/ai/summary",{},K)[0]==409,"没数据")
def sync(bad=0,**k):
    """手机同步一轮：拿走、照做、交回；bad=允许几条做不成"""
    td=go("/v1/sync",{},A)[1]["todo"];o=phone(todo=td,**k);f=[r for r in o["results"] if not r["ok"]];ok(len(f)==bad,f"照做 {[(t['kind'],r) for t,r in zip(td,o['results']) if not r['ok']]}")
    c,r=go("/v1/sync",{"results":o["results"],"snap":o["snap"]},A);ok(c==200,"交回"+str(r));return o["home"]
ai=lambda a,**p:go("/ai/"+a,p,K)
def w(a,**p): c,r=ai(a,**p);ok(c==200 and "✅" in r["said"],f"{a} {p} → {r}");return r
def no(a,**p): c,r=ai(a,**p);ok(c in(400,403,404),f"该拦住 {a} {p} {r}");return r["why"]
sync();c,s0=ai("summary");ok(c==200 and s0["today_goal"]["kcal"]>1500 and len(s0["meals"])>=3 and s0["money"]["month_budget"]==1500,"summary"+str(s0))
for x in "day history trends money stock foods taste drinks supplements weight mood profile settings".split(): c,r=ai("records",domain=x);ok(c==200,x+str(r))
ok("sk-secret" not in json.dumps([ai("records",domain="settings"),s0]),"密钥");ok("milk" not in str(ai("records",domain="day",date="yesterday")[1]) and "纯牛奶×2" in str(ai("records",domain="day",date="yesterday")[1]),"昨天")
meal=lambda h,s:next((m for m in h["meals"] if m["slot"]==s),{"items":[]})["items"]
# 每一样：写完马上看得到 → 手机照做 → 结果对 → 撤回
def full(look,a,**p):
    before=ai("summary")[1];r=w(a,**p);ok(ai("summary")[0]==200,"写完能看");h=sync();ok(look(h),f"{a} {p} 手机上不对");u=ai("undo",id=r["id"]);ok(u[0]==200,"撤回"+str(u));sync();return r
full(lambda h:all(i["done"] for i in meal(h,"l")),"eat",meal="午餐",as_planned=True)
r=full(lambda h:[i["n"] for i in meal(h,"l") if i["done"]]==["后街石锅拌饭"] and len(meal(h,"l"))==1,"eat",meal="午饭",foods=[{"name":"后街石锅拌饭","kcal":850,"protein":38,"yuan":18}]);ok(r["left_today"]["kcal"]<s0["left_today"]["kcal"] and r["this_meal"]["protein"]==38,"剩多少"+str(r)+str(s0["left_today"]))
full(lambda h:any(i["id"]=="egg" and i["done"] and i["qty"]==2 for i in meal(h,"d")),"eat",meal="晚餐",ex="鸡蛋*2|米饭*200g");full(lambda h:any(i["id"]=="banana" for i in meal(h,"s")),"eat",meal="加餐",ex="香蕉")
full(lambda h:True,"eat",meal="午餐",ex="纯牛奶*1",date=d(-1),cost=4);ok("估出来" in no("eat",meal="午餐",foods=[{"name":"火星肉饼"}]),"不认识的");no("eat",meal="午餐",ex="");no("eat",meal="夜里");no("eat",meal="午餐",ex="鸡蛋*999");no("eat",meal="午餐",date=d(1),ex="鸡蛋");no("eat",meal="午餐",foods=[{"name":"怪东西","kcal":50,"protein":90}])
d0=next(m for m in ai("records",domain="day")[1]["meals"] if m["slot"]=="d")["items"]
full(lambda h:not any(i["n"]==d0[0]["name"] for i in meal(h,"d")) and any(i["n"]=="清蒸鱼" and not i["done"] for i in meal(h,"d")),"edit_meal",meal="晚餐",remove=[d0[0]["name"]],add=[{"name":"清蒸鱼","kcal":180,"protein":25}])
full(lambda h:any(i["id"]==d0[0]["id"] and i["qty"]==2.5 and i["done"] for i in meal(h,"d")),"edit_meal",meal="晚餐",change=[{"name":d0[0]["name"],"qty":2.5,"eaten":True}]);no("edit_meal",meal="晚餐",remove=["没有的"]);no("edit_meal",meal="晚餐")
full(lambda h:"d" in h["skipped"],"skip",meal="晚餐")
P3={"早餐":"燕麦片*2|鸡蛋*2|纯牛奶*1","午餐":"食堂米饭*2|即食鸡胸肉*1.5|香蕉*2","晚餐":[{"name":"米饭","qty":2.5},{"name":"番茄牛腩","kcal":450,"protein":30,"yuan":15}],"加餐":"混合坚果*1|香蕉*1"}
r=full(lambda h:True,"plan_day",date="tomorrow",meals=P3,tip="多喝水");ok(r["total"]["kcal"]>1500,"总数"+str(r));ok("太少" in no("plan_day",date="tomorrow",meals={"早餐":"香蕉","午餐":"香蕉","晚餐":"香蕉"}),"太少不让写");no("plan_day",date=d(-1),meals=P3);no("plan_day",date=d(9),meals=P3)
r=w("plan_day",date="tomorrow",meals=P3);sync();ok(ai("records",domain="day",date="tomorrow")[1]["planned_by"]=="AI","明天是 AI 排的");ai("undo",id=r["id"]);sync()
for h in ("save","even","treat",None): full(lambda h:True,"replan",date="tomorrow",**({"how":h} if h else {}))
full(lambda h:True,"no_dish",meal="晚餐",food=d0[0]["name"]);full(lambda h:h["flags"].get("train")=="lift","day_note",what="train",value="练力量");full(lambda h:h["feast"] and h["feast"]["slot"]=="d","day_note",what="feast",value="晚餐");full(lambda h:h["flags"].get("sick") is True,"day_note",what="sick",value="on");no("day_note",what="x");no("day_note",what="train",value="游泳")
full(lambda h:h["x"]["water"]["ml"]==300,"water",ml=300);full(lambda h:h["x"]["water"]["ml"]==1500,"water",ml=1500,total=True);full(lambda h:h["x"]["caf"]["mg"]==150,"caffeine",name="美式",mg=150,time="13:20");no("caffeine",name="美式");full(lambda h:h["x"]["supp"]["whey"]==2,"supplement",name="蛋白粉",qty=2);full(lambda h:h["x"]["supp"]["items"][1]["done"],"supplement",name="肌酸");no("supplement",name="伟哥");no("habit",name="喝够水")
full(lambda h:h["profile"]["weight"]==64.2,"weight",kg=64.2);full(lambda h:h["x"]["mood"]["v"]==4,"mood",value=4,tags=["考完试"]);full(lambda h:True,"taste",add=["不吃香菜"]);full(lambda h:True,"taste",remove=["少油"]);no("taste")
r=w("food",name="食堂手抓饼",unit="个",kcal=420,protein=12,yuan=7);sync();ok("食堂手抓饼" in str(ai("records",domain="foods",search="手抓饼")[1]),"加食物");full(lambda h:True,"food",name="食堂手抓饼",yuan=8);full(lambda h:True,"food",name="食堂手抓饼",delete=True);no("food",name="纯牛奶",delete=True);full(lambda h:True,"food",name="纯牛奶",on="off",yuan=3.1)
full(lambda h:True,"stock",name="鸡蛋",add=30,yuan=24,expires=d(20));full(lambda h:True,"stock",name="鸡蛋",set=0);no("stock",name="鸡蛋")
VAL=dict(goal="保持",activity="1.55",plan="taper",kcal=2700,protein_per_kg=2,month=1200,payday=5,budget=40,time_b="08:10",time_l="12:40",time_d="18:30",mode_b="cook",mode_l="cold",mode_d="out",per50=3,rice=1.5,ship=4,water=2200,cup=300,caf_max=300,sleep="23:00",supps=["蛋白粉","鱼油"],habits="喝够水、早睡",height=176,age=19,sex="女");VAL["ud.look"]="gold"
for x in ai("setting",setting="list")[1]["settings"]:
    v=VAL.get(x["key"],"off" if x["now"] is True else "on");r=w("setting",setting=x["key"],value=v);sync();y=next(y for y in ai("records",domain="settings")[1]["settings"] if y["key"]==x["key"]);ok(y["now"]!=x["now"],x["key"]+str(y));
    if x["key"]!="ud.look": ai("undo",id=r["id"]);sync();y=next(y for y in ai("records",domain="settings")[1]["settings"] if y["key"]==x["key"]);ok(y["now"]==x["now"],"撤回"+x["key"])
no("setting",setting="wipe",value="on");no("setting",setting="ai_key",value="x");no("setting",setting="water",value=99999);w("setting",setting="kcal",value=900);sync(bad=1);ok("没写成" in str(ai("writes")[1]["writes"][:1]),"手机拦住的会告诉 AI")
r=w("eat",meal="加餐",ex="香蕉*1");ok("没有重复" in ai("eat",meal="加餐",ex="香蕉*1")[1]["said"],"只记一次");ok(w("eat",meal="加餐",ex="香蕉*1",again=True)["id"]!=r["id"],"真的又吃了");sync()
# 开关
o=phone(can=dict(food=True,body=False,note=False,plan=False,set=False));go("/v1/sync",{"snap":o["snap"]},A);ok(ai("weight",kg=60)[0]==403 and ai("records",domain="weight")[0]==403 and ai("setting",setting="month",value=1)[0]==403 and ai("replan")[0]==403 and "latest_weight" not in ai("summary")[1],"开关");import sqlite3;ok("height" not in sqlite3.connect(D+"/t.db").execute("select base from users").fetchall()[0][0],"关了就不存")
o=phone(can=dict(food=True,body=True,note=True,plan=True,set=True));go("/v1/sync",{"snap":o["snap"]},A)
# 方案包和连接器
c,p=go("/v1/pack",{"key":K},A);ok(c==200 and K in p["text"],"方案包"+str(p)[:200]);open("/tmp/fppack.txt","w").write(p["text"]);x=subprocess.run([sys.executable,"-c",p["text"].split("```python\n")[1].split("```")[0]],capture_output=True,text=True).stdout;ok("synced_at" in x,"代码能跑"+x);ok(len(go("/v1/pack",{"key":K,"short":True},A)[1]["text"])<len(p["text"]),"精简版")
M=lambda m,p=None:go("/mcp/"+K,{"jsonrpc":"2.0","id":1,"method":m,"params":p or {}})[1]
ok(M("initialize")["result"]["serverInfo"]["title"]=="饭票","init");ts=M("tools/list")["result"]["tools"];ok(len(ts)==18 and all(t["inputSchema"]["type"]=="object" for t in ts),"tools");call=lambda n,**a:M("tools/call",{"name":n,"arguments":a})["result"]
for a in (("summary",{}),("records",{"domain":"day"}),("log_meal",{"meal":"晚餐","foods":[{"name":"鸡蛋"}]}),("edit_meal",{"meal":"早餐","cost":5}),("skip_meal",{"meal":"加餐"}),("plan_day",{"date":"tomorrow","meals":P3}),("replan_day",{"date":"tomorrow"}),("day_note",{"what":"early","value":"on","date":"tomorrow"}),("log_drink",{"ml":200}),("log_drink",{"mg":60,"name":"速溶"}),("log_check",{"name":"肌酸","kind":"supplement"}),("log_body",{"kg":64}),("log_body",{"mood":3}),("set_taste",{"add":["爱吃辣"]}),("edit_food",{"name":"纯牛奶","yuan":3}),("set_stock",{"name":"鸡蛋","set":3}),("change_setting",{"setting":"ud.look","value":"ti"}),("recent_writes",{})): r=call(a[0],**a[1]);ok(not r["isError"],a[0]+str(r))
sync();ok(call("log_meal",meal="晚餐",foods=5)["isError"],"格式不对");ok(go("/ai/workout",{"ex":"深蹲*1*1"},K)[0]==404,"没有上杠的动作")
A2=go("/v1/new")[1]["key"];ok(go("/v1/sync",{"snap":o["snap"]},A2)[0]==400,"两个 App 的数据不会混");ok(go("/v1/bye",{},A)[0]==200 and ai("summary")[0]==401,"删光")
pr.kill();ph.kill();print("饭票过了",n[0],"项")
