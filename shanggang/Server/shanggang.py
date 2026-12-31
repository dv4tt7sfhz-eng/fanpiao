#!/usr/bin/env python3
"""上杠和饭票的服务器（饭票那一半在 fanpiao.py）：手机把允许的那部分数据放上来，AI 来读、来写；写的先排队，手机打开时拿走照做。
只用 Python 自带的东西（3.9 以上）。钥匙只存指纹。地址不写在代码里。
  手机：POST /v1/new  /v1/sync  /v1/link  /v1/unlink  /v1/pack  /v1/bye     （Authorization: Bearer 手机钥匙）
  AI  ：POST /mcp/<AI 钥匙>（连接器）   POST /ai/<动作>（方案包，Authorization: Bearer AI 钥匙）
"""
import datetime as dt, hashlib, json, os, re, secrets, socket, sqlite3, ssl, sys, threading, time, uuid
from collections import defaultdict, deque
import importlib.util
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = os.environ.get("SG_PUBLIC", "http://127.0.0.1:8790")      # 对外的地址，方案包里要写
DBF = os.environ.get("SG_DB", "/tmp/sg.db")
VERSION = "1.1"
WEEK = "一二三四五六日"
APPS = {"claude": "Claude", "chatgpt": "ChatGPT", "doubao": "豆包", "yuanbao": "元宝", "qianwen": "千问", "deepseek": "DeepSeek", "kimi": "Kimi", "gemini": "Gemini"}

class Bad(Exception):
    """能直接念给人听的错误"""
    def __init__(s, why, code=400): super().__init__(why); s.why, s.code = why, code

# ---------------------------------------------------------------- 存
LOCK = threading.RLock()
def opendb():
    d = sqlite3.connect(DBF, check_same_thread=False, isolation_level=None); d.row_factory = sqlite3.Row
    d.execute("pragma journal_mode=wal"); d.execute("pragma foreign_keys=on"); d.execute("pragma secure_delete=on")
    d.executescript("""
    create table if not exists users(id text primary key, key text unique, base text, at real, made real);
    create table if not exists links(key text primary key, uid text references users(id) on delete cascade, app text, made real, used real);
    create table if not exists acts(id text primary key, uid text references users(id) on delete cascade, app text, kind text, body text, at real, state text, why text, sig text);
    create table if not exists events(seq integer primary key autoincrement, uid text references users(id) on delete cascade, app text, at real, what text, wrote int, act text);
    create index if not exists a1 on acts(uid, at); create index if not exists e1 on events(uid, seq);
    """)
    if "kind" not in [r["name"] for r in d.execute("pragma table_info(users)")]: d.execute("alter table users add column kind text not null default 'sg'")
    return d
DB = None
def q(sql, *a):
    with LOCK: return DB.execute(sql, a).fetchall()
def fp(k): return hashlib.sha256(k.encode()).hexdigest()

# ---------------------------------------------------------------- 限次数
HITS = defaultdict(deque)
def limit(name, n, sec):
    t = time.time()
    with LOCK:
        h = HITS[name]
        while h and h[0] < t - sec: h.popleft()
        if len(h) >= n: raise Bad(f"太快了，{int(h[0] + sec - t) + 1} 秒以后再试", 429)
        h.append(t)
        if len(HITS) > 20000:
            for k in [k for k, v in HITS.items() if not v or v[-1] < t - 3600]: del HITS[k]

# ---------------------------------------------------------------- 小工具
def num(v, lo, hi, what, whole=False):
    try: x = float(v)
    except (TypeError, ValueError): raise Bad(f"{what}要写成数字")
    if not (lo <= x <= hi): raise Bad(f"{what}要在 {lo:g} 到 {hi:g} 之间，收到的是 {x:g}")
    return int(round(x)) if whole else round(x, 2)
def words(v, n, what):
    s = re.sub(r"\s+", " ", str(v or "")).strip()
    if not s: raise Bad(f"没写{what}")
    return s[:n]
def show(k): return f"{k:g}"
def dayname(d): return d.isoformat() + " 周" + WEEK[d.weekday()]

class User:
    """一个人：手机最后放上来的 + 还在排队没做的"""
    name = "上杠"
    def __init__(s, uid, app):
        r = q("select * from users where id=?", uid)
        if not r: raise Bad(f"这把钥匙不能用了，请在{s.name}里重新拿一份", 401)
        s.id, s.app, s.at = uid, app, r[0]["at"] or 0
        s.d = json.loads(r[0]["base"] or "{}"); s.can = s.d.get("can") or {}
        for a in q("select * from acts where uid=? and state='wait' order by at, rowid", uid): s.lay(a["id"], a["kind"], json.loads(a["body"]), a["app"])
    # 今天是哪天按手机的时区算
    @property
    def today(s): return (dt.datetime.utcnow() + dt.timedelta(minutes=s.d.get("tz", 480))).date()
    def date(s, v, back=366, ahead=0):
        t = s.today
        if v in (None, "", "today", "今天"): return t
        if v in ("yesterday", "昨天"): return t - dt.timedelta(1)
        if v in ("tomorrow", "明天"): d = t + dt.timedelta(1)
        else:
            try: d = dt.date.fromisoformat(str(v)[:10])
            except ValueError: raise Bad(f"日期看不懂：{str(v)[:20]}。写成 2026-12-29 这样")
        if d > t + dt.timedelta(ahead): raise Bad(f"{d} 太靠后了，最多到 {t + dt.timedelta(ahead)}")
        if d < t - dt.timedelta(back): raise Bad(f"{d} 太早了")
        return d
    def need(s, k):
        if not s.can.get(k): raise Bad({"train": "用户在上杠里关掉了「看训练」", "body": "用户没有打开「看身体」（体重、睡觉、心情）", "note": "用户在上杠里关掉了「帮我记」", "plan": "用户在上杠里关掉了「改计划」"}[k] + "。要用的话，请他在上杠 → 我的 → AI 连接 → 设置里打开", 403)
    @property
    def train(s): return s.d.get("train") or {}
    @property
    def body(s): return s.d.get("body") or {}
    # 动作：认编号、认名字，认不出就给几个像的
    def move(s, v):
        t = re.sub(r"\s+", "", str(v or "")); ms = s.d.get("moves") or []
        for m in ms:
            if t == m["id"] or t == m["name"] or t in m.get("alias", []): return m
        hit = [m for m in ms if t and (t in m["name"] or m["name"] in t)]
        if len(hit) == 1: return hit[0]
        near = hit or sorted(ms, key=lambda m: -len(set(m["name"]) & set(t)))[:6]
        raise Bad(f"上杠里没有叫「{t[:20]}」的动作。像的有：{'、'.join(m['name'] for m in near[:8])}。全部动作用 records，domain=exercise_names 看")
    def mname(s, i): return next((m["name"] for m in s.d.get("moves") or [] if m["id"] == i), i)
    def tpl(s, v):
        t = str(v or "").strip()
        for x in s.train.get("templates", []) + s.train.get("courses", []):
            if t in (x["id"], x["name"]): return x
        m = re.fullmatch(r"(跑步|慢跑|走路|快走|骑车|跳绳|爬楼)\s*(\d{1,3})\s*(?:分钟|min)?", t)
        if m:
            k = {"慢跑": "跑步", "快走": "走路"}.get(m[1], m[1]); c = [x for x in s.train.get("courses", []) if x.get("kind") == k and x.get("minutes")]
            if c: return min(c, key=lambda x: (abs(x["minutes"] - int(m[2])), x.get("effort", 0)))
        raise Bad(f"没有叫「{t[:20]}」的训练。现在有：{'、'.join(x['name'] for x in s.train.get('templates', []))}")
    # 把一条改动先画在数据上，这样刚写完马上读也看得到
    def lay(s, aid, k, b, app):
        tr, bo = s.d.get("train"), s.d.get("body"); by = APPS.get(app, app)
        if k in ("workout", "edit_workout") and tr:
            i = b.get("target", aid); old = next((x for x in tr["sessions"] if x["id"] == i), None)
            new = {"id": i, "date": b["date"], "name": b["name"], "minutes": b.get("minutes"), "effort": b.get("effort"), "by": old.get("by") if old else by, "wait": True,
                   "items": [{"move": x["move"], "name": s.mname(x["move"]), "sets": x["sets"]} for x in b["items"]]}
            tr["sessions"] = sorted([x for x in tr["sessions"] if x["id"] != i] + [new], key=lambda x: x["date"])
        elif k == "effort" and tr:
            for x in tr["sessions"]:
                if x["id"] == b["target"]: x["effort"] = b["value"]
        elif k in ("weight", "edit_weight") and bo:
            i = b.get("target", aid); old = next((x for x in bo["weights"] if x["id"] == i), None)
            bo["weights"] = sorted([x for x in bo["weights"] if x["id"] != i] + [{"id": i, "date": b["date"], "kg": b["kg"], "by": old.get("by") if old else by, "wait": True}], key=lambda x: x["date"])
        elif k == "template" and tr:
            new = {"id": b["id"], "name": b["name"], "by": b.get("by") or by, "wait": True, "items": [dict(x, name=s.mname(x["move"])) for x in b["items"]]}
            i = next((n for n, x in enumerate(tr["templates"]) if x["id"] == b["id"]), None)
            if i is None: tr["templates"].append(new)
            else: tr["templates"][i] = new
        elif k == "days" and tr:
            for x in tr.get("days", []):
                if x["date"] in b["days"]:
                    v = b["days"][x["date"]]; t = next((z for z in tr["templates"] + tr.get("courses", []) if z["id"] == v), None)
                    x.update(kind="休息" if v == "rest" else "练", name=None if v == "rest" else (t or {}).get("name", v), id=None if v == "rest" else v, wait=True)
        elif k == "delete":
            if b["type"] == "weight" and bo: bo["weights"] = [x for x in bo["weights"] if x["id"] != b["target"]]
            if b["type"] == "workout" and tr: tr["sessions"] = [x for x in tr["sessions"] if x["id"] != b["target"]]
            if b["type"] == "template" and tr: tr["templates"] = [x for x in tr["templates"] if x["id"] != b["target"]]

