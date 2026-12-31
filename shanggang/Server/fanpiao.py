"""饭票那一半：看吃喝、记、排饭、管食物、改设置。由 shanggang.py 装进来（base 就是它），两个 App 的钥匙和数据分开。"""
import datetime as dt, json, re
Bad, num, words, show, dayname, q, event, write, span, summary_time = base.Bad, base.num, base.words, base.show, base.dayname, base.q, base.event, base.write, base.span, base.synced      # noqa: F821
APPS, S, N, O = base.APPS, base.S, base.N, base.O                                                                                                                                            # noqa: F821
SLOTS = {"b": "早餐", "l": "午餐", "d": "晚餐", "s": "加餐"}
SAY = {"早餐": "b", "早饭": "b", "早上": "b", "breakfast": "b", "午餐": "l", "午饭": "l", "中饭": "l", "中午": "l", "lunch": "l", "晚餐": "d", "晚饭": "d", "晚上": "d", "dinner": "d", "加餐": "s", "零食": "s", "夜宵": "s", "snack": "s"}
CAN = {"food": "看吃喝", "body": "看身体", "note": "帮我记", "plan": "排饭和食物", "set": "改设置"}
MOOD = {1: "很差", 2: "不太好", 3: "一般", 4: "不错", 5: "很好"}
r1 = lambda v: round(float(v or 0), 1)

class User(base.User):                                                                                                                                                                        # noqa: F821
    name = "饭票"
    # 凌晨 4 点以前还算前一天，和 App 里一样
    @property
    def today(s): return (dt.datetime.utcnow() + dt.timedelta(minutes=s.d.get("tz", 480) - 240)).date()
    @property
    def hour(s): return (dt.datetime.utcnow() + dt.timedelta(minutes=s.d.get("tz", 480))).hour
    def need(s, k):
        if not s.can.get(k): raise Bad((f"用户没有打开「{CAN[k]}」（身高、年龄、体重、心情）" if k == "body" else f"用户在饭票里关掉了「{CAN[k]}」") + "。要用的话，请他在饭票 → 我的 → AI 连接 → 设置里打开", 403)
    @property
    def eat(s): return s.d.get("food") or {}
    def foods(s): return [dict(zip(("id", "name", "unit", "yuan", "kcal", "protein", "fat", "carb", "on", "own"), f)) for f in s.d.get("foods") or []]
    def food(s, v, soft=False):
        t = re.sub(r"\s+", "", str(v or "")); fs = s.foods()
        for f in fs:
            if t and t in (f["id"], f["name"].replace(" ", "")): return f
        hit = [f for f in fs if len(t) > 1 and (t in f["name"] or f["name"] in t)]
        if len(hit) == 1: return hit[0]
        if soft: return None
        near = hit or sorted(fs, key=lambda f: -len(set(f["name"]) & set(t)))[:6]
        raise Bad(f"食物库里没有叫「{t[:20]}」的。像的有：{'、'.join(f['name'] for f in near[:8])}。真的不在里面，就把 kcal、protein 估出来一起写上")
    def slot(s, v, now=False):
        if v in SLOTS: return v
        if str(v or "") in SAY: return SAY[str(v)]
        if not v and now: h = s.hour; return "b" if 4 <= h < 10 else "l" if 10 <= h < 15 else "d" if 17 <= h < 22 else "s"
        raise Bad("meal 只能写：早餐、午餐、晚餐、加餐")
    def day(s, d):
        d = d if isinstance(d, str) else d.isoformat()
        return next((x for x in (s.eat.get("today"), s.eat.get("tomorrow")) if x and x["date"] == d), None)
    def past(s, d, make=False):
        x = next((x for x in s.eat.get("days", []) if x["date"] == d), None)
        if not x and make: x = {"date": d, "kcal": 0, "protein": 0, "yuan": 0, "meals": {}, "water_ml": 0, "caffeine_mg": 0}; s.eat.setdefault("days", []).append(x); s.eat["days"].sort(key=lambda y: y["date"])
        return x
    # 还没送到手机的，先画上去：刚写完马上看也看得到
    def lay(s, aid, k, b, app):
        by = APPS.get(app, app); e = s.d.get("food"); new = {}
        for i, x in enumerate(b.get("news") or []):
            f = [f"new-{aid}-{i}", x["n"], x["u"], x["$"], x["k"], x["p"], x["f"], x["cb"], 1, 1]; new[i] = f
            if x.get("keep"): s.d.setdefault("foods", []).append(f)
        if k == "food" and b.get("id"):
            for f in s.d.get("foods") or []:
                if f[0] == b["id"]:
                    for a, i in (("n", 1), ("$", 3), ("k", 4), ("p", 5), ("f", 6), ("cb", 7)):
                        if a in (b.get("patch") or {}): f[i] = b["patch"][a]
                    if "on" in (b.get("patch") or {}): f[8] = 1 if b["patch"]["on"] else 0
            if b.get("del"): s.d["foods"] = [f for f in s.d["foods"] if f[0] != b["id"]]
        if k == "setting":
            for x in s.d.get("settings") or []:
                if x["k"] == b["key"]: x["v"] = b["value"]
        if k in ("weight", "mood") and s.d.get("body"):
            key = "weights" if k == "weight" else "mood"; o = {"date": b["date"], "by": by, **({"kg": b["kg"]} if k == "weight" else {"value": b["v"], "tags": b.get("tags", [])})}
            s.d["body"][key] = sorted([x for x in s.d["body"].get(key, []) if x["date"] != b["date"]] + [o], key=lambda x: x["date"])
        if not e: return
        if k == "say": t = e.setdefault("taste", {}); t["says"] = [x for x in t.get("says", []) if x not in (b.get("del") or [])] + list(b.get("add") or [])
        if k == "stock":
            x = next((x for x in e.get("stock", []) if x["id"] == b["id"]), None)
            if not x: f = s.food(b["id"]); x = {"id": f["id"], "name": f["name"], "left": 0, "unit": f["unit"]}; e.setdefault("stock", []).append(x)
            x["left"] = r1(b["set"] if b.get("set") is not None else x["left"] + (b.get("add") or 0))
            if "exp" in b: x["expires"] = b["exp"]
        now = b.get("date") == (e.get("today") or {}).get("date")
        if k == "water":
            if now: e["drink"]["water_ml"] = b["ml"] if b.get("total") else e["drink"]["water_ml"] + b["ml"]
            x = s.past(b["date"], True); x["water_ml"] = b["ml"] if b.get("total") else x["water_ml"] + b["ml"]
        if k == "caf":
            mg = 0 if b.get("clear") else b["mg"]
            if now: e["drink"]["caffeine_mg"] = mg and e["drink"]["caffeine_mg"] + mg
            x = s.past(b["date"], True); x["caffeine_mg"] = mg and x["caffeine_mg"] + mg
        if k in ("supp", "habit") and now:
            n = dict((x[0], x[1]) for x in s.d.get("supps" if k == "supp" else "habits") or []).get(b["id"])
            for x in e["supplements" if k == "supp" else "habits"]:
                if x["name"] == n: x["done"] = b.get("on") is not False
        if k in ("replan", "nodish", "flag"):
            y = s.day(b["date"])
            if y: y["waiting"] = "有一样改动要等手机打开才算得出来，这一天的菜可能会变"
        if k not in ("meal", "skip", "day"): return
        lib = {f["id"]: f for f in s.foods()}; y = s.day(b["date"])
        def line(x, eaten):
            f = lib.get(x.get("id")) or (dict(zip(("id", "name", "unit", "yuan", "kcal", "protein"), new[x["new"]][:6])) if x.get("new") is not None else {"id": x.get("id"), "name": "?", "unit": "", "yuan": 0, "kcal": 0, "protein": 0})
            return {"id": f["id"], "name": f["name"], "qty": x["qty"], "unit": f["unit"], "kcal": round(f["kcal"] * x["qty"]), "protein": r1(f["protein"] * x["qty"]), "yuan": r1(f["yuan"] * x["qty"]), "eaten": eaten}
        if y:
            y["waiting"] = "有改动还没送到手机"; ms = {m["slot"]: m for m in y["meals"]}
            for sl in SLOTS:
                if sl not in ms: ms[sl] = {"meal": SLOTS[sl], "slot": sl, "items": []}; y["meals"].append(ms[sl])
            if k == "day":
                for sl, its in b["meals"].items(): m = ms[sl]; m["items"] = [i for i in m["items"] if i["eaten"]] + [line(x, False) for x in its]; m["title"] = (b.get("titles") or {}).get(sl)
                y["planned_by"] = "AI"; y["tip"] = b.get("tip")
            else:
                m = ms[b["slot"]]
                if k == "skip": m["items"] = [i for i in m["items"] if i["eaten"]]; m["skipped"] = True
                if b.get("plan"):
                    for i in m["items"]: i["eaten"] = True
                if b.get("instead"): m["items"] = [i for i in m["items"] if i["eaten"]]
                m["items"] = [i for i in m["items"] if i["id"] not in (b.get("drop") or [])]
                for c in b.get("set") or []:
                    for i in m["items"]:
                        if i["id"] == c["id"]:
                            if c.get("qty"): g = c["qty"] / (i["qty"] or 1); i.update(qty=c["qty"], kcal=round(i["kcal"] * g), protein=r1(i["protein"] * g), yuan=r1(i["yuan"] * g))
                            if c.get("done") is not None: i["eaten"] = c["done"]
                m["items"] += [line(x, bool(x.get("done"))) for x in b.get("add") or []]
            al = [i for m in y["meals"] for i in m["items"]]
            for n, xs in (("eaten", [i for i in al if i["eaten"]]), ("planned", al)): y[n] = {"kcal": sum(i["kcal"] for i in xs), "protein": r1(sum(i["protein"] for i in xs)), "yuan": r1(sum(i["yuan"] for i in xs))}
            return
        # 更早的日子只有吃过的
        if k == "meal":
            z = s.past(b["date"], True); its = z["meals"].setdefault(SLOTS[b["slot"]], [])
            for i in b.get("drop") or []:
                for t in [t for t in its if t[0] == i]: its.remove(t); f = lib.get(i) or {}; z["kcal"] -= round(f.get("kcal", 0) * t[2]); z["protein"] = r1(z["protein"] - f.get("protein", 0) * t[2])
            for x in b.get("add") or []:
                if x.get("done"): l = line(x, True); its.append([l["id"], l["name"], l["qty"]]); z["kcal"] += l["kcal"]; z["protein"] = r1(z["protein"] + l["protein"]); z["yuan"] = r1(z["yuan"] + l["yuan"])

