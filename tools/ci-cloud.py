"""CI 用：当一回 AI，往模拟器里的饭票写东西，再看手机照做了没有"""
import json, subprocess, sys, time, urllib.request, urllib.error
dev, what = sys.argv[1], sys.argv[2]
c = subprocess.check_output(["xcrun", "simctl", "get_app_container", dev, "com.fanpiao.app", "data"], text=True).strip()
box = json.load(open(c + "/Library/Application Support/ailink.json")); k = box["keys"]["doubao"]["key"]
def ai(a, **p):
    r = urllib.request.Request("http://127.0.0.1:8790/ai/" + a, data=json.dumps(p).encode(), headers={"Authorization": "Bearer " + k})
    try:
        with urllib.request.urlopen(r, timeout=20) as x: return json.loads(x.read())
    except urllib.error.HTTPError as e: return json.loads(e.read())
bad = []
def settle(n=60):
    for _ in range(n):
        w = ai("writes")["writes"]
        if all(x["state"] != "等手机打开" for x in w): return w
        time.sleep(2)
    return w
if what == "do":
    s = ai("summary"); print("读到", s.get("synced_at"), s.get("eaten"), s.get("available_domains"))
    for a, p in [("eat", dict(meal="晚餐", foods=[dict(name="后街石锅拌饭", kcal=720, protein=30, yuan=16)])), ("water", dict(ml=300)), ("caffeine", dict(name="美式", mg=150, time="13:20")), ("supplement", dict(name="肌酸")),
                 ("plan_day", dict(date="tomorrow", meals={"早餐": "燕麦片*2|鸡蛋*2|纯牛奶*1", "午餐": "食堂米饭*2|即食鸡胸肉*1.5|香蕉*2", "晚餐": [dict(name="米饭", qty=2), dict(name="番茄牛腩", kcal=450, protein=30, yuan=15)], "加餐": "混合坚果*1|香蕉*1"})),
                 ("taste", dict(add=["不吃香菜"])), ("food", dict(name="食堂手抓饼", unit="个", kcal=420, protein=12, yuan=7)), ("stock", dict(name="鸡蛋", add=30, yuan=24)),
                 ("setting", dict(setting="water", value=2200)), ("setting", dict(setting="month", value=1300)), ("setting", dict(setting="ui.home_style", value="2")), ("setting", dict(setting="ui.mbti", value="INTJ")), ("setting", dict(setting="ui.look", value="gold")), ("setting", dict(setting="ui.look", value="ti"))]:
        r = ai(a, **p); print(a, r.get("said") or r)
        if not r.get("ok"): bad.append(a)
    w = settle(); print(json.dumps(w, ensure_ascii=False, indent=1)); bad += [x["what"] for x in w if x["state"] != "已经在手机里"]
    s = {x["key"]: x["now"] for x in ai("records", domain="settings")["settings"]}; print({k: s[k] for k in ("water", "month", "ui.home_style", "ui.mbti", "ui.look")})
    if (s["water"], s["month"], s["ui.mbti"], s["ui.look"]) != (2200, 1300, "INTJ", "ti"): bad.append("设置没对上")
if what == "undo":
    w = [x for x in ai("writes")["writes"] if "人格" in x["what"] or "石锅" in x["what"]]
    for x in w: print(ai("undo", id=x["id"]).get("said"))
if what == "after":
    w = settle(); print(json.dumps(w[:8], ensure_ascii=False)); s = ai("summary"); print(s.get("eaten"), s.get("meals"))
    if "后街石锅拌饭" in str(s.get("meals")): bad.append("石锅拌饭没撤掉")
    if [x for x in w if x["state"].startswith("没写成")]: bad.append("有没写成的")
print("❌" if bad else "✅", what, bad)