# ---------------------------------------------------------------- 记下 AI 做了什么
def event(u, what, wrote=0, act=None):
    with LOCK:
        t = time.time()
        if not wrote and q("select 1 from events where uid=? and app=? and what=? and at>?", u.id, u.app, what, t - 600): return
        DB.execute("insert into events(uid,app,at,what,wrote,act) values(?,?,?,?,?,?)", (u.id, u.app, t, what, wrote, act))
def write(u, kind, body, what, twice=False):
    """排进队里。30 分钟内一模一样的只记一次"""
    sig = fp(kind + json.dumps({k: v for k, v in body.items() if k not in ("id",)}, sort_keys=True, ensure_ascii=False)); t = time.time()
    with LOCK:
        if not twice:
            r = q("select id from acts where uid=? and app=? and sig=? and at>? and state in ('wait','done')", u.id, u.app, sig, t - 1800)
            if r: return {"ok": True, "id": r[0]["id"], "said": f"30 分钟内已经写过一模一样的了，没有重复写：{what}"}
        if q("select count(*) n from acts where uid=? and state='wait'", u.id)[0]["n"] >= 200: raise Bad(f"排队的太多了，请用户先打开一次{u.name}", 429)
        i = str(uuid.uuid4()).upper()
        DB.execute("insert into acts values(?,?,?,?,?,?,?,?,?)", (i, u.id, u.app, kind, json.dumps(body, ensure_ascii=False), t, "wait", None, sig)); event(u, what, 1, i); u.lay(i, kind, body, u.app)
    fresh = t - u.at < 120
    return {"ok": True, "id": i, "said": f"✅ 已写进{u.name}：{what}", "phone": f"手机现在开着{u.name}，几秒内会出现" if fresh else f"手机下次打开{u.name}时会出现", "undo": f"写错了可以用 undo，id={i}"}

# ---------------------------------------------------------------- 读
DOMAINS = {"workouts": "训练记录", "body": "体重", "sleep": "睡觉", "mood": "心情", "cardio": "有氧", "trends": "每个动作的力量变化", "muscles": "肌肉恢复", "training_load": "这周练得多不多", "templates": "训练模板", "plan_calendar": "未来 14 天的安排", "exercise_names": "动作库", "profile": "个人情况", "status": "今天的状态", "editable": "能改的记录和编号", "settings": "能改的设置"}
SETTINGS = {"warm": "大重量以前先排热身", "count": "开始前倒数 3、2、1", "sound": "提示音", "buzz": "震动", "voice": "有氧课用说话提醒", "forget": "多少分钟没动静就提醒（0 是不提醒）", "goal": "目标体重，公斤（0 是不要目标）"}
def span(u, p, n=31):
    e = u.date(p.get("end_date"), 3700); s_ = p.get("start_date"); s_ = u.date(s_, 3700) if s_ else e - dt.timedelta(int(num(p.get("days", n), 1, 366, "天数", True)) - 1)
    if (e - s_).days > 366: raise Bad("一次最多看 366 天")
    if s_ > e: raise Bad("开始日期比结束日期还晚")
    return s_.isoformat(), e.isoformat()
def sess(x):
    o = {"id": x["id"], "date": x["date"], "name": x["name"], "minutes": x.get("minutes")}
    if x.get("effort"): o["effort"] = ["轻松", "适中", "困难", "竭尽全力"][x["effort"] - 1]
    if x.get("km"): o["km"] = x["km"]
    if x.get("kind"): o["kind"] = x["kind"]
    if x.get("items"): o["moves"] = [{"name": i["name"], "sets": [(f"{show(s[0])}kg×" if s[0] else "") + str(s[1]) for s in i["sets"]]} for i in x["items"]]
    if x.get("by"): o["written_by"] = x["by"]
    if x.get("wait"): o["note"] = "还没送到手机"
    return o