# ---------------------------------------------------------------- 读
DOMAINS = {"day": "某一天每一顿吃什么（今天、明天、以前）", "history": "最近每天吃了多少", "trends": "每周平均和变化", "money": "饭钱", "stock": "柜子里有什么", "foods": "食物库", "taste": "口味", "drinks": "喝水和咖啡因", "supplements": "补剂和打卡", "weight": "体重", "mood": "心情", "profile": "身高年龄性别", "settings": "全部能改的设置"}
BODY = ("weight", "mood", "profile"); FREE = ("foods", "settings")
def read(u, dom, p, log=True):
    if dom not in DOMAINS: raise Bad("domain 只能是：" + "、".join(DOMAINS))
    if dom in BODY: u.need("body")
    elif dom == "settings": u.need("set")
    elif dom != "foods": u.need("food")
    if log: event(u, "看了" + DOMAINS[dom].split("（")[0])
    e, bo = u.eat, u.body
    if dom == "day":
        d = u.date(p.get("date"), 366, 1).isoformat(); y = u.day(d)
        if y: return y
        x = u.past(d)
        return x and dict(x, meals={k: [f"{i[1]}×{show(i[2])}" for i in v] for k, v in x["meals"].items()}) or {"date": d, "note": "这一天没有记录" if d < u.today.isoformat() else "这一天还没排，手机打开饭票以后会排好"}
    if dom == "history": a, b = span(u, p); r = [dict(x, meals={k: [f"{i[1]}×{show(i[2])}" for i in v] for k, v in x["meals"].items()}) for x in e["days"] if a <= x["date"] <= b]; return {"range": [a, b], "days": r, "note": "只有记过的才有，没记的那几顿不在里面。最多有最近 60 天"}
    if dom == "trends":
        mon = u.today - dt.timedelta(u.today.weekday()); w = []
        for k in range(7, -1, -1):
            a = mon - dt.timedelta(7 * k); xs = [x for x in e["days"] if a.isoformat() <= x["date"] <= (a + dt.timedelta(6)).isoformat() and x["date"] < u.today.isoformat() and x["kcal"]]; n = len(xs)
            if n: w.append({"week_from": a.isoformat(), "days_logged": n, "avg_kcal": round(sum(x["kcal"] for x in xs) / n), "avg_protein": r1(sum(x["protein"] for x in xs) / n), "avg_yuan": r1(sum(x["yuan"] for x in xs) / n), "protein_enough_days": len([x for x in xs if x.get("protein_goal") and x["protein"] >= x["protein_goal"] * 0.93])})
        return {"weeks_old_to_new": w, "note": "今天还没过完，不算在里面"}
    if dom == "money": return e["money"]
    if dom == "stock": return {"stock": e["stock"], "note": "days 是按平时的吃法大概还能吃几天"}
    if dom == "taste": return e["taste"]
    if dom == "drinks": a, b = span(u, p, 14); return {"today": e["drink"], "days": [{"date": x["date"], "water_ml": x["water_ml"], "caffeine_mg": x["caffeine_mg"]} for x in e["days"] if a <= x["date"] <= b]}
    if dom == "supplements": return {"supplements": e["supplements"], "habits": e["habits"]}
    if dom == "weight": a, b = span(u, p, 90); return {"range": [a, b], "weights": [x for x in bo["weights"] if a <= x["date"] <= b], "unit": "公斤"}
    if dom == "mood": a, b = span(u, p); return {"range": [a, b], "mood": [dict(x, words=MOOD.get(x["value"])) for x in bo.get("mood", []) if a <= x["date"] <= b]}
    if dom == "profile": return bo.get("profile") or {}
    if dom == "settings": return {"settings": [setshow(x) for x in u.d.get("settings") or []]}
    fs = u.foods(); w = str(p.get("search") or "").strip()
    if w: fs = [f for f in fs if w in f["name"]]
    return {"foods": [f"{f['name']}｜{f['unit']}｜{show(f['kcal'])}千卡｜蛋白{show(f['protein'])}｜{show(f['yuan'])}元" + ("" if f["on"] else "｜关着") for f in fs], "note": "每一行是一份的数。关着的饭票自己不会排，你可以用"}
