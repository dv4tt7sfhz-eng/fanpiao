import json,os,subprocess,sys,time,urllib.request,urllib.error,datetime as dt,tempfile
D=tempfile.mkdtemp();P=8791;B=f"http://127.0.0.1:{P}"
pr=subprocess.Popen([sys.executable,os.path.join(os.path.dirname(os.path.abspath(__file__)),"shanggang.py")],env=dict(os.environ,SG_DB=D+"/t.db",SG_PORT=str(P),SG_PUBLIC=B,SG_RATE="300"));time.sleep(1.2)
n=[0]
def ok(c,w):
    n[0]+=1
    if not c: print("✗",w); pr.kill(); sys.exit(1)
def go(path,p=None,key=None,method="POST"):
    r=urllib.request.Request(B+path,data=json.dumps(p if p is not None else {}).encode() if method=="POST" else None,headers={"Authorization":"Bearer "+(key or ""),"Content-Type":"application/json"},method=method)
    try:
        with urllib.request.urlopen(r,timeout=9) as x: b=x.read();return x.status,json.loads(b) if b else None
    except urllib.error.HTTPError as e: b=e.read();return e.code,json.loads(b) if b else None
T=(dt.datetime.utcnow()+dt.timedelta(hours=8)).date();d=lambda k:(T+dt.timedelta(k)).isoformat()
snap=lambda **c:{"tz":480,"can":dict(dict(train=1,body=1,note=1,plan=1),**c),"moves":[{"id":"squat","name":"深蹲","part":"腿","gear":"杠铃"},{"id":"bench","name":"卧推","part":"胸","gear":"杠铃","alias":["平板卧推"]},{"id":"pullup","name":"引体向上","part":"背","gear":"自重"},{"id":"plank","name":"平板支撑","part":"腹","gear":"自重","sec":True}],
 "train":{"sessions":[{"id":"S1","date":d(-3),"name":"臀腿","minutes":50,"effort":2,"items":[{"move":"squat","name":"深蹲","sets":[[60,8],[60,8]]}]},{"id":"R1","date":d(-2),"name":"跑步","minutes":30,"km":5}],"templates":[{"id":"legs","name":"臀腿","items":[{"move":"squat","name":"深蹲","sets":4,"reps":8,"rest":90,"kg":60}]},{"id":"flow-0","name":"第一课","locked":True,"items":[{"move":"bench","name":"卧推","sets":3,"reps":8,"rest":90}]}],"courses":[{"id":"run30","name":"轻松跑 30 分钟","kind":"跑步","minutes":30}],"days":[{"date":d(k),"kind":"没排"} for k in range(14)],"muscles":[],"best":[{"move":"squat","name":"深蹲","est":76}]},
 "body":{"weights":[{"id":"W1","date":d(-1),"kg":60}],"sleep":[{"date":d(-1),"hours":7}],"mood":[]},"settings":{"warm":True}}
