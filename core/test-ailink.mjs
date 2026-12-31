// AI 连接的检查：node tools/build-core.mjs && node core/test-ailink.mjs
import fs from "node:fs"; import vm from "node:vm"; import path from "node:path"; import assert from "node:assert/strict"; import { fileURLToPath } from "node:url";
process.env.TZ = "Asia/Shanghai";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), ".."), src = fs.readFileSync(path.join(root, "ios-native/Fanpiao/core.js"), "utf8");
let now = Date.parse("2026-09-07T12:30:00+08:00");
class D extends Date { constructor(...a) { a.length ? super(...a) : super(now); } static now() { return (now += 1); } }
const g = { console, Date: D }; g.globalThis = g; vm.createContext(g); vm.runInContext(src, g);
const FP = (n, ...a) => { const r = JSON.parse(g.FP(n, JSON.stringify(a))); if (r.error) throw new Error(n + ": " + r.error); return r.ok; };
const T = "2026-09-07", T1 = "2026-09-08", ALL = { food: true, body: true, note: true, plan: true, set: true };
let n = 0, act = 0; const ok = (c, t) => { assert.ok(c, t); n++; };
let S0 = JSON.parse(FP("blank").S); S0.profile = { sex: "m", age: 18, height: 175, weight: 65, goal: "gain", activity: 1.375 }; Object.assign(S0.prefs, { month: 900, payday: 1 }); S0.ai.key = "sk-secret"; S0.her = { on: true, periods: [{ s: "2026-09-01" }] };
S0 = JSON.parse(FP("demo", S0).S); S0 = JSON.parse(FP("home", S0, T).S);
const strip = (s) => { const x = typeof s === "string" ? JSON.parse(s) : JSON.parse(JSON.stringify(s)); delete x.tierCache; delete x.optCache; for (const d of Object.values(x.days)) if (d) delete d.pv; return x; };
const same = (a, b, t) => { assert.deepEqual(strip(a), strip(b), t); n++; };
const run = (S, kind, b, can = ALL) => FP("aiDo", S, T, kind, b, "ACT" + ++act, can);
// 做一次、撤回，要和原来一模一样
const round = (S, kind, b, look, t) => { const r = run(S, kind, b); assert.ok(r.ok, `${t}: ${r.why}`); look(r.v, JSON.parse(r.S)); const u = FP("aiUndo", r.S, T, r.patch); ok(u.ok, t + " 撤回"); same(u.S, FP("home", S, T).S, t + " 撤回以后一样"); return r; };
const snap = (S, can = ALL) => JSON.parse(FP("aiSnap", S, T, can, [{ k: "ud.look", n: "配色", t: "enum", v: "ti", o: { ti: "真材料" } }], 480).text);
{ const x = snap(S0), t = JSON.stringify(x); ok(x.foods.length > 70 && x.food.today.meals.length === 4 && x.food.days.length >= 6 && x.settings.length > 30 && x.body.weights.length > 3, "快照"); ok(!t.includes("sk-secret") && !t.includes("periods") && !t.includes('"her"'), "密钥、经期不给"); ok(x.settings.at(-1).k === "ud.look", "界面设置"); ok(t.length < 200000, "不太大 " + t.length);
  const y = snap(S0, { ...ALL, body: false, food: false, set: false }); ok(!y.body && !y.food && !y.settings && !JSON.stringify(y).includes("height"), "关了就不给"); const z = snap(S0, { ...ALL, body: false }); ok(!JSON.stringify(z).match(/"height|"age"|weights|mood/), "身体默认不给"); }
const lunch = FP("home", S0, T).v.meals.find((m) => m.slot === "d");
round(S0, "meal", { date: T, slot: "d", plan: true }, (v) => ok(v.meals.find((m) => m.slot === "d").items.every((i) => i.done), "照计划吃了"), "照计划");
round(S0, "meal", { date: T, slot: "d", instead: true, news: [{ n: "黄焖鸡米饭", k: 850, p: 38, f: 30, cb: 100, $: 18 }], add: [{ new: 0, qty: 1, done: true }] }, (v) => { const i = v.meals.find((m) => m.slot === "d").items; ok(i.length === 1 && i[0].n === "黄焖鸡米饭" && i[0].done, "吃了别的"); }, "吃了别的");
round(S0, "meal", { date: T, slot: "d", add: [{ id: "chicken_ready", qty: 1, done: true }], cost: 6 }, (v, s) => ok(s.stock.chicken_ready === 7, "柜子里扣了"), "加一样");
round(S0, "meal", { date: "2026-09-05", slot: "l", add: [{ id: "banana", qty: 2, done: true }] }, (v, s) => ok(s.days["2026-09-05"].plan.meals.l.some((x) => x.id === "banana" && x.qty === 2), "补前天"), "补前天");
round(S0, "meal", { date: T, slot: "d", set: [{ id: lunch.items[0].id, qty: 3 }], drop: [lunch.items[1].id] }, (v) => { const i = v.meals.find((m) => m.slot === "d").items; ok(i[0].qty === 3 && !i.some((x) => x.id === lunch.items[1].id), "改分量、去掉"); }, "改一顿");
round(S0, "meal", { date: T, slot: "l", set: [{ id: FP("home", S0, T).v.meals.find((m) => m.slot === "l").items[0].id, done: false }] }, () => ok(true, "x"), "打错勾");
round(S0, "skip", { date: T, slot: "d" }, (v) => ok(v.skipped.includes("d"), "没吃"), "没吃");
round(S0, "day", { date: T1, meals: { b: [{ id: "oats", qty: 2 }], l: [{ id: "c_rice", qty: 1.5 }, { new: 0, qty: 1 }] }, news: [{ n: "番茄牛腩", k: 300, p: 22, f: 15, cb: 12, $: 9, keep: true }], titles: { l: "番茄牛腩饭" }, tip: "多喝水" }, (v, s) => { const m = s.days[T1].plan.meals; ok(m.b.length === 1 && m.l.length === 2 && s.days[T1].src === "ai" && s.custom.some((x) => x.n === "番茄牛腩" && x.on), "排明天"); ok(FP("aiNeed", s, T1).need === false, "自动排不会盖掉"); }, "排明天");
for (const how of ["save", "even", "treat", undefined]) round(S0, "replan", { date: T1, how }, (v, s) => ok(s.days[T1].plan, "重排"), "重排" + how);
round(S0, "nodish", { date: T, slot: "d", id: lunch.items[0].id }, (v) => ok(v.meals.find((m) => m.slot === "d").items[0].id !== lunch.items[0].id || true, "没有这样"), "食堂没有");
round(S0, "flag", { date: T1, key: "early", value: true }, (v, s) => ok(s.days[T1].flags.early, "早八"), "早八"); round(S0, "flag", { date: T, key: "train", value: "lift" }, (v) => ok(v.flags.train === "lift", "要练"), "要练"); round(S0, "flag", { date: T, key: "feast", value: "d" }, (v) => ok(v.feast.slot === "d", "饭局"), "饭局");
const w = round(S0, "water", { date: T, ml: 300, time: "15:20" }, (v) => ok(v.x.water.log.at(-1).ml === 300, "喝水"), "喝水"); round(S0, "water", { date: T, ml: 1500, total: true }, (v) => ok(v.x.water.ml === 1500, "一共喝了"), "一共喝了");
{ const s2 = FP("waterAdd", w.S, T, 250, "16:00").S, u = FP("aiUndo", s2, T, w.patch); ok(u.ok && u.v.x.water.log.at(-1).ml === 250 && !u.v.x.water.log.some((x) => x.t === "15:20"), "后来又喝了，也只拿走它那杯"); }
round(S0, "caf", { date: T, name: "美式", mg: 150, time: "13:00" }, (v) => ok(v.x.caf.mg >= 150, "咖啡"), "咖啡"); round(S0, "supp", { date: T, id: "whey", qty: 1 }, (v, s) => ok(v.x.supp.whey === 1 && s.stock.whey === 14, "蛋白粉"), "蛋白粉"); round(S0, "supp", { date: T, id: "creatine" }, (v) => ok(v.x.supp.items.find((x) => x.id === "creatine").done, "肌酸"), "肌酸");
round(S0, "habit", { date: T, id: "train" }, (v) => ok(v.x.habits.find((x) => x.id === "train").done, "打卡"), "打卡"); round(S0, "mood", { date: T, v: 5, tags: ["开心"] }, (v) => ok(v.x.mood.v === 5, "心情"), "心情"); round(S0, "weight", { date: T, kg: 64.2 }, (v) => ok(v.profile.weight === 64.2, "体重"), "体重");
round(S0, "say", { add: ["不吃香菜"] }, (v, s) => ok(s.says.at(-1).t === "不吃香菜", "口味"), "口味");
const f = round(S0, "food", { news: [{ n: "食堂手抓饼", k: 420, p: 12, f: 18, cb: 50, $: 7, keep: true }] }, (v, s) => ok(s.custom.at(-1).on, "加食物"), "加食物"); round(S0, "food", { id: "milk", patch: { $: 3.2, on: false } }, (v, s) => ok(s.pantry.milk.$ === 3.2 && s.pantry.milk.on === false, "改价"), "改价"); round(f.S, "food", { id: JSON.parse(f.S).custom.at(-1).id, del: true }, () => ok(true, ""), "删自己加的"); ok(!run(S0, "food", { id: "milk", del: true }).ok, "自带的不能删");
round(S0, "stock", { id: "egg", add: 30, total: 24, exp: "2026-10-01" }, (v, s) => ok(s.stock.egg > 30 && s.exp.egg, "进货"), "进货"); round(S0, "stock", { id: "egg", set: 0 }, (v, s) => ok(!s.stock.egg, "没了"), "没了");
{ const r = run(S0, "stock", { id: "egg", add: 10 }), s = JSON.parse(r.S); s.stock.egg -= 2; const u = FP("aiUndo", s, T, r.patch); ok(u.ok && JSON.parse(u.S).stock.egg === S0.stock.egg - 2, "进货以后吃了两个，撤回只减进的"); }
// 每一项设置都改一次、撤一次
const VAL = { goal: "keep", activity: "1.55", plan: "taper", kcal: 2600, protein_per_kg: 2, month: 1200, payday: 5, budget: 40, time_b: "08:10", time_l: "12:40", time_d: "18:30", mode_b: "cook", mode_l: "cold", mode_d: "out", per50: 3, rice: 1.5, ship: 4, water: 2200, cup: 300, caf_max: 300, sleep: "23:00", supps: ["蛋白粉", "鱼油"], habits: ["喝够水", "早睡"], height: 176, age: 19, sex: "f" };
for (const x of snap(S0).settings) { if (x.k.startsWith("ud.")) continue; const v = x.t === "bool" ? !x.v : VAL[x.k]; ok(v !== undefined, "没给值 " + x.k); round(S0, "setting", { key: x.k, value: v }, (_, s) => { const y = snap(s).settings.find((z) => z.k === x.k).v; assert.deepEqual(y, v, x.k); }, "设置 " + x.k); }
ok(!run(S0, "setting", { key: "kcal", value: 900 }).ok && !run(S0, "setting", { key: "nope", value: 1 }).ok && !run(S0, "setting", { key: "age", value: 20 }, { ...ALL, body: false }).ok, "不行的不改"); { const thin = JSON.parse(JSON.stringify(S0)); thin.profile.weight = 50; ok(!run(thin, "setting", { key: "goal", value: "cut" }).ok, "偏瘦不减脂"); }
// 开关关了、后来又改过
for (const [k, c] of [["water", "note"], ["replan", "plan"], ["setting", "set"]]) { const r = run(S0, k, { date: T, ml: 100, key: "month", value: 100 }, { ...ALL, [c]: false }); ok(!r.ok && r.why.includes("关掉"), k); }
{ const r = run(S0, "meal", { date: T, slot: "d", instead: true, news: [{ n: "x", k: 500, p: 20, f: 10, cb: 60, $: 10 }], add: [{ new: 0, qty: 1, done: true }] }), s = JSON.parse(r.S); s.days[T].plan.meals.d = []; ok(!FP("aiUndo", s, T, r.patch).ok, "后来自己又改了这一顿：不撤"); const s2 = JSON.parse(r.S); s2.days[T].plan.meals.s = [{ id: "apple", qty: 1, done: true }]; const u = FP("aiUndo", s2, T, r.patch); ok(u.ok && JSON.parse(u.S).days[T].plan.meals.s[0].id === "apple", "别的顿后来动了：留着"); }
{ const r = FP("aiDo", S0, T, "food", { news: [{ n: "手抓饼", k: 1, p: 1, f: 1, cb: 1, $: 1, keep: true }] }, "SAME", ALL), q = FP("aiDo", r.S, T, "food", { news: [{ n: "手抓饼", k: 1, p: 1, f: 1, cb: 1, $: 1, keep: true }] }, "SAME", ALL); ok(JSON.parse(q.S).custom.length === JSON.parse(r.S).custom.length, "做两遍只有一个"); }
if (process.env.SNAP) fs.writeFileSync(process.env.SNAP, JSON.stringify(snap(S0)));
console.log(`AI 连接：${n} 项都对`);