def setshow(x):
    o = {"key": x["k"], "what": x["n"], "now": x["v"]}
    if x["t"] == "enum": o["choices"] = x["o"]
    if x["t"] == "num": o["range"] = [x["min"], x["max"]]
    if x["t"] == "bool": o["choices"] = ["on", "off"]
    if x["t"] == "time": o["write"] = "07:30 这样"
    if x["t"] == "list": o["write"] = "一串名字，写全，没写的会被去掉"
    return o
def summary(u, p=None, log=True):
    o = {"synced_at": summary_time(u), "today": dayname(u.today), "allowed": {n: bool(u.can.get(k)) for k, n in CAN.items()}}
    o["available_domains"] = [k for k in DOMAINS if (u.can.get("body") if k in BODY else u.can.get("set") if k == "settings" else k == "foods" or u.can.get("food"))]
    if u.can.get("food"):
        e = u.eat; t = u.day(u.today)
        if t:
            g, a = t["goal"], t["eaten"]; o["today_goal"] = g; o["eaten"] = a; o["left_today"] = {"kcal": max(0, round(g["kcal"] - a["kcal"])), "protein": max(0, r1(g["protein"] - a["protein"]))}
            o["meals"] = [{"meal": m["meal"], **({"skipped": True} if m.get("skipped") else {}), "items": [f"{i['name']}×{show(i['qty'])}" + ("（吃了）" if i["eaten"] else "") for i in m["items"]]} for m in t["meals"]]
            if t.get("waiting"): o["waiting"] = t["waiting"]
            o.update(drink=e["drink"], money=e["money"])
        else: o["note"] = "今天还没打开过饭票，今天的安排要等手机打开才有。下面 last_days 是前几天的"
        o.update(last_days=[{k: x[k] for k in ("date", "kcal", "protein", "yuan")} for x in e["days"][-4:]], stock_low=[f"{x['name']} 还剩 {show(x['left'])} {x['unit']}" for x in e["stock"] if (x.get("days") or 99) <= 3], taste=e["taste"])
    if u.can.get("body"): o["latest_weight"] = (u.body["weights"] or [None])[-1]
    if log: event(u, "看了今天吃得怎么样")
    return o

# ---------------------------------------------------------------- 写
def when(d, u): return "今天" if d == u.today else "明天" if d == u.today + dt.timedelta(1) else "昨天" if d == u.today - dt.timedelta(1) else f"{d.month}月{d.day}日"
def amount(f, x):
    if x.get("grams") is not None:
        m = re.search(r"(\d+(?:\.\d+)?)\s*(?:g|克|ml|毫升)", f["unit"])
        if not m: raise Bad(f"{f['name']}是按「{f['unit']}」算的，写 qty 几{f['unit']}")
        return round(num(x["grams"], 1, 3000, "克数") / float(m[1]), 2) or 0.1
    return num(x.get("qty", x.get("amount", 1)), 0.1, 30, f"{f['name']}的份数")
def fresh(x, keep=False):
    """食物库里没有的：要有热量和蛋白"""
    n = words(x.get("name"), 24, "食物名字")
    if x.get("kcal") is None: raise Bad(f"食物库里没有「{n}」。把 kcal（千卡）和 protein（克）估出来一起写，或者换成库里有的名字")
    k, p = num(x["kcal"], 0, 4000, f"{n}的热量"), num(x.get("protein") or 0, 0, 300, f"{n}的蛋白"); f, c = x.get("fat"), x.get("carb", x.get("carbs")); left = max(0, k - p * 4)
    if p * 4 > k * 1.15 + 5: raise Bad(f"{n}的蛋白和热量对不上：1 克蛋白就有 4 千卡")
    f = num(f, 0, 300, f"{n}的脂肪") if f is not None else round(left * 0.4 / 9, 1); c = num(c, 0, 600, f"{n}的碳水") if c is not None else round(max(0, left - f * 9) / 4, 1)
    return {"n": n, "u": words(x.get("unit") or "份", 10, "单位"), "k": k, "p": p, "f": f, "cb": c, "$": num(x.get("yuan", x.get("price")) or 0, 0, 2000, f"{n}的价钱"), "na": num(x.get("sodium") or 0, 0, 10000, "钠", True), "fb": num(x.get("fiber") or 0, 0, 100, "膳食纤维"), **({"keep": True, "out": bool(x.get("canteen")), "r": "drink" if x.get("drink") else "meal"} if keep else {})}
def picks(u, v, done):
    """[{name, qty/grams, 或者 kcal protein…}]，也认「米饭*1.5|鸡蛋*2」这样的一行"""
    if isinstance(v, str):
        o = []
        for t in re.split(r"[|\n]", v):
            if t.strip():
                a = [z.strip() for z in re.split(r"[*×]", t)]; m = re.fullmatch(r"([\d.]+)\s*(g|克|ml|毫升)?.*", a[1]) if len(a) > 1 else None
                if len(a) > 1 and not m: raise Bad(f"这一条看不懂：{t.strip()[:30]}。写成 名字*份数 或 名字*150g")
                o.append({"name": a[0], **({("grams" if m[2] else "qty"): float(m[1])} if m else {})})
        v = o
    if not isinstance(v, list) or not v: raise Bad("没写吃了什么")
    if len(v) > 12: raise Bad("一顿最多 12 样")
    add, news, used = [], [], []
    for x in v:
        if isinstance(x, str): x = {"name": x}
        f = u.food(x.get("name") or x.get("id"), soft=x.get("kcal") is not None) if x.get("kcal") is None or x.get("id") else next((f for f in u.foods() if f["name"] == str(x.get("name")).strip()), None)
        if f and str(f["id"]).startswith("new-"): f = None if x.get("kcal") is not None else (_ for _ in ()).throw(Bad(f"「{f['name']}」刚加进去，还没送到手机。等用户打开饭票以后再用，或者先写上 kcal 和 protein"))
        if f and x.get("kcal") is not None and abs(float(x["kcal"]) - f["kcal"]) > f["kcal"] * 0.03: used.append(f["name"])
        if f: add.append({"id": f["id"], "qty": amount(f, x), "done": done, "_": f["name"], "_k": f["kcal"], "_p": f["protein"], "_y": f["yuan"]})
        else: n = fresh(x); add.append({"new": len(news), "qty": num(x.get("qty", 1), 0.1, 30, "份数"), "done": done, "_": n["n"], "_k": n["k"], "_p": n["p"], "_y": n["$"]}); news.append(n)
    names = [a["_"] for a in add]
    if len(set(names)) < len(names): raise Bad("有一样写了两遍，合在一起写份数")
    t = {"kcal": round(sum(a["_k"] * a["qty"] for a in add)), "protein": r1(sum(a["_p"] * a["qty"] for a in add)), "yuan": r1(sum(a["_y"] * a["qty"] for a in add))}
    if used: t["note"] = f"食物库里本来就有{'、'.join(used)}，热量用的是库里的数。要用你写的，换个名字再写"
    return [{k: v for k, v in a.items() if k[0] != "_"} for a in add], news, names, t