c,a=go("/v1/new");A=a["key"];ok(c==200,"new")
ok(go("/v1/sync",{},"x")[0]==401,"坏钥匙")
c,l=go("/v1/link",{"app":"doubao"},A);K=l["key"];ok(go("/ai/summary",{},K)[0]==409,"没数据")
c,r=go("/v1/sync",{"snap":snap()},A);ok(c==200 and r["todo"]==[],"sync")
ai=lambda a,**p:go("/ai/"+a,p,K)
c,r=ai("summary");ok(c==200 and r["synced_at"] and r["sessions_last_7_days"]==2,"summary")
for x in "workouts body sleep mood cardio trends muscles training_load templates plan_calendar exercise_names status profile editable settings".split(): c,r=ai("records",domain=x);ok(c==200,x+str(r))
ok(ai("records",domain="food")[0]==400,"没有吃的")
c,r=ai("workout",ex="深蹲*2*8*62.5|引体向上*3*6",date="yesterday");ok(c==200 and "✅" in r["said"],"记训练");W=r["id"]
c,r2=ai("workout",ex="深蹲*2*8*62.5|引体向上*3*6",date="yesterday");ok(r2["id"]==W and "没有重复" in r2["said"],"只记一次")
ok("上杠里没有" in ai("workout",ex="胡乱动作*1*1")[1]["why"],"不认识的动作")
ok(ai("workout",ex="深蹲*2*8*9999")[0]==400,"太重"); ok(ai("workout",ex="深蹲*1*1",date=d(1))[0]==400,"未来"); ok(ai("workout",moves="x")[0]==400,"格式"); ok(ai("workout",moves=[1])[0]==400,"格式2")
ok(any(x["id"]==W for x in ai("records",domain="workouts")[1]["sessions"]),"刚写就看得到")
c,r=ai("edit",type="workout",id=W,modify=[{"name":"深蹲","set":2,"reps":5}]);ok(c==200,"改训练")
s=[x for x in ai("records",domain="workouts")[1]["sessions"] if x["id"]==W][0];ok(s["moves"][0]["sets"]==["62.5kg×8","62.5kg×5"] and s["written_by"]=="豆包","改对了")
ok(ai("delete",type="workout",id="S1")[0]==403,"不能删别人的"); ok(ai("delete",type="weight",id="W1")[0]==403,"不能删别人的体重")
c,r=ai("weight",kg=60.4);G=r["id"];ok(c==200,"体重");ok(ai("weight",kg=5)[0]==400,"体重不对")
ok(ai("edit",type="weight",id="W1",kg=59.8)[0]==200,"改体重");ok(ai("delete",type="weight",id=G)[0]==200,"删自己的")
c,r=ai("template",name="推",ex="平板卧推*4*8*50");ok(c==200,"存模板"+str(r));ok(ai("template",name="推",ex="卧推*4*8")[0]==400,"重名")
ok(ai("edit_template",template="推",add=[{"name":"平板支撑","sets":3,"reps":40}],modify=[{"name":"卧推","sets":5}])[0]==200,"改模板");ok(ai("edit_template",template="第一课",rename_to="x")[0]==400,"锁着的")
c,r=ai("week",days="推|休息|臀腿|休息|推|轻松跑 30 分钟|休息",weeks=2);ok(c==200 and all(k>=d(0) for k in r["days"]),"排一周"+str(r));ok(ai("week",days="推|休息")[0]==400,"没写满")
ok(ai("plan",days={d(1):"臀腿"})[0]==200,"排一天");ok(ai("records",domain="plan_calendar")[1]["days"][1]["name"]=="臀腿","日历看得到")
ok(ai("template",name="腹",ex="平板支撑*3*40")[0]==200,"腹");c,r=ai("plan",days={d(3):"臀腿+腹"});ok(c==200 and r["days"][d(3)]=="臀腿+腹","两套合一天"+str(r));ok([len(t["moves"]) for t in ai("records",domain="templates")[1]["templates"] if t["name"]=="臀腿+腹"][0]>=2,"合好了");ok(ai("plan",days={d(4):"臀腿+轻松跑 30 分钟"})[0]==400,"力量加有氧")
c,r=ai("plan",days={d(5):"跑步28"});ok(c==200 and "30" in str(r["days"]),"跑步28"+str(r))
ok(ai("goal",kg=65)[0]==200 and ai("goal",kg=5)[0]==400,"目标体重")
c,r=ai("workout",ex="深蹲*1*3*40",date=d(-4),start_time="18:30");ok(c==200,"几点练的");ok(ai("workout",ex="深蹲*1*4*40",start_time="25:99")[0]==400,"几点不对")
ok(len(ai("records",domain="trends")[1]["weeks_old_to_new"])==12,"十二周")
ok(ai("effort",value=3,date=d(-3))[0]==200,"感觉");ok(ai("setting",setting="warm",value="off")[0]==200,"设置");ok(ai("setting",setting="wipe",value="on")[0]==400,"不能乱改")
c,r=go("/v1/sync",{"seen":0},A);k=[x["kind"] for x in r["todo"]];ok(k[0]=="workout" and "days" in k and len(r["events"])>8,"手机拿到"+str(k))
c,r=go("/v1/sync",{"results":[{"id":x["id"],"ok":True} for x in r["todo"]],"snap":snap()},A);ok(r["todo"]==[],"都做完了")
c,r=ai("undo",id=W);ok(c==200,"撤回做过的");ok(go("/v1/sync",{},A)[1]["todo"][0]["body"]["target"]==W,"手机收到撤回")
c,r=ai("weight",kg=61);ok(ai("undo",id=r["id"])[0]==200 and len(go("/v1/sync",{},A)[1]["todo"])==1,"没做的直接取消")
ok(len(ai("writes")[1]["writes"])>5,"writes")
# 别家、别人
K2=go("/v1/link",{"app":"claude"},A)[1]["key"];ok(go("/ai/undo",{"id":W},K2)[0]==403,"别家不能撤")
A2=go("/v1/new")[1]["key"];K3=go("/v1/link",{"app":"claude"},A2)[1]["key"];go("/v1/sync",{"snap":snap()},A2);ok(go("/ai/undo",{"id":W},K3)[0]==404,"别人看不到")
ok(go("/v1/pack",{"key":K},A2)[0]==401,"别人拿不到包")
# 开关
go("/v1/sync",{"snap":snap(body=0,note=0)},A);ok(ai("records",domain="body")[0]==403 and ai("weight",kg=60)[0]==403 and "latest_weight" not in ai("summary")[1],"开关")
import sqlite3;ok("W1" not in sqlite3.connect(D+"/t.db").execute("select base from users where base like '%S1%'").fetchall()[0][0],"关了就不存")
go("/v1/sync",{"snap":snap()},A)
c,p=go("/v1/pack",{"key":K},A);ok(c==200 and K in p["text"] and "深蹲" in p["text"],"方案包");ok(all(x in p["text"] for x in ("【收到后先测试】","【规则】","==== 我的数据")) and set(json.loads(p["text"].split("====\n")[-1]))>={"summary","workouts","body","sleep","muscles","trends","exercise_names","plan_calendar","status"},"整份数据")
src=p["text"].split("```python\n")[1].split("```")[0];o=subprocess.run([sys.executable,"-c",src],capture_output=True,text=True).stdout;ok("synced_at" in o,"方案包里的代码能跑"+o)
c,s=go("/v1/pack",{"key":K,"short":True},A);ok(len(s["text"])<len(p["text"]),"精简版");open("/tmp/pack.txt","w").write(p["text"])
# 连接器
M=lambda m,p=None,i=1,k=K2:go("/mcp/"+k,{"jsonrpc":"2.0","id":i,"method":m,"params":p or {}} if i else {"jsonrpc":"2.0","method":m})
ok(M("initialize",{"protocolVersion":"2025-06-18"})[1]["result"]["serverInfo"]["title"]=="上杠","init");ok(M("notifications/initialized",i=None)[0]==202,"notif");ts=M("tools/list")[1]["result"]["tools"];ok(len(ts)==13,"tools")
call=lambda n,**a:M("tools/call",{"name":n,"arguments":a})[1]["result"]
ok(not call("summary")["isError"],"call");ok(not call("log_workout",moves=[{"name":"深蹲","sets":[{"kg":60,"reps":8}]}])["isError"],"call2");ok(not call("plan_days",days={d(2):"臀腿"})["isError"],"call3");ok(call("log_weight",kg="abc")["isError"],"call4")
ok(M("x")[1]["error"]["code"]==-32601,"unknown");ok(go("/mcp/xx",{"jsonrpc":"2.0","id":1,"method":"ping"})[0]==404,"坏钥匙 404");ok(go("/mcp/"+K2,method="GET")[0]==405,"GET")
# 作废、删光
go("/v1/unlink",{"app":"claude"},A);ok(M("ping")[0]==404,"作废");ok(go("/v1/bye",{},A)[0]==200 and ai("summary")[0]==401,"删光")
r=sqlite3.connect(D+"/t.db");ok(r.execute("select count(*) from events where uid not in (select id from users)").fetchone()[0]==0 and r.execute("select count(*) from users").fetchone()[0]==1,"真的删了")
for _ in range(320): c,r=go("/ai/summary",{},K3)
ok(c==429,"限次数");pr.kill();print("过了",n[0],"项")