def item(i): return {"move": i["move"], "name": i["name"], "sets": i["sets"], "reps": i["reps"], "rest": i.get("rest"), "kg": i.get("kg")}
def read(u, dom, p, log=True):
    if dom not in DOMAINS: raise Bad("domain 只能是：" + "、".join(DOMAINS))
    if dom in ("body", "sleep", "mood", "profile"): u.need("body")
    elif dom not in ("exercise_names", "settings", "editable"): u.need("train")
    if log: event(u, "看了" + DOMAINS[dom])
    tr, bo = u.train, u.body
    if dom == "workouts":
        a, b = span(u, p); r = [x for x in tr["sessions"] if a <= x["date"] <= b]
        if p.get("exercise"): m = u.move(p["exercise"]); r = [dict(x, items=[i for i in x.get("items") or [] if i["move"] == m["id"]]) for x in r if any(i["move"] == m["id"] for i in x.get("items") or [])]
        return {"range": [a, b], "count": len(r), "sessions": [sess(x) for x in r], "unit": "kg"}
    if dom == "cardio": a, b = span(u, p); return {"range": [a, b], "sessions": [sess(x) for x in tr["sessions"] if a <= x["date"] <= b and not x.get("items")]}
    if dom == "body": a, b = span(u, p, 90); return {"range": [a, b], "weights": [{k: v for k, v in x.items() if k in ("id", "date", "kg", "by")} for x in bo["weights"] if a <= x["date"] <= b], "goal_kg": bo.get("goal")}
    if dom in ("sleep", "mood"): a, b = span(u, p); return {"range": [a, b], dom: [x for x in bo.get(dom, []) if a <= x["date"] <= b], "note": "只有用户自己在上杠里记的，不含苹果健康"}
    if dom == "profile": return bo.get("person") or {"note": "用户没填"}
    if dom == "trends":
        r = tr.get("best", [])
        if p.get("exercise"): m = u.move(p["exercise"]); r = [x for x in r if x["move"] == m["id"]]
        wk = []; mon = u.today - dt.timedelta(u.today.weekday())
        for k in range(11, -1, -1):
            a = (mon - dt.timedelta(7 * k)).isoformat(); b = (mon - dt.timedelta(7 * k - 6)).isoformat(); xs = [x for x in tr["sessions"] if a <= x["date"] <= b]
            ss = [t for x in xs for i in x.get("items") or [] for t in i["sets"]]; wk.append({"week_from": a, "sessions": len(xs), "minutes": sum(x.get("minutes") or 0 for x in xs), "sets": len(ss), "volume_kg": round(sum(t[0] * t[1] for t in ss))})
        return {"moves": r, "weeks_old_to_new": wk, "note": "est 是估算最多能举一次的重量：重量×(1+次数÷30)。next 是下次打算用的重量", "unit": "kg"}
    if dom == "muscles":
        part = {m["id"]: m["part"] for m in u.d.get("moves") or []}; v = defaultdict(lambda: [0, 0])
        for x in tr["sessions"]:
            n = (u.today - dt.date.fromisoformat(x["date"])).days
            if 0 <= n < 14:
                for i in x.get("items") or []: v[part.get(i["move"], "其他")][n // 7] += len(i["sets"])
        return {"muscles": tr.get("muscles", []), "sets_by_part": [{"part": k, "last_7_days": a, "the_7_days_before": b} for k, (a, b) in v.items()], "note": "pct 是按上次练了几组、过了多久估的，不是医学检查", "avoid": tr.get("avoid")}
    if dom == "training_load": a, b = span(u, p, 28); return dict(tr.get("load") or {}, range=[a, b], sessions=[{k: v for k, v in sess(x).items() if k in ("date", "name", "minutes", "effort")} for x in tr["sessions"] if a <= x["date"] <= b])
    if dom == "status":
        t = u.today.isoformat(); o = {"today": dayname(u.today), "plan": next(({"kind": x["kind"], "name": x.get("name")} for x in tr.get("days", []) if x["date"] == t), None), "trained_today": [x["name"] for x in tr["sessions"] if x["date"] == t], "load_words": (tr.get("load") or {}).get("words"), "still_tired": [m["name"] for m in tr.get("muscles", []) if m.get("pct", 100) < 80], "avoid": tr.get("avoid")}
        if u.can.get("body"): o.update(sleep=(bo.get("sleep") or [None])[-1], mood=(bo.get("mood") or [None])[-1])
        return o
    if dom == "templates": return {"templates": [{"id": t["id"], "name": t["name"], "can_edit": not t.get("locked"), "written_by": t.get("by"), "moves": [item(i) for i in t["items"]]} for t in tr["templates"]], "note": "can_edit=false 的是上杠自己每周算出来的课，不能改，可以另存一套新的"}
    if dom == "plan_calendar": return {"mode": tr.get("mode"), "days": tr.get("days", []), "courses": [c["name"] for c in tr.get("courses", [])], "note": "每天只能排一样"}
    if dom == "exercise_names":
        o = defaultdict(list)
        for m in u.d.get("moves") or []: o[m["part"]].append(m["name"] + "（" + m["gear"] + ("，按秒" if m.get("sec") else "") + ("，左右分开" if m.get("side") else "") + "）")
        return {"moves": o, "gear_here": tr.get("gear")}
    if dom == "settings": return {"settings": [{"key": k, "what": v, "now": (u.d.get("settings") or {}).get(k)} for k, v in SETTINGS.items()]}
    o = {}
    if u.can.get("train"): a, b = span(u, p); o["workout"] = [{"id": x["id"], "date": x["date"], "name": x["name"], "written_by": x.get("by") or "用户自己"} for x in tr["sessions"] if a <= x["date"] <= b and x.get("items")]
    if u.can.get("body"): a, b = span(u, p); o["weight"] = [{"id": x["id"], "date": x["date"], "kg": x["kg"], "written_by": x.get("by") or "用户自己"} for x in bo["weights"] if a <= x["date"] <= b]
    return o
def synced(u): return (dt.datetime.utcfromtimestamp(u.at) + dt.timedelta(minutes=u.d.get("tz", 480))).strftime("%Y-%m-%d %H:%M") if u.at else None
def summary(u, p=None, log=True):
    o = {"synced_at": synced(u), "today": dayname(u.today), "allowed": {"看训练": bool(u.can.get("train")), "看身体": bool(u.can.get("body")), "帮我记": bool(u.can.get("note")), "改计划": bool(u.can.get("plan"))}}
    o["available_domains"] = [k for k in DOMAINS if (u.can.get("body") if k in ("body", "sleep", "mood", "profile") else k in ("exercise_names", "settings", "editable") or u.can.get("train"))]
    if u.can.get("train"):
        r = u.train["sessions"]; wk = (u.today - dt.timedelta(6)).isoformat()
        o.update(sessions_last_7_days=len([x for x in r if x["date"] >= wk]), last_sessions=[sess(x) for x in r[-3:]], next_days=[x for x in u.train.get("days", []) if x["date"] >= u.today.isoformat()][:7], muscles=u.train.get("muscles"), load=u.train.get("load"), avoid=u.train.get("avoid"), templates=[t["name"] for t in u.train["templates"]])
    if u.can.get("body"): o.update(latest_weight=(u.body["weights"] or [None])[-1], goal_kg=u.body.get("goal"), last_sleep=(u.body.get("sleep") or [None])[-1])
    if log: event(u, "看了最近的情况")
    return o

# ---------------------------------------------------------------- 写
def sets(m, v):
    """[{kg,reps}] 或 [[kg,reps]]"""
    if not isinstance(v, list) or not v: raise Bad(f"{m['name']}没写每组的重量和次数")
    if len(v) > 20: raise Bad(f"{m['name']}组数太多了，最多 20 组")
    o = []
    for s in v:
        kg, r = (s.get("kg", s.get("weight", 0)), s.get("reps")) if isinstance(s, dict) else (s[0], s[1]) if isinstance(s, (list, tuple)) and len(s) == 2 else (0, s)
        o.append([num(kg or 0, 0, 500, f"{m['name']}的重量"), num(r, 1, 600, f"{m['name']}的次数", True)])
    return o
def lines(v):
    """动作名*组数*次数*重量|……"""
    o = []
    for l in re.split(r"[|\n]", str(v)):
        if not l.strip(): continue
        a = [x.strip() for x in re.split(r"[*×xX]", l)]
        if len(a) < 3: raise Bad(f"这一条看不懂：{l.strip()[:30]}。写成 动作名*组数*次数*重量")
        o.append((a[0], num(a[1], 1, 20, "组数", True), num(a[2], 1, 600, "次数", True), num(re.sub(r"[^\d.]", "", a[3]) or 0, 0, 500, "重量") if len(a) > 3 else None))
    return o
def did(u, p):
    v = p.get("moves", p.get("exercises"))
    if not v and p.get("ex"): v = [{"name": n, "sets": [[k or 0, r]] * s} for n, s, r, k in lines(p["ex"])]
    if not isinstance(v, list) or not v: raise Bad("没写练了哪些动作")
    if len(v) > 20: raise Bad("动作太多了，一次最多 20 个")
    o = []
    for x in v: m = u.move(x.get("name") or x.get("move")); o.append({"move": m["id"], "sets": sets(m, x.get("sets"))})
    return o
def pitems(u, v):
    if isinstance(v, str): v = [{"name": n, "sets": s, "reps": r, "kg": k} for n, s, r, k in lines(v)]
    if not isinstance(v, list) or not v: raise Bad("没写有哪些动作")
    if len(v) > 20: raise Bad("动作太多了，最多 20 个")
    o = []
    for x in v:
        m = u.move(x.get("name") or x.get("move") or x.get("exercise_name")); i = {"move": m["id"], "sets": num(x.get("sets", 3), 1, 10, "组数", True), "reps": num(x.get("reps", 10), 1, 300, "次数", True), "rest": num(x.get("rest") or (90 if m["gear"] == "杠铃" else 60), 15, 300, "歇多久", True)}
        if x.get("kg") is not None: i["kg"] = num(x["kg"], 0, 500, "重量")
        if any(z["move"] == i["move"] for z in o): raise Bad(f"{m['name']}写了两遍")
        o.append(i)
    return o
def brief(u, its): return "、".join(u.mname(i["move"]) for i in its[:3]) + (f"等 {len(its)} 个动作" if len(its) > 3 else "")
def find(u, typ, i):
    if typ not in ("workout", "weight", "template"): raise Bad("type 只能是 workout、weight、template")
    xs = {"workout": lambda: u.train.get("sessions", []), "weight": lambda: u.body.get("weights", []), "template": lambda: u.train.get("templates", [])}[typ]()
    x = next((x for x in xs if x["id"] == i or (typ == "template" and x["name"] == i)), None)
    if not x: raise Bad("找不到这个编号，先用 records，domain=editable 看最新的", 404)
    return x
def recent(u, d): return (dt.date.fromisoformat(d) - u.today).days >= -366

def clock(v):
    m = re.search(r"(?:^|[ T])([01]?\d|2[0-3]):([0-5]\d)$", str(v).strip())
    if not m: raise Bad("start_time 写成 18:30 或者 2026-12-29 18:30")
    return f"{int(m[1]):02d}:{m[2]}"
def a_workout(u, p):
    u.need("note"); u.need("train"); its = did(u, p); d = u.date(p.get("date"))
    b = {"date": d.isoformat(), "name": words(p.get("name") or "随便练", 12, "名字"), "items": its}
    n = sum(len(x["sets"]) for x in its); b["minutes"] = num(p.get("minutes") or p.get("duration_min") or max(10, n * 3), 1, 600, "分钟", True)
    if p.get("effort"): b["effort"] = num(p["effort"], 1, 4, "感觉（1 轻松到 4 竭尽全力）", True)
    if p.get("start_time"): b["start"] = clock(p["start_time"])
    return write(u, "workout", b, f"记了 {d.month}月{d.day}日 {b['name']}：{brief(u, its)}")
def a_weight(u, p):
    u.need("note"); d = u.date(p.get("date")); kg = num(p.get("kg"), 25, 300, "体重"); return write(u, "weight", {"date": d.isoformat(), "kg": round(kg, 1)}, f"记了体重 {show(round(kg, 1))} 公斤")
def a_template(u, p):
    u.need("plan"); u.need("train"); its = pitems(u, p.get("moves") or p.get("ex")); name = words(p.get("name"), 10, "名字")
    if any(t["name"] == name for t in u.train["templates"]): raise Bad(f"已经有一套叫「{name}」了。要改它用 edit_template，要新的就换个名字")
    if len(u.train["templates"]) >= 40: raise Bad("训练太多了，先删掉几套")
    i = "aip-" + secrets.token_hex(5); r = write(u, "template", {"id": i, "name": name, "items": its, "by": APPS[u.app]}, f"存了一套训练：{name}"); r["template"] = name; return r
def a_edit_template(u, p):
    u.need("plan"); u.need("train"); t = find(u, "template", p.get("template") or p.get("id"))
    if t.get("locked"): raise Bad("这一套是上杠自己每周算出来的课，不能改。可以用 template 另存一套新的")
    its = [{k: i[k] for k in ("move", "sets", "reps", "rest") if i.get(k) is not None} for i in t["items"]]
    if p.get("moves"): its = pitems(u, p["moves"])
    for n in p.get("remove") or []:
        m = u.move(n); k = len(its); its = [i for i in its if i["move"] != m["id"]]
        if len(its) == k: raise Bad(f"「{t['name']}」里没有{m['name']}")
    for x in p.get("modify") or []:
        m = u.move(x.get("name") or x.get("exercise_name")); i = next((i for i in its if i["move"] == m["id"]), None)
        if not i: raise Bad(f"「{t['name']}」里没有{m['name']}")
        for k, lo, hi in (("sets", 1, 10), ("reps", 1, 300), ("rest", 15, 300)):
            if x.get(k) is not None: i[k] = num(x[k], lo, hi, k, True)
        if x.get("kg") is not None: i["kg"] = num(x["kg"], 0, 500, "重量")
    if p.get("add"): its += pitems(u, p["add"])
    if not its: raise Bad("不能把动作全删光")
    if len({i["move"] for i in its}) < len(its): raise Bad("有动作重复了")
    if len(its) > 20: raise Bad("动作太多了，最多 20 个")
    name = words(p.get("rename_to") or t["name"], 10, "名字")
    return write(u, "template", {"id": t["id"], "name": name, "items": its, "edit": True, "by": t.get("by") or ""}, f"改了训练：{name}")
def join(u, x):
    """一天练两套：并成一套新的存起来"""
    ts = [u.tpl(a) for a in x.split("+") if a.strip()]; its = []
    if any("items" not in t for t in ts): raise Bad(f"「{x}」：力量和有氧不能排在同一天，分开排两天，或者只排一样")
    for t in ts: its += [{k: i[k] for k in ("move", "sets", "reps", "rest") if i.get(k) is not None} for i in t["items"] if not any(z["move"] == i["move"] for z in its)]
    if len(its) > 20: raise Bad(f"「{x}」合起来动作太多了，最多 20 个")
    i = "aip-" + secrets.token_hex(5); n = x[:12]; write(u, "template", {"id": i, "name": n, "items": its, "by": APPS[u.app]}, f"存了一套训练：{n}"); return {"id": i, "name": n}
def a_plan(u, p):
    """days：{日期: 名字} 或者 周一到周日 7 个用 | 隔开"""
    u.need("plan"); u.need("train"); v = p.get("days"); o = {}; t = u.today; end = 92
    if isinstance(v, str):
        a = [x.strip() for x in v.split("|")]
        if len(a) != 7: raise Bad(f"要从周一到周日写满 7 天，用 | 隔开，收到 {len(a)} 个")
        mon = t - dt.timedelta(t.weekday())
        for w in range(num(p.get("weeks", 1), 1, 12, "几周", True)):
            for k, x in enumerate(a):
                d = mon + dt.timedelta(w * 7 + k)
                if d >= t: o[d.isoformat()] = x
    elif isinstance(v, dict): o = {u.date(k, 0, end).isoformat(): x for k, x in v.items()}
    else: raise Bad("没写哪天练什么")
    if not o: raise Bad("这几天都过去了")
    out, names = {}, {}
    for k, x in o.items():
        x = str(x or "").strip()
        if "+" in x and x not in names and not any(z["name"] == x for z in u.train["templates"]): names[x] = join(u, x)
        if x in ("休息", "rest", "-", ""): out[k] = "rest"
        else: z = names.get(x) or u.tpl(x); names[x] = z; out[k] = z["id"]
    ks = sorted(out); f = lambda k: f"{int(k[5:7])}月{int(k[8:])}日"
    r = write(u, "days", {"days": out}, f"排了 {f(ks[0])}" + (f"到 {f(ks[-1])}" if len(ks) > 1 else "") + "的计划"); r["days"] = {k: ("休息" if v == "rest" else next((z["name"] for z in names.values() if z["id"] == v), v)) for k, v in out.items()}; return r
def a_effort(u, p):
    u.need("note"); u.need("train"); v = num(p.get("value"), 1, 4, "感觉（1 轻松、2 适中、3 困难、4 竭尽全力）", True)
    if p.get("id"): x = find(u, "workout", p["id"])
    else:
        d = u.date(p.get("date")).isoformat(); x = next((x for x in reversed(u.train["sessions"]) if x["date"] == d and (not p.get("name") or p["name"] in x["name"])), None)
        if not x: raise Bad(f"{d} 没有训练记录")
    return write(u, "effort", {"target": x["id"], "value": v}, f"把 {x['name']} 的感觉记成{['轻松', '适中', '困难', '竭尽全力'][v - 1]}")
def a_edit(u, p):
    u.need("note"); typ = p.get("type"); x = find(u, typ, p.get("id"))
    if typ == "weight":
        u.need("body"); b = {"target": x["id"], "date": u.date(p.get("date") or x["date"]).isoformat(), "kg": round(num(p.get("kg", x["kg"]), 25, 300, "体重"), 1)}; return write(u, "edit_weight", b, f"把体重改成 {show(b['kg'])} 公斤")
    if typ == "template": return a_edit_template(u, dict(p, template=x["id"]))
    u.need("train")
    if not x.get("items"): raise Bad("有氧记录现在不能改")
    if not recent(u, x["date"]): raise Bad("太早的训练不能改")
    its = [{"move": i["move"], "sets": [list(s) for s in i["sets"]]} for i in x["items"]]
    for r in p.get("rename") or []:
        a, b = u.move(r.get("from")), u.move(r.get("to")); i = next((i for i in its if i["move"] == a["id"]), None)
        if not i: raise Bad(f"这次训练里没有{a['name']}")
        i["move"] = b["id"]
    for n in p.get("remove") or []:
        m = u.move(n); k = len(its); its = [i for i in its if i["move"] != m["id"]]
        if len(its) == k: raise Bad(f"这次训练里没有{m['name']}")
    for r in p.get("exercises") or p.get("moves") or []:
        m = u.move(r.get("name")); n = sets(m, r.get("sets")); i = next((i for i in its if i["move"] == m["id"]), None)
        if i: i["sets"] = n
        else: its.append({"move": m["id"], "sets": n})
    for r in p.get("modify") or []:
        m = u.move(r.get("name")); i = next((i for i in its if i["move"] == m["id"]), None)
        if not i: raise Bad(f"这次训练里没有{m['name']}")
        w = r.get("kg", r.get("weight")); n = r.get("set")
        if n is not None and not 1 <= num(n, 1, 99, "第几组", True) <= len(i["sets"]): raise Bad(f"{m['name']}只有 {len(i['sets'])} 组")
        for k, s in enumerate(i["sets"]):
            if n is None or k == int(n) - 1:
                if w is not None: s[0] = num(w, 0, 500, "重量")
                if r.get("reps") is not None: s[1] = num(r["reps"], 1, 600, "次数", True)
    if not its: raise Bad("动作不能全删光。要删掉整次训练用 delete")
    b = {"target": x["id"], "date": u.date(p.get("date") or x["date"]).isoformat(), "name": words(p.get("name") or p.get("title") or x["name"], 12, "名字"), "items": its, "minutes": num(p.get("minutes") or p.get("duration_min") or x.get("minutes") or 30, 1, 1440, "分钟", True)}
    if x.get("effort"): b["effort"] = x["effort"]
    if p.get("start_time"):
        b["start"] = clock(p["start_time"]); m = re.match(r"\s*(\d{4}-\d\d-\d\d)[ T]", str(p["start_time"]))
        if m: b["date"] = u.date(m[1]).isoformat()
    return write(u, "edit_workout", b, f"改了 {int(b['date'][5:7])}月{int(b['date'][8:])}日 {b['name']}")
def a_delete(u, p):
    typ = p.get("type"); u.need("plan" if typ == "template" else "note"); ids = p.get("ids") or [p.get("id")]; out = []
    if not isinstance(ids, list) or not 1 <= len(ids) <= 20: raise Bad("一次删 1 到 20 条")
    xs = [find(u, typ, i) for i in ids]
    for x in xs:
        if x.get("by") != APPS[u.app]: raise Bad(f"「{x.get('name') or x['date']}」不是你写的，不能删。写错了可以用 edit 改", 403)
    for x in xs: out.append(write(u, "delete", {"type": typ, "target": x["id"]}, "删了自己写的：" + (x.get("name") or f"{x['date']} 的体重")))
    return out[0] if len(out) == 1 else {"ok": True, "said": f"✅ 删了 {len(out)} 条", "each": out}
def a_setting(u, p):
    k = p.get("setting") or p.get("key")
    if k in (None, "list"): return read(u, "settings", p)
    u.need("plan")
    if k not in SETTINGS: raise Bad("能改的只有：" + "、".join(SETTINGS))
    v = p.get("value")
    if k == "goal":
        u.need("body"); v = num(v, 0, 250, "目标体重")
        if v and v < 30: raise Bad("目标体重太低了")
        return write(u, "setting", {"key": k, "value": round(v * 10)}, f"把目标体重定成 {show(round(v, 1))} 公斤" if v else "去掉了目标体重")
    if k == "forget": v = num(v, 0, 180, "分钟", True)
    else:
        z = str(v).lower()
        if z not in ("true", "false", "1", "0", "on", "off", "开", "关"): raise Bad("写 on 或 off")
        v = z in ("true", "1", "on", "开")
    return write(u, "setting", {"key": k, "value": v}, f"把「{SETTINGS[k]}」" + (f"改成 {v} 分钟" if k == "forget" else "打开了" if v else "关掉了"))
def a_goal(u, p): return a_setting(u, {"setting": "goal", "value": p.get("kg", p.get("weight_kg"))})
def a_undo(u, p):
    r = q("select * from acts where id=? and uid=?", str(p.get("id") or "").upper(), u.id)
    if not r: raise Bad("找不到这个编号，用 writes 看你最近写了什么", 404)
    a = r[0]
    if a["app"] != u.app: raise Bad("这一条不是你写的，请用户自己在 App 里撤回", 403)
    if a["state"] in ("undone", "failed"): return {"ok": True, "said": "这一条已经撤回了，或者本来就没写成"}
    what = (q("select what from events where act=? and wrote=1 order by seq limit 1", a["id"]) or [{"what": "一条改动"}])[0]["what"]
    with LOCK:
        if a["state"] == "wait" and DB.execute("update acts set state='undone' where id=? and state='wait'", (a["id"],)).rowcount: event(u, "撤回了：" + what, 1, None); return {"ok": True, "said": f"✅ 撤回了：{what}"}
    r = write(u, "undo", {"target": a["id"]}, "撤回了：" + what); q("update acts set state='undone' where id=?", a["id"]); return r   # 手机没撤成会改回来
def a_writes(u, p):
    return {"writes": [{"id": r["act"], "at": dt.datetime.utcfromtimestamp(r["at"] + u.d.get("tz", 480) * 60).strftime("%m-%d %H:%M"), "what": r["what"], "state": {"wait": "等手机打开", "done": "已经在手机里", "undone": "撤回了", "failed": "没写成：" + (r["why"] or "")}[r["state"]]}
                       for r in q("select e.act, e.at, e.what, a.state, a.why from events e join acts a on a.id=e.act where e.uid=? and e.app=? order by e.seq desc limit 20", u.id, u.app)]}
ACTIONS = {"summary": summary, "records": lambda u, p: read(u, p.get("domain", "workouts"), p), "workout": a_workout, "weight": a_weight, "template": a_template, "edit_template": a_edit_template, "week": a_plan, "plan": a_plan, "effort": a_effort, "edit": a_edit, "delete": a_delete, "setting": a_setting, "goal": a_goal, "undo": a_undo, "writes": a_writes}

# ---------------------------------------------------------------- 连接器（MCP）
S = lambda d, **k: dict(type="string", description=d, **k)
N = lambda d: dict(type="number", description=d)
def O(props, need=()): return {"type": "object", "properties": props, "required": list(need)}
SET = {"type": "array", "description": "每一组", "items": O({"kg": N("公斤，自重写 0"), "reps": N("次数；按秒的动作写秒数")}, ["reps"])}
DID = {"type": "array", "description": "练了哪些动作", "items": O({"name": S("动作名，从动作库里选"), "sets": SET}, ["name", "sets"])}
PIT = {"type": "array", "description": "有哪些动作", "items": O({"name": S("动作名，从动作库里选"), "sets": N("几组"), "reps": N("每组几次"), "rest": N("歇几秒"), "kg": N("多重，不知道就不写")}, ["name", "sets", "reps"])}
DATE = S("日期，写成 2026-12-29；不写就是今天，也可以写 yesterday")
TOOLS = [
    ("summary", "看用户最近的情况：这周练了几次、最近三次训练、接下来 7 天的安排、肌肉恢复、体重。回答训练问题以前先用它。", O({}), "r"),
    ("records", "看某一类记录。" + "；".join(f"{k} {v}" for k, v in DOMAINS.items()), O({"domain": S("哪一类", enum=list(DOMAINS)), "days": N("最近几天"), "start_date": S("从哪天"), "end_date": S("到哪天"), "exercise": S("只看某个动作（workouts、trends 能用）")}, ["domain"]), "r"),
    ("log_workout", "记一次已经练完的训练。用户说「我练了……」就用。", O({"moves": DID, "date": DATE, "name": S("这次训练叫什么，最多 12 个字"), "minutes": N("练了多少分钟"), "effort": N("感觉：1 轻松 2 适中 3 困难 4 竭尽全力")}, ["moves"]), "w"),
    ("log_weight", "记体重。", O({"kg": N("公斤"), "date": DATE}, ["kg"]), "w"),
    ("save_template", "存一套新的训练。先把内容给用户看过、同意了再存。", O({"name": S("名字，最多 10 个字"), "moves": PIT}, ["name", "moves"]), "w"),
    ("edit_template", "改一套已有的训练：加动作、删动作、改组数次数重量、改名字。", O({"template": S("名字或编号"), "add": PIT, "remove": {"type": "array", "items": S("动作名")}, "modify": {"type": "array", "items": O({"name": S("动作名"), "sets": N("几组"), "reps": N("几次"), "rest": N("歇几秒"), "kg": N("多重")}, ["name"])}, "rename_to": S("新名字")}, ["template"]), "w"),
    ("plan_days", "把训练排到日历上。先给用户看过、同意了再排。每天只能排一样。", O({"days": {"type": "object", "description": "日期对应训练名，休息写「休息」，例如 {\"2026-12-30\":\"臀腿\"}", "additionalProperties": {"type": "string"}}, "week": S("也可以写周一到周日 7 个，用 | 隔开，例如 推|休息|拉|休息|腿|休息|休息"), "weeks": N("week 重复几周")}), "w"),
    ("set_effort", "给一次训练记感觉。", O({"value": N("1 轻松 2 适中 3 困难 4 竭尽全力"), "id": S("训练编号；不写就按日期找"), "date": DATE}, ["value"]), "w"),
    ("edit_record", "改一条已有的记录。用户说「记错了」就改原来那条，不要再新记。先用 records 的 editable 拿编号。", O({"type": S("哪种", enum=["workout", "weight"]), "id": S("编号"), "kg": N("体重改成多少"), "date": S("日期改成哪天"), "name": S("训练改名"), "minutes": N("分钟"), "modify": {"type": "array", "description": "改某个动作：不写 set 就是全部组", "items": O({"name": S("动作名"), "set": N("第几组"), "kg": N("重量"), "reps": N("次数")}, ["name"])}, "moves": DID, "remove": {"type": "array", "items": S("要删的动作")}, "rename": {"type": "array", "items": O({"from": S("原来的动作"), "to": S("改成")}, ["from", "to"])}}, ["type", "id"]), "w"),
    ("delete_record", "删掉你自己写进去的记录。用户自己记的不能删。删以前先问用户。", O({"type": S("哪种", enum=["workout", "weight", "template"]), "id": S("编号")}, ["type", "id"]), "d"),
    ("change_setting", "改上杠的设置：" + "；".join(f"{k} {v}" for k, v in SETTINGS.items()), O({"setting": S("哪一项", enum=list(SETTINGS)), "value": S("on 或 off；forget 写分钟，goal 写公斤")}, ["setting", "value"]), "w"),
    ("undo", "撤回你刚才写的一条。", O({"id": S("写的时候返回的编号")}, ["id"]), "w"),
    ("recent_writes", "看你最近写了什么、手机收到没有。", O({}), "r"),
]
MAP = {"log_workout": "workout", "log_weight": "weight", "save_template": "template", "plan_days": "plan", "set_effort": "effort", "edit_record": "edit", "delete_record": "delete", "change_setting": "setting", "recent_writes": "writes"}
TELL = "上杠是用户的力量训练 App。单位都是公斤。用户说练了什么、称了多少就直接记；排计划、改模板先给他看，同意了再写；删东西以前先问。结果里有 ✅ 才算写进去了，出错就照实说，不要假装写了。身体不舒服、受伤这类问题只给一般建议，提醒他去看医生。用简单的中文说话。"
def mcp(u, m):
    k, i, p = m.get("method"), m.get("id"), m.get("params") or {}; f = half(u)
    if i is None: return None
    ok = lambda r: {"jsonrpc": "2.0", "id": i, "result": r}
    if k == "initialize": return ok({"protocolVersion": p.get("protocolVersion") if p.get("protocolVersion") in ("2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25") else "2025-06-18", "capabilities": {"tools": {"listChanged": False}}, "serverInfo": {"name": f.TITLE[0], "title": f.TITLE[1], "version": VERSION}, "instructions": f.TELL})
    if k == "ping": return ok({})
    if k == "tools/list": return ok({"tools": [{"name": n, "description": d, "inputSchema": s, "annotations": {"readOnlyHint": w == "r", "destructiveHint": w == "d", "idempotentHint": w == "r", "openWorldHint": False}} for n, d, s, w in f.TOOLS]})
    if k == "tools/call":
        n = p.get("name"); a = p.get("arguments") or {}
        if n not in {t[0] for t in f.TOOLS}: return {"jsonrpc": "2.0", "id": i, "error": {"code": -32602, "message": "没有这个工具"}}
        try:
            if not isinstance(a, dict): raise Bad("参数写错了")
            n, a = f.call(n, a); r, bad = run(u, n, a), False
        except Bad as e: r, bad = {"ok": False, "why": "❌ " + e.why}, True
        return ok({"content": [{"type": "text", "text": json.dumps(r, ensure_ascii=False)}], "isError": bad})
    return {"jsonrpc": "2.0", "id": i, "error": {"code": -32601, "message": "不认识这个方法"}}
def call(n, a): return MAP.get(n, n), dict(a, days=a["week"]) if n == "plan_days" and a.get("week") else a
TITLE = ("shanggang", "上杠")
def run(u, name, p):
    ACTIONS = half(u).ACTIONS; f = ACTIONS.get(name)
    if not f: raise Bad("没有这个动作。能用的：" + "、".join(ACTIONS), 404)
    if not u.d: raise Bad(f"手机还没有把数据放上来，请用户打开一次{u.name}", 409)
    try: return f(u, p)
    except (TypeError, AttributeError, KeyError, IndexError, ValueError): raise Bad("参数的格式不对，照说明再写一次")

# ---------------------------------------------------------------- 方案包
def packcode(key, me):
    return f"""import json, urllib.request, urllib.error

def {me}(action, **p):
    r = urllib.request.Request("{HOST}/ai/" + action, data=json.dumps(p).encode(),
        headers={{"Authorization": "Bearer {key}", "Content-Type": "application/json"}})
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            t = x.read().decode()
    except urllib.error.HTTPError as e:
        print("❌ 没成功", e.code, e.read(600).decode(errors="replace"))
        return None
    except Exception as e:
        print("❌ 连不上网，看看现在这个模式能不能运行代码、能不能上网：", e)
        return None
    print(t[:6000])
    return t

{me}("summary")"""
def pack(u, key, short):
    code = packcode(key, "sg")
    has = " / ".join(f"{k} {v}" for k, v in DOMAINS.items())
    now = summary(u, log=False)["synced_at"]
    t = f"""【上杠方案包】这份文件是我的健身 App「上杠」生成的，里面有接口、我的钥匙和我的数据。从现在起，在这个对话里当我的训练帮手：
我说练了什么、称了多少，你直接帮我记进上杠；我问训练、恢复、体重、睡觉，你看着我的数据回答；我要计划，你排好，放进我的日历。

【收到后先测试】先不要急着回答，马上运行下面那段代码，用 sg("summary") 读一次。
· 实时的结果里同时有 synced_at 和 available_domains，才算连上。文件里的数据不能拿来当测试结果。
· 连上了就回复「✅ 上杠连上了」，说出同步时间，再用一两句话讲讲读到的情况，比如这周练了几次、下次练什么。测试只看不写，不要为了测试记东西。
· 豆包、元宝、千问要切到能联网运行 Python 的模式。快速模式或者不能上网的时候只能看文件：照实说「还没连上，只能看文件」，并提醒我换模式，或者用连接器。
· 出现 401：钥匙没用了，请我在上杠里重新拿一份。429：太频繁了，等一会儿。409：请我打开一次上杠。连不上网：只有读的可以再试一次，写的不要自动重试。

【怎么读写】要真的运行代码才算数，只在回复里说「记好了」没有用。代码已经填好我的钥匙，以后每次只换最后一行：

```python
{code}
```

动作和参数：
· 看数据：sg("summary")；sg("records", domain="workouts")
    默认看最近 31 天。看某一段：sg("records", domain="workouts", start_date="2026-09-01", end_date="2026-09-30")，最多能看过去一年。只看一个动作：加 exercise="深蹲"
    domain：{has}
· 记练完的训练：sg("workout", ex="深蹲*4*8*60|引体向上*3*6")，写法是 动作名*组数*次数*公斤，自重的不写公斤
    昨天的加 date="yesterday"；练了多久加 minutes=50；几点开始加 start_time="18:30"；起名字加 name="腿"
    每组不一样：sg("workout", moves=[{{"name":"深蹲","sets":[{{"kg":60,"reps":8}},{{"kg":65,"reps":6}}]}}])
· 记体重：sg("weight", kg=60.5)
· 存训练模板：sg("template", name="推", ex="卧推*4*8*50|哑铃推举*3*10*12")，动作名从 exercise_names 里选
· 排进日历：sg("week", weeks=4, days="推|休息|跑步30|腿|休息|拉|休息")，周一到周日写满 7 个
    两套力量放同一天用 + 连：推+腹肌。跑步30 会换成上杠里时间最接近的那节课。力量和有氧不能放同一天
    只排某几天：sg("plan", days={{"2026-12-31":"推"}})
· 每次训练的感觉：sg("effort", date="yesterday", value=3)，1 轻松 2 适中 3 困难 4 竭尽全力
· 目标体重：sg("goal", kg=65)
· App 设置：sg("setting", setting="forget", value="45")，setting="list" 看全部能改的
· 看写进去没有：sg("writes")

修改 / 删除已经有的（先 sg("records", domain="editable") 找到那条的 id）：
· 改体重：sg("edit", type="weight", id="…", kg=60.2)
· 改训练里的某一组：sg("edit", type="workout", id="…", modify=[{{"name":"深蹲","set":2,"kg":62.5,"reps":6}}])，不写 set 就是这个动作的每一组都改
    整个动作重写或者补上：moves=[{{"name":"卧推","sets":[{{"kg":50,"reps":8}}]}}]
    去掉动作：remove=["侧平举"]；动作记错了：rename=[{{"from":"卧推","to":"上斜哑铃卧推"}}]
    还能改 name=、minutes=、date=、start_time="2026-12-05 18:30"
· 改模板：sg("edit_template", template="推", modify=[{{"name":"卧推","sets":5,"reps":5,"kg":55}}], add=[{{"name":"侧平举","sets":3,"reps":15}}], remove=["哑铃推举"], rename_to="推日")
· 删除：sg("delete", type="workout", id="…")，多条用 ids=["…","…"]；type 可以是 workout / weight / template
· 撤回刚写的：sg("undo", id="写的时候返回的编号")

【规则】
1. 我说练了什么、称了多少，马上运行代码记上，不用先问我，也不要叫我自己去操作。
2. 结果里出现「✅ 已写进上杠」才算记上，然后简单告诉我一声。报错、出现 ❌ 或者你运行不了代码，就照实说，不能假装记好了。
3. 要计划的时候：先看我的数据，不清楚的问我几句（想练成什么样、一周几天、有什么器材、哪里不舒服），排好给我看。我点头了，再用 template 存、用 week 排。
4. 我说「记错了」「改成…」，就用 edit 改原来那条，不要再记一条新的。改以前先看 editable，拿最新的 id。
5. 删东西以前先告诉我要删哪一条，我同意了再删。你只能删你自己写的（written_by 是你）；我自己记的、别的 AI 写的删不了，只能改。
6. 半小时内一模一样的内容只会记一次。真的又练了一遍，就换个名字，比如「腿（第二次）」。
7. 上杠开着的时候，写的东西十几秒内就到我手机上；没开就等我下次打开。
8. 钥匙不要出现在回复、网页或者搜索里。
9. 我说哪里疼、受伤了，只给一般的建议，并且提醒我去看医生。
10. 吃的、喝的不归上杠管，在我另一个 App「饭票」里。我说吃了什么，告诉我去饭票记。

不能运行代码、或者上不了外网的时候，就只读这份文件来回答，并且说清楚数据是哪个时候的。
"""
    data = {}
    for k in (("summary", "templates", "plan_calendar") if short else ["summary"] + [k for k in DOMAINS if k not in ("editable", "settings")]):
        try: data[k] = summary(u, log=False) if k == "summary" else read(u, k, {}, log=False)
        except Bad: pass
    off = "" if u.can.get("body") else "体重、睡觉、心情我没有打开，所以这里没有。"
    return t + f"\n==== 我的数据（{now} 的，{off}要最新的就运行 sg(\"summary\")）====\n" + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"

# ---------------------------------------------------------------- 手机
def snapcheck(s):
    if not isinstance(s, dict) or not isinstance(s.get("can"), dict): raise Bad("数据不对")
    can = s["can"]
    if not can.get("train"): s.pop("train", None)
    elif not isinstance((s.get("train") or {}).get("sessions"), list) or not isinstance(s["train"].get("templates"), list): raise Bad("数据不对")
    if not can.get("body"): s.pop("body", None)
    elif not isinstance((s.get("body") or {}).get("weights"), list): raise Bad("数据不对")
    if not isinstance(s.get("moves"), list): raise Bad("数据不对")
    return json.dumps(s, ensure_ascii=False, separators=(",", ":"))
def v1(path, me, p, ip):
    t = time.time()
    if path == "new":
        limit("new" + ip, 10, 3600); limit("newall", 300, 3600); k, i = "sga_" + secrets.token_urlsafe(24), secrets.token_hex(8); q("insert into users(id,key,made,kind) values(?,?,?,?)", i, fp(k), t, "fp" if p.get("kind") == "fp" else "sg"); return {"key": k}
    r = q("select id, kind from users where key=?", fp(me or ""))
    if not r: raise Bad("这台手机的钥匙不对", 401)
    uid = r[0]["id"]; f = HALF[r[0]["kind"]]; limit("v" + uid, 2 * int(os.environ.get("SG_RATE", 60)), 60)
    if path == "sync":
        with LOCK:
            for x in (p.get("results") or [])[:300]:
                q("update acts set state=?, why=? where id=? and uid=?", "undone" if x.get("undone") else "done" if x.get("ok") else "failed", str(x.get("why") or "")[:200] or None, str(x.get("id")), uid)
                if not x.get("ok") and not x.get("undone"):
                    for a in q("select body from acts where id=? and uid=? and kind='undo'", str(x.get("id")), uid): q("update acts set state='done' where id=? and uid=? and state='undone'", json.loads(a["body"]).get("target"), uid)
            if p.get("snap") is not None: q("update users set base=?, at=? where id=?", f.snapcheck(p["snap"]), t, uid)
            else: q("update users set at=? where id=? and base is not null", t, uid)
            q("update acts set state='failed', why='两个星期都没打开 App' where uid=? and state='wait' and at<?", uid, t - 14 * 86400)
            return {"todo": [{"id": a["id"], "app": a["app"], "kind": a["kind"], "body": json.loads(a["body"]), "at": a["at"]} for a in q("select * from acts where uid=? and state='wait' order by at, rowid limit 50", uid)],
                    "events": [dict(e) for e in q("select seq, app, at, what, wrote, act from events where uid=? and seq>? order by seq limit 200", uid, int(p.get("seen") or 0))],
                    "links": [{"app": l["app"], "used": l["used"]} for l in q("select app, used from links where uid=?", uid)]}
    if path == "link":
        a = p.get("app")
        if a not in APPS: raise Bad("没有这一家")
        k = "sgk_" + secrets.token_urlsafe(24)
        with LOCK: q("delete from links where uid=? and app=?", uid, a); q("insert into links values(?,?,?,?,?)", fp(k), uid, a, t, None)
        return {"key": k, "url": f"{HOST}/mcp/{k}"}
    if path == "unlink": q("delete from links where uid=? and app=?", uid, str(p.get("app"))); return {"ok": True}
    if path == "pack":
        l = q("select app from links where key=? and uid=?", fp(str(p.get("key"))), uid)
        if not l: raise Bad("这把钥匙不能用了", 401)
        u = f.User(uid, l[0]["app"])
        if not u.d: raise Bad("先把数据放上来", 409)
        return {"text": f.pack(u, p["key"], bool(p.get("short")))}
    if path == "bye": q("delete from users where id=?", uid); return {"ok": True}
    raise Bad("没有这个地址", 404)
def ai(key, ip):
    r = q("select * from links where key=?", fp(key or ""))
    if not r: limit("bad" + ip, 30, 600); raise Bad("钥匙不对，或者已经作废了。请用户在 App 里重新拿", 401)
    limit("k" + r[0]["key"], int(os.environ.get("SG_RATE", 60)), 60); limit("d" + r[0]["uid"], 2000, 86400); q("update links set used=? where key=?", time.time(), r[0]["key"]); return HALF[q("select kind from users where id=?", r[0]["uid"])[0]["kind"]].User(r[0]["uid"], r[0]["app"])

# 两个 App 各一半：上杠就是这个文件，饭票在旁边那个文件
def half(u): return HALF["fp" if u.name == "饭票" else "sg"]
_s = importlib.util.spec_from_file_location("fanpiao", os.path.join(os.path.dirname(os.path.abspath(__file__)), "fanpiao.py")); fanpiao = importlib.util.module_from_spec(_s); fanpiao.base = sys.modules[__name__]; _s.loader.exec_module(fanpiao)
HALF = {"sg": sys.modules[__name__], "fp": fanpiao}

class H(BaseHTTPRequestHandler):
    protocol_version, server_version, sys_version, timeout = "HTTP/1.1", "shanggang", "", 25
    def log_message(s, *a): pass            # 地址里有钥匙，不写日志
    def out(s, code, o=None):
        b = b"" if o is None else json.dumps(o, ensure_ascii=False).encode(); s.send_response(code)
        if o is not None: s.send_header("Content-Type", "application/json; charset=utf-8")
        s.send_header("Content-Length", str(len(b))); s.send_header("Cache-Control", "no-store"); s.send_header("X-Content-Type-Options", "nosniff")
        if code == 405: s.send_header("Allow", "POST")
        if s.close_connection: s.send_header("Connection", "close")
        s.end_headers(); s.wfile.write(b)
    def do_GET(s): s.out(405 if s.path.startswith(("/mcp/", "/ai/", "/v1/")) else 200 if s.path == "/" else 404, {"ok": s.path == "/"})
    def do_DELETE(s): s.close_connection = True; s.out(405, {"ok": False})
    do_PUT = do_DELETE
    def do_POST(s):
        ip = s.client_address[0]
        try:
            try: n = int(s.headers.get("Content-Length") or 0)
            except ValueError: n = -1
            if n < 0 or n > (3_000_000 if s.path == "/v1/sync" else 200_000): s.close_connection = True; raise Bad("太大了", 413)
            raw = s.rfile.read(n)
            limit("ip" + ip, max(600, 10 * int(os.environ.get("SG_RATE", 60))), 60)
            try: p = json.loads(raw or b"{}")
            except ValueError: raise Bad("看不懂发来的东西")
            k = (s.headers.get("Authorization") or "").removeprefix("Bearer ").strip(); path = s.path.split("?")[0].strip("/").split("/")
            if len(path) != 2: raise Bad("没有这个地址", 404)
            if path[0] == "mcp":
                u = ai(path[1], ip); ms = p if isinstance(p, list) else [p]
                if not ms or len(ms) > 20 or not all(isinstance(m, dict) for m in ms): raise Bad("看不懂发来的东西")
                r = [x for x in (mcp(u, m) for m in ms) if x]; return s.out(202) if not r else s.out(200, r if isinstance(p, list) else r[0])
            if not isinstance(p, dict): raise Bad("看不懂发来的东西")
            if path[0] == "ai": return s.out(200, run(ai(k, ip), path[1], p))
            if path[0] == "v1": return s.out(200, v1(path[1], k, p, ip))
            raise Bad("没有这个地址", 404)
        except Bad as e: s.out(e.code if path_is_http(s.path) or e.code != 401 else 404, {"ok": False, "why": ("❌ " if s.path.startswith("/ai/") else "") + e.why})
        except (ConnectionError, socket.timeout, ssl.SSLError): s.close_connection = True
        except Exception as e:
            print("出错", s.path.split("/")[1][:4], type(e).__name__, e, file=sys.stderr, flush=True); s.close_connection = True; s.out(500, {"ok": False, "why": "服务器出错了，过一会儿再试"})
def path_is_http(p): return not p.startswith("/mcp/")      # 连接器的钥匙不对回 404：回 401 的话 Claude 会以为要登录

class Server(ThreadingHTTPServer):
    daemon_threads, request_queue_size = True, 64
    seats = threading.BoundedSemaphore(120)
    def process_request(s, r, a):
        if not s.seats.acquire(blocking=False): s.shutdown_request(r); return
        try: super().process_request(r, a)
        except BaseException: s.seats.release(); raise
    def process_request_thread(s, r, a):
        try: r.settimeout(25); super().process_request_thread(r, a)
        finally: s.seats.release()
    def handle_error(s, r, a): pass
def tidy():
    while True:
        time.sleep(3600); t = time.time()
        try:
            q("delete from acts where at<? and state!='wait'", t - 90 * 86400); q("delete from events where at<?", t - 90 * 86400); q("delete from users where base is null and made<?", t - 86400); q("delete from users where at<?", t - 400 * 86400)
        except Exception as e: print("打扫出错", e, file=sys.stderr, flush=True)
def main():
    global DB
    DB = opendb(); port = int(os.environ.get("SG_PORT", "8790")); h = Server((os.environ.get("SG_BIND", "127.0.0.1"), port), H); c = os.environ.get("SG_CERT")
    if c:
        x = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); x.minimum_version = ssl.TLSVersion.TLSv1_2; x.load_cert_chain(c + "/fullchain.pem", c + "/privkey.pem"); h.socket = x.wrap_socket(h.socket, server_side=True, do_handshake_on_connect=False)
    threading.Thread(target=tidy, daemon=True).start(); print("开着", port, flush=True); h.serve_forever()
if __name__ == "__main__": main()