def brief(n): return "、".join(n[:4]) + (f"等 {len(n)} 样" if len(n) > 4 else "")
def after(u, r):
    """写完顺手告诉它今天还差多少"""
    t = u.day(u.today)
    if t and u.can.get("food"): r["left_today"] = {"kcal": max(0, round(t["goal"]["kcal"] - t["eaten"]["kcal"])), "protein": max(0, r1(t["goal"]["protein"] - t["eaten"]["protein"]))}
    return r
def a_eat(u, p):
    u.need("note"); d = u.date(p.get("date")); s = u.slot(p.get("meal"), True); y = u.day(d); m = next((m for m in (y or {}).get("meals", []) if m["slot"] == s), None)
    b = {"date": d.isoformat(), "slot": s}
    if p.get("cost") is not None: b["cost"] = num(p["cost"], 0, 2000, "花的钱")
    if p.get("as_planned"):
        if y and not (m and [i for i in m["items"] if not i["eaten"]]): raise Bad(f"{when(d, u)}的{SLOTS[s]}没有还没吃的安排")
        b["plan"] = True; return after(u, write(u, "meal", b, f"记了{when(d, u)}{SLOTS[s]}：照计划吃的"))
    add, news, names, t = picks(u, p.get("foods") or p.get("ex"), True); b.update(add=add, news=news)
    # 这一顿原来排的菜：正餐还没吃过就换掉，已经吃了一些就是又加了几样
    b["instead"] = bool(p["instead"]) if p.get("instead") is not None else s != "s" and not (m and any(i["eaten"] for i in m["items"]))
    r = write(u, "meal", b, f"记了{when(d, u)}{SLOTS[s]}：{brief(names)}", twice=bool(p.get("again"))); r["this_meal"] = t; return after(u, r)
def a_edit(u, p):
    d = u.date(p.get("date"), 366, 7); s = u.slot(p.get("meal")); y = u.day(d); past = u.past(d.isoformat()) if not y else None; b = {"date": d.isoformat(), "slot": s}
    its = [(i["id"], i["name"]) for m in y["meals"] if m["slot"] == s for i in m["items"]] if y else [(i[0], i[1]) for i in (past or {"meals": {}})["meals"].get(SLOTS[s], [])]
    def inside(n):
        x = next((x for x in its if n in x), None) or next((x for x in its if len(str(n)) > 1 and (str(n) in x[1] or x[1] in str(n))), None)
        if not x: raise Bad(f"{when(d, u)}的{SLOTS[s]}里没有「{str(n)[:20]}」" + (f"，有：{'、'.join(x[1] for x in its)}" if its else "，这一顿是空的"))
        if x[0].startswith("new-"): raise Bad("这一样还没送到手机，先用 undo 撤回再重新写")
        return x
    eat = p.get("change") or []; u.need("note" if any(c.get("eaten") is not None for c in eat) or d < u.today else "plan"); say = []
    if p.get("remove"): x = [inside(n) for n in p["remove"]]; b["drop"] = [i[0] for i in x]; say.append("去掉" + brief([i[1] for i in x]))
    if eat:
        b["set"] = []
        for c in eat:
            x = inside(c.get("name")); f = u.food(x[0], True) or {"name": x[1], "unit": "份"}; o = {"id": x[0]}
            if c.get("qty") is not None or c.get("grams") is not None: o["qty"] = amount(f, c)
            if c.get("eaten") is not None: o["done"] = bool(c["eaten"])
            if len(o) < 2: raise Bad("change 里写 qty 或者 eaten")
            b["set"].append(o)
        say.append("改了" + brief([inside(c["name"])[1] for c in eat]))
    if p.get("add"): done = d < u.today or bool(p.get("eaten")); b["add"], b["news"], n, _ = picks(u, p["add"], done); say.append("加上" + brief(n))
    if p.get("cost") is not None: b["cost"] = num(p["cost"], 0, 2000, "花的钱"); say.append(f"实际花了 {show(b['cost'])} 元")
    if not say: raise Bad("没写要改什么：remove、change、add、cost 至少一样")
    return after(u, write(u, "meal", b, f"改了{when(d, u)}{SLOTS[s]}：" + "，".join(say)))
def a_skip(u, p): u.need("note"); d = u.date(p.get("date"), 30, 1); s = u.slot(p.get("meal")); return write(u, "skip", {"date": d.isoformat(), "slot": s}, f"记了{when(d, u)}{SLOTS[s]}没吃")
def goal(u): return ((u.eat.get("today") or {}).get("goal")) or {}
def a_day(u, p):
    """AI 自己排的一整天"""
    u.need("plan"); d = u.date(p.get("date"), 0, 7); v = p.get("meals")
    if not isinstance(v, dict) or not v: raise Bad("meals 写成 {\"早餐\":[…],\"午餐\":[…],\"晚餐\":[…]}")
    ms, news, titles, tot = {}, [], {}, [0, 0, 0]
    for k, x in v.items():
        s = u.slot(k); its = x.get("items") if isinstance(x, dict) else x; add, nw, _, t = picks(u, its, False)
        for a in add:
            if "new" in a: a["new"] += len(news)
            a.pop("done")
        news += nw; ms[s] = add; tot = [tot[0] + t["kcal"], tot[1] + t["protein"], tot[2] + t["yuan"]]
        if isinstance(x, dict) and x.get("title"): titles[s] = words(x["title"], 16, "菜名")
    g = goal(u); full = all(s in ms for s in "bld")
    if full and g and not p.get("anyway"):
        lo = max(1000, g["kcal"] * 0.75)
        if tot[0] < lo: raise Bad(f"这一天只有 {tot[0]} 千卡，用户的目标是 {round(g['kcal'])}，太少了。加一点再写")
        if tot[0] > g["kcal"] * 1.35: raise Bad(f"这一天有 {tot[0]} 千卡，用户的目标是 {round(g['kcal'])}，太多了。减一点再写")
    r = write(u, "day", {"date": d.isoformat(), "meals": ms, "news": news, "titles": titles, "tip": str(p.get("tip") or "")[:80]}, f"排了{when(d, u)}的饭"); r["total"] = {"kcal": tot[0], "protein": r1(tot[1]), "yuan": r1(tot[2])}; r["goal"] = {k: g[k] for k in ("kcal", "protein") if k in g} or None; return r
HOW = {"save": "省钱的", "even": "平均的", "treat": "吃好点的"}
def a_replan(u, p):
    u.need("plan"); d = u.date(p.get("date"), 0, 7); h = p.get("how") or ""
    if h and h not in HOW: raise Bad("how 只能写：" + "、".join(f"{k}（{v}）" for k, v in HOW.items()))
    return write(u, "replan", {"date": d.isoformat(), "how": h}, f"让饭票重新排{when(d, u)}" + (f"，要{HOW[h]}" if h else ""), twice=True)
def a_nodish(u, p):
    u.need("plan"); d = u.date(p.get("date"), 0, 1); s = u.slot(p.get("meal"), True); y = u.day(d)
    if not y: raise Bad("这一天还没排")
    n = str(p.get("food") or ""); i = next((i for m in y["meals"] if m["slot"] == s for i in m["items"] if not i["eaten"] and n and (n in i["name"] or i["name"] in n)), None)
    if not i: raise Bad(f"{when(d, u)}的{SLOTS[s]}里没有还没吃的「{n[:20]}」")
    return write(u, "nodish", {"date": d.isoformat(), "slot": s, "id": i["id"]}, f"{when(d, u)}{SLOTS[s]}没有{i['name']}，换一样")
FLAG = {"train": {"练力量": "lift", "跑步": "run", "不练": "", "lift": "lift", "run": "run", "no": ""}, "early": None, "sick": None, "brunch": None, "feast": {"午餐": "l", "晚餐": "d", "没有": "", "l": "l", "d": "d", "no": ""}}
def yes(v, what):
    z = str(v).lower()
    if z not in ("true", "false", "1", "0", "on", "off", "开", "关", "是", "不是"): raise Bad(f"{what}写 on 或 off")
    return z in ("true", "1", "on", "开", "是")
def a_flag(u, p):
    u.need("plan"); d = u.date(p.get("date"), 0, 7); k = p.get("what"); v = p.get("value", True)
    if k not in FLAG: raise Bad("what 只能写：train（练力量/跑步/不练）、early（要赶早八）、sick（不舒服）、brunch（早午饭合一顿）、feast（饭局：午餐/晚餐/没有）")
    if FLAG[k] is None: v = yes(v, k)
    elif str(v) not in FLAG[k]: raise Bad(f"{k} 写：" + "、".join(x for x in FLAG[k] if len(x) > 1))
    else: v = FLAG[k][str(v)]
    n = {"train": {"lift": "要练力量", "run": "要跑步", "": "不练"}.get(v, ""), "early": "要赶早八" if v else "不赶早八", "sick": "不舒服" if v else "好了", "brunch": "早午饭合一顿" if v else "早饭午饭分开吃", "feast": f"{SLOTS.get(v, '')}有饭局" if v else "没有饭局"}[k]
    return write(u, "flag", {"date": d.isoformat(), "key": k, "value": v}, f"告诉饭票{when(d, u)}{n}")
def a_water(u, p):
    u.need("note"); d = u.date(p.get("date")); cup = u.d.get("cup") or 250; ml = num(p["ml"], 0, 6000, "毫升", True) if p.get("ml") is not None else round(num(p.get("cups", 1), 0.5, 20, "杯数") * cup); t = bool(p.get("total"))
    if not t and not 10 <= ml <= 3000: raise Bad("一次喝的要在 10 到 3000 毫升之间")
    return write(u, "water", {"date": d.isoformat(), "ml": ml, "time": clock(p.get("time")), **({"total": True} if t else {})}, f"记了{when(d, u)}" + (f"一共喝水 {ml} 毫升" if t else f"喝水 {ml} 毫升"), twice=not t)
def clock(v):
    if not v: return ""
    m = re.search(r"([01]?\d|2[0-3]):([0-5]\d)$", str(v).strip())
    if not m: raise Bad("time 写成 15:20 这样")
    return f"{int(m[1]):02d}:{m[2]}"
def a_caffeine(u, p):
    u.need("note"); d = u.date(p.get("date")); n = words(p.get("name") or "咖啡", 16, "名字"); mg = num(p.get("mg"), 1, 1000, "咖啡因毫克", True) if p.get("mg") is not None else 0
    if not mg: raise Bad("写上咖啡因有多少毫克。中杯美式大约 150，拿铁 75，速溶一包 60，红牛一罐 50，奶茶 100，可乐一罐 35")
    return write(u, "caf", {"date": d.isoformat(), "mg": mg, "name": n, "time": clock(p.get("time"))}, f"记了{when(d, u)}{n}（咖啡因 {mg} 毫克）", twice=bool(p.get("again")))
def tick(u, p, k):
    u.need("note"); d = u.date(p.get("date")); xs = u.d.get("supps" if k == "supp" else "habits") or []; n = str(p.get("name") or ""); x = next((x for x in xs if n in (x[0], x[1])), None) or next((x for x in xs if len(n) > 1 and (n in x[1] or x[1] in n)), None); t = "补剂" if k == "supp" else "打卡"
    if not x: raise Bad(f"{t}清单里没有「{n[:12]}」，有：{'、'.join(x[1] for x in xs)}。要加就用 setting 改 {'supps' if k == 'supp' else 'habits'}")
    if k == "habit" and len(x) > 2 and x[2]: raise Bad(f"「{x[1]}」是饭票自动打勾的，不用记")
    on = yes(p.get("done", True), "done"); b = {"date": d.isoformat(), "id": x[0], "on": on}
    if x[0] == "whey": b["qty"] = num(p.get("qty", 1), 1, 6, "几勺", True)
    return write(u, k, b, f"{'记了' if on else '取消了'}{when(d, u)}{'打卡：' if k == 'habit' else ''}{x[1]}" + (f" {b['qty']} 勺" if "qty" in b else ""), twice=x[0] == "whey" and bool(p.get("again")))
def a_weight(u, p): u.need("note"); d = u.date(p.get("date")); kg = round(num(p.get("kg"), 25, 250, "体重"), 1); return write(u, "weight", {"date": d.isoformat(), "kg": kg}, f"记了{when(d, u)}体重 {show(kg)} 公斤")
def a_mood(u, p):
    u.need("note"); d = u.date(p.get("date")); v = num(p.get("value"), 1, 5, "心情（1 很差到 5 很好）", True); return write(u, "mood", {"date": d.isoformat(), "v": v, "tags": [str(t)[:8] for t in (p.get("tags") or [])[:6]]}, f"记了{when(d, u)}的心情：{MOOD[v]}")
def a_taste(u, p):
    u.need("plan"); f = lambda k: [str(x).strip()[:60] for x in ([p[k]] if isinstance(p.get(k), str) else p.get(k) or []) if str(x).strip()][:10]; a, d, g = f("add"), f("remove"), f("forget")
    if not a and not d and not g: raise Bad("写 add（加一条口味，比如「不吃香菜」）、remove（去掉哪一条），或者 forget（让饭票忘掉对某样菜的好恶）")
    has = (u.eat.get("taste") or {}).get("says", [])
    for x in d:
        if u.can.get("food") and x not in has: raise Bad(f"口味里没有「{x}」，有：{'、'.join(has) or '还没写'}")
    return write(u, "say", {"add": a, "del": d, "forget": [u.food(x)["id"] for x in g]}, "，".join(([f"记住口味：{'、'.join(a)}"] if a else []) + ([f"去掉口味：{'、'.join(d)}"] if d else []) + ([f"忘掉对{'、'.join(g)}的好恶"] if g else [])))
def a_food(u, p):
    u.need("plan")
    if p.get("new"): p = dict(p, **p["new"], name=p["new"].get("name"))
    f = next((f for f in u.foods() if str(p.get("name") or "").strip() in (f["name"], f["id"])), None); ed = {k: p[k] for k in ("yuan", "kcal", "protein", "fat", "carb", "on", "rename_to") if p.get(k) is not None}
    if f and f["id"].startswith("new-"): raise Bad("这一样还没送到手机，先等一等，或者用 undo 撤回重写")
    if p.get("delete"):
        f = f or u.food(p.get("name"))
        if not f["own"]: raise Bad(f"「{f['name']}」是饭票自带的，不能删，可以 on=off 关掉")
        return write(u, "food", {"id": f["id"], "del": True}, f"删掉食物：{f['name']}")
    if f or (ed and p.get("kcal") is None):
        f = f or u.food(p.get("name"))
        if not ed: raise Bad(f"「{f['name']}」已经在食物库里了。要改就写 yuan、kcal、protein、on")
        c = {}; say = []
        for a, b, hi, n in (("yuan", "$", 2000, "价钱"), ("kcal", "k", 4000, "热量"), ("protein", "p", 300, "蛋白"), ("fat", "f", 300, "脂肪"), ("carb", "cb", 600, "碳水")):
            if a in ed: c[b] = num(ed[a], 0, hi, n); say.append(f"{n}改成 {show(c[b])}")
        if "on" in ed: c["on"] = yes(ed["on"], "on"); say.append("打开" if c["on"] else "关掉")
        if "rename_to" in ed:
            if not f["own"]: raise Bad("自带的食物不能改名字")
            c["n"] = words(ed["rename_to"], 24, "名字"); say.append(f"改名叫{c['n']}")
        return write(u, "food", {"id": f["id"], "patch": c}, f"改了食物 {f['name']}：" + "，".join(say))
    n = fresh(p, True); return write(u, "food", {"news": [n]}, f"食物库加了：{n['n']}（{n['u']} {show(n['k'])} 千卡，蛋白 {show(n['p'])} 克）")
def a_stock(u, p):
    u.need("plan"); f = u.food(p.get("name")); b = {"id": f["id"]}; say = []
    if f["id"].startswith("new-"): raise Bad("这一样刚加进食物库，等手机收到以后再进货")
    if p.get("set") is not None: b["set"] = num(p["set"], 0, 999, "还剩几份"); say.append(f"改成还剩 {show(b['set'])} {f['unit']}" if b["set"] else "吃完了")
    elif p.get("add") is not None:
        b["add"] = num(p["add"], 0.1, 999, "买了几份"); say.append(f"进了 {show(b['add'])} {f['unit']}")
        if p.get("yuan") is not None: b["total"] = num(p["yuan"], 0, 5000, "一共花了多少"); say.append(f"花了 {show(b['total'])} 元")
    if p.get("expires") is not None: b["exp"] = u.date(p["expires"], 30, 1500).isoformat() if p["expires"] else ""; say.append(f"{b['exp']} 到期" if b["exp"] else "去掉保质期")
    if not say: raise Bad("写 add（买了几份）、set（还剩几份）或者 expires（哪天到期）")
    return write(u, "stock", b, f"柜子里的{f['name']}：" + "，".join(say))
def value(x, v):
    """按手机给的清单核对；手机那边还会再核对一遍"""
    n = x["n"].split("（")[0]
    if x["t"] == "bool": return yes(v, n)
    if x["t"] == "num": v = num(v, x["min"], x["max"], n); return v
    if x["t"] == "time":
        m = re.fullmatch(r"([01]?\d|2[0-3])[:：]([0-5]\d)", str(v).strip())
        if not m: raise Bad(f"{n}写成 07:30 这样")
        h = int(m[1]) + int(m[2]) / 60
        if x.get("max") is not None and not x["min"] <= h <= x["max"]: raise Bad(f"{n}要在 {show(x['min'])} 点到 {show(x['max'])} 点之间")
        return f"{int(m[1]):02d}:{m[2]}"
    if x["t"] == "list":
        v = [t.strip() for t in re.split(r"[、,，|]", v)] if isinstance(v, str) else v
        if not isinstance(v, list): raise Bad(f"{n}写成一串名字")
        return [str(t).strip()[:12] for t in v if str(t).strip()][:20]
    v = str(v).strip()
    if v in x["o"]: return v
    h = [k for k, t in x["o"].items() if v and (t == v or t.split("：")[0] == v)]
    if h: return h[0]
    raise Bad(f"{n}只能选：" + "、".join(f"{k}（{t}）" for k, t in x["o"].items()))
def a_setting(u, p):
    k = p.get("setting") or p.get("key")
    if k in (None, "", "list"): return read(u, "settings", p)
    u.need("set"); xs = u.d.get("settings") or []; x = next((x for x in xs if x["k"] == k or x["n"].split("（")[0] == k), None)
    if not x: raise Bad("没有这一项。能改的：" + "、".join(f"{x['k']}（{x['n'].split('（')[0]}）" for x in xs))
    v = value(x, p.get("value")); t = "打开" if v is True else "关掉" if v is False else "、".join(v) if isinstance(v, list) else x["o"][v].split("：")[0] if x["t"] == "enum" else v if isinstance(v, str) else show(v)
    if v == x["v"]: return {"ok": True, "said": f"「{x['n'].split('（')[0]}」本来就是 {t}，不用改"}
    r = write(u, "setting", {"key": x["k"], "value": v}, f"「{x['n'].split('（')[0]}」" + (t + "了" if x["t"] == "bool" else f"改成 {t}"), twice=True)
    if x["k"] == "remind" and v: r["note"] = "手机可能会问要不要允许通知，要用户自己点允许"
    return r
ACTIONS = {"summary": summary, "records": lambda u, p: read(u, p.get("domain", "day"), p), "eat": a_eat, "edit_meal": a_edit, "skip": a_skip, "plan_day": a_day, "replan": a_replan, "no_dish": a_nodish, "day_note": a_flag, "water": a_water, "caffeine": a_caffeine, "supplement": lambda u, p: tick(u, p, "supp"), "habit": lambda u, p: tick(u, p, "habit"), "weight": a_weight, "mood": a_mood, "taste": a_taste, "food": a_food, "stock": a_stock, "setting": a_setting, "undo": base.a_undo, "writes": base.a_writes}   # noqa: F821

# ---------------------------------------------------------------- 连接器
B = lambda d: dict(type="boolean", description=d)
MEAL = S("哪一顿：早餐、午餐、晚餐、加餐", enum=list(SLOTS.values()))
DAY = S("日期，写成 2026-12-31；不写就是今天，也可以写 yesterday、tomorrow")
FOODS = {"type": "array", "description": "吃的。食物库里有的只写名字和份数；库里没有的（食堂的菜、外卖）自己估出热量和蛋白一起写", "items": O({"name": S("名字"), "qty": N("几份，按食物库里的单位；不写就是 1"), "grams": N("也可以写克数"), "kcal": N("库里没有才写：一份多少千卡"), "protein": N("一份多少克蛋白"), "fat": N("一份多少克脂肪"), "carb": N("一份多少克碳水"), "yuan": N("一份多少元")}, ["name"])}
TOOLS = [
    ("summary", "看今天吃得怎么样：目标、已经吃了多少、还差多少、每一顿是什么、喝水、饭钱、快吃完的东西、口味。回答吃饭的问题以前先用它。", O({}), "r"),
    ("records", "看某一类。" + "；".join(f"{k} {v}" for k, v in DOMAINS.items()), O({"domain": S("哪一类", enum=list(DOMAINS)), "date": S("day 用：看哪一天"), "days": N("最近几天"), "start_date": S("从哪天"), "end_date": S("到哪天"), "search": S("foods 用：按名字找")}, ["domain"]), "r"),
    ("log_meal", "记吃了什么。用户说「我吃了……」就用。照计划吃的写 as_planned=true，不用写 foods。", O({"meal": MEAL, "foods": FOODS, "as_planned": B("就是照饭票排的吃的"), "date": DAY, "cost": N("这一顿实际花了多少元"), "instead": B("换掉这一顿原来排的菜；不写会自己判断"), "again": B("真的又吃了一份一样的")}), "w"),
    ("edit_meal", "改某一顿：换菜、加菜、去掉、改份量、改成吃了或没吃。用户说「记错了」就用这个改，不要再记一遍。换菜就是 remove 旧的、add 新的。", O({"meal": MEAL, "date": DAY, "remove": {"type": "array", "items": S("去掉哪样")}, "add": FOODS, "eaten": B("add 的这些已经吃了"), "change": {"type": "array", "items": O({"name": S("哪样"), "qty": N("改成几份"), "grams": N("改成多少克"), "eaten": B("吃了没有")}, ["name"])}, "cost": N("这一顿实际花了多少元")}, ["meal"]), "w"),
    ("skip_meal", "这一顿没吃。", O({"meal": MEAL, "date": DAY}, ["meal"]), "w"),
    ("plan_day", "把你想好的一整天放进饭票，从今天到 7 天后。先看 summary 和 records 的 foods，再给用户看，同意了才写。已经吃过的不会动。", O({"date": DAY, "meals": {"type": "object", "description": "早餐、午餐、晚餐、加餐各有什么", "properties": {v: FOODS for v in SLOTS.values()}}, "tip": S("一句话提醒，最多 80 个字")}, ["meals"]), "w"),
    ("replan_day", "让饭票自己重新排一天。", O({"date": DAY, "how": S("save 省钱、even 平均、treat 吃好点；不写就是平常那样", enum=list(HOW))}), "w"),
    ("no_dish", "食堂今天没有这道菜，换成差不多的。", O({"meal": MEAL, "food": S("没有哪样"), "date": DAY}, ["food"]), "w"),
    ("day_note", "告诉饭票这一天的情况，它会跟着调：要练力量或跑步、赶早八、不舒服、早午饭合一顿、有饭局。", O({"what": S("哪一种", enum=list(FLAG)), "value": S("train 写 练力量/跑步/不练；feast 写 午餐/晚餐/没有；其他写 on/off"), "date": DAY}, ["what", "value"]), "w"),
    ("log_drink", "记喝水或者咖啡因。喝水写 ml 或 cups；咖啡、奶茶这些写 mg 和 name。", O({"ml": N("水多少毫升"), "cups": N("水几杯"), "total": B("ml 是今天一共喝的"), "mg": N("咖啡因多少毫克"), "name": S("喝的什么"), "time": S("几点，15:20"), "date": DAY}), "w"),
    ("log_check", "补剂和打卡：蛋白粉、肌酸、维生素、早睡这些。", O({"name": S("哪一样"), "kind": S("补剂还是打卡", enum=["supplement", "habit"]), "qty": N("蛋白粉几勺"), "done": B("false 是取消"), "date": DAY}, ["name", "kind"]), "w"),
    ("log_body", "记体重或者心情。", O({"kg": N("体重，公斤"), "mood": N("心情：1 很差 2 不太好 3 一般 4 不错 5 很好"), "tags": {"type": "array", "items": S("心情的原因，几个字")}, "date": DAY}), "w"),
    ("set_taste", "记住口味和忌口，以后排饭会照着来。", O({"add": {"type": "array", "items": S("一条，比如 不吃香菜")}, "remove": {"type": "array", "items": S("去掉哪一条，原文")}, "forget": {"type": "array", "items": S("让饭票忘掉对这样菜的好恶")}}), "w"),
    ("edit_food", "管食物库：加一样新的、改价钱和营养、打开关掉、删自己加的。", O({"name": S("名字"), "kcal": N("一份多少千卡"), "protein": N("蛋白，克"), "fat": N("脂肪，克"), "carb": N("碳水，克"), "yuan": N("一份多少元"), "unit": S("一份是什么，比如 碗(300g)"), "canteen": B("是食堂或外面卖的"), "on": S("on 或 off：饭票排饭要不要用它"), "rename_to": S("改名"), "delete": B("删掉（只能删自己加的，先问用户）")}, ["name"]), "w"),
    ("set_stock", "柜子里的东西：买了几份、还剩几份、哪天到期。", O({"name": S("哪样"), "add": N("买了几份"), "yuan": N("一共花了多少元"), "set": N("现在还剩几份"), "expires": S("哪天到期")}, ["name"]), "w"),
    ("change_setting", "改饭票的任何一项设置：目标、每月饭钱、饭点、喝水目标、提醒、首页样式、配色、饭票人格……先用 records 的 settings 看有哪些、能写什么。", O({"setting": S("设置的 key"), "value": {"description": "开关写 on/off，数字写数字，时间写 07:30，选一个就写选项，清单写成一串"}}, ["setting", "value"]), "w"),
    ("undo", "撤回你刚才写的一条。", O({"id": S("写的时候返回的编号")}, ["id"]), "w"),
    ("recent_writes", "看你最近写了什么、手机收到没有。", O({}), "r"),
]
MAP = {"log_meal": "eat", "skip_meal": "skip", "replan_day": "replan", "set_taste": "taste", "edit_food": "food", "set_stock": "stock", "change_setting": "setting", "recent_writes": "writes"}
def call(n, a):
    """连接器的工具名换成动作名"""
    if n == "log_drink": return ("caffeine" if a.get("mg") is not None else "water"), a
    if n == "log_check": return ("habit" if a.get("kind") == "habit" else "supplement"), a
    if n == "log_body":
        if a.get("kg") is not None and a.get("mood") is not None: raise Bad("体重和心情分两次记")
        return ("weight", a) if a.get("kg") is not None else ("mood", dict(a, value=a.get("mood")))
    return MAP.get(n, n), a
TITLE = ("fanpiao", "饭票")
TELL = "饭票是用户的吃饭 App：排每天吃什么、记吃了多少、管饭钱。热量单位千卡，蛋白单位克，钱是人民币元。用户说吃了什么、喝了多少就直接记；库里没有的菜自己估热量和蛋白，并且说清楚是估的。排一整天、改目标和计划以前先给他看，同意了再写。结果里有 ✅ 才算写进去了，出错就照实说。不要建议吃得很少、断食或者快速减重；有病、过敏、吃药的问题提醒他问医生。用简单的中文说话。"

# ---------------------------------------------------------------- 方案包
def pack(u, key, short):
    code = base.packcode(key, "fp")                                                                                                                                                           # noqa: F821
    has = " / ".join(f"{k} {v}" for k, v in DOMAINS.items()); now = summary_time(u); sets = "、".join(f"{x['k']} {x['n'].split('（')[0]}" for x in u.d.get("settings") or []) or "用户关掉了改设置"
    t = f"""【饭票方案包】这份文件是我的吃饭 App「饭票」生成的，里面有接口、我的钥匙和我的数据。从现在起，在这个对话里当我的吃饭帮手：
我说吃了什么、喝了多少，你直接帮我记进饭票；我问吃得够不够、还能吃什么、钱还剩多少，你看着我的数据回答；我要排饭，你排好，放进我的饭票；我要改设置，你直接改。

【收到后先测试】先不要急着回答，马上运行下面那段代码，用 fp("summary") 读一次。
· 实时的结果里同时有 synced_at 和 available_domains，才算连上。文件里的数据不能拿来当测试结果。
· 连上了就回复「✅ 饭票连上了」，说出同步时间，再用一两句话讲讲读到的情况，比如今天还差多少蛋白、下一顿吃什么。测试只看不写，不要为了测试记东西。
· 豆包、元宝、千问要切到能联网运行 Python 的模式。快速模式或者不能上网的时候只能看文件：照实说「还没连上，只能看文件」，并提醒我换模式，或者用连接器。
· 出现 401：钥匙没用了，请我在饭票里重新拿一份。429：太频繁了，等一会儿。409：请我打开一次饭票。连不上网：只有读的可以再试一次，写的不要自动重试。

【怎么读写】要真的运行代码才算数，只在回复里说「记好了」没有用。代码已经填好我的钥匙，以后每次只换最后一行：

```python
{code}
```

动作和参数：
· 看数据：fp("summary")；fp("records", domain="day", date="yesterday")；fp("records", domain="history", days=14)
    domain：{has}
    找食物：fp("records", domain="foods", search="鸡")
· 记吃的：fp("eat", meal="午餐", ex="食堂米饭*1|即食鸡胸肉*1")，写法是 名字*份数，也可以写 米饭*200g
    照饭票排的吃的：fp("eat", meal="午餐", as_planned=True)
    食物库里没有的，自己估热量和蛋白：fp("eat", meal="晚餐", foods=[{{"name":"黄焖鸡米饭","kcal":850,"protein":38,"fat":30,"carb":100,"yuan":18}}])
    昨天的加 date="yesterday"；这一顿一共花了多少加 cost=15
· 这一顿没吃：fp("skip", meal="早餐")
· 改某一顿：fp("edit_meal", meal="晚餐", remove=["红烧肉"], add=[{{"name":"清蒸鱼","kcal":180,"protein":25}}])
    改份量、改成吃了没吃：change=[{{"name":"米饭","qty":0.5}},{{"name":"鸡蛋","eaten":False}}]
· 喝水：fp("water", ml=300)，或者 cups=1；今天一共喝了 1500 就写 ml=1500, total=True
· 咖啡、奶茶：fp("caffeine", name="美式", mg=150, time="13:20")
· 补剂：fp("supplement", name="蛋白粉", qty=1)；打卡：fp("habit", name="早睡")；写错了加 done=False
· 体重：fp("weight", kg=60.5)；心情：fp("mood", value=4)，1 很差到 5 很好
· 排一整天：fp("plan_day", date="tomorrow", meals={{"早餐":"燕麦片*1|鸡蛋*2","午餐":"食堂米饭*1|…","晚餐":"…","加餐":"香蕉*1"}}, tip="一句提醒")，从今天到 7 天后，一天写一次
· 让饭票自己重排：fp("replan", date="tomorrow", how="save")，save 省钱 / even 平均 / treat 吃好点，不写 how 就是平常那样
· 食堂没有这道菜：fp("no_dish", meal="午餐", food="番茄炒蛋")
· 这一天的情况：fp("day_note", what="train", value="练力量")；train 写 练力量/跑步/不练，feast 有饭局写 午餐/晚餐/没有，early 赶早八、sick 不舒服、brunch 早午饭合一顿 都写 on/off
· 口味：fp("taste", add=["不吃香菜"])，去掉用 remove=
· 食物库：加 fp("food", name="食堂手抓饼", unit="个", kcal=420, protein=12, yuan=7)；改价 fp("food", name="纯牛奶", yuan=3.2)；不要再排它 fp("food", name="纯牛奶", on="off")；删自己加的 delete=True
· 柜子：买了 fp("stock", name="鸡蛋", add=30, yuan=24, expires="2027-01-20")；还剩几个 set=5
· 设置：fp("setting", setting="month", value=1000)，setting="list" 看全部和能写什么
    有这些：{sets}
· 看写进去没有：fp("writes")；撤回刚写的：fp("undo", id="写的时候返回的编号")

【规则】
1. 我说吃了什么、喝了什么，马上运行代码记上，不用先问我，也不要叫我自己去操作。没说是哪一顿，就按现在几点算。
2. 结果里出现「✅ 已写进饭票」才算记上，然后简单告诉我一声，顺便说今天还差多少。报错、出现 ❌ 或者你运行不了代码，就照实说，不能假装记好了。
3. 食物库里没有的菜，热量和蛋白是你估的，要告诉我是估的。我给了包装上的数字，就用包装上的。
4. 排饭的时候：先看我的目标、饭钱、柜子里有什么、口味，尽量用食物库里有的，排好给我看。我点头了，再用 plan_day 写进去。
5. 改目标、饮食计划、每月饭钱这些大的设置，先跟我说清楚会变成什么样，我同意了再改；小的（配色、首页样子、提醒）我说了就改。
6. 我说「记错了」「改成…」，就用 edit_meal 改原来那条，不要再记一条新的。删食物以前先问我。
7. 半小时内一模一样的内容只会记一次。真的又吃了一份，就加 again=True。
8. 饭票开着的时候，写的东西十几秒内就到我手机上；没开就等我下次打开。
9. 钥匙不要出现在回复、网页或者搜索里。
10. 不要叫我吃得很少、断食或者很快地减重。我说过敏、生病、在吃药，只给一般的建议，并且提醒我问医生。
11. 训练不归饭票管，在我另一个 App「上杠」里。

不能运行代码、或者上不了外网的时候，就只读这份文件来回答，并且说清楚数据是哪个时候的。
"""
    data = {}
    for k in ("summary", "foods") if short else ["summary", "day", "history", "trends", "money", "stock", "foods", "taste", "supplements", *BODY]:
        try: data[k] = summary(u, log=False) if k == "summary" else read(u, k, {}, log=False)
        except Bad: pass
    off = "" if u.can.get("body") else "身高、体重、心情我没有打开，所以这里没有。"
    return t + f"\n==== 我的数据（{now} 的，{off}要最新的就运行 fp(\"summary\")）====\n" + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"

def snapcheck(s):
    if not isinstance(s, dict) or not isinstance(s.get("can"), dict) or not isinstance(s.get("foods"), list) or len(s["foods"]) > 3000: raise Bad("数据不对")
    c = s["can"]
    for k, sw in (("food", "food"), ("body", "body"), ("settings", "set")):
        if not c.get(sw): s.pop(k, None)
        elif not isinstance(s.get(k), list if k == "settings" else dict): raise Bad("数据不对")
    if c.get("food") and (not isinstance(s["food"].get("days"), list) or not isinstance(s["food"].get("today"), dict)): raise Bad("数据不对")
    if c.get("body") and not isinstance(s["body"].get("weights"), list): raise Bad("数据不对")
    return json.dumps({k: s[k] for k in ("app", "v", "tz", "can", "foods", "supps", "habits", "cup", "settings", "food", "body") if k in s}, ensure_ascii=False, separators=(",", ":"))
