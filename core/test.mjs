// 排餐引擎的自动检查：node tools/build-core.mjs && node core/test.mjs   全部通过会打印 ALL PASS
import fs from "node:fs"; import vm from "node:vm"; import path from "node:path"; import assert from "node:assert/strict"; import { fileURLToPath } from "node:url";
process.env.TZ = "Asia/Shanghai";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const src = fs.readFileSync(path.join(root, "ios-native/Fanpiao/core.js"), "utf8");
let now = Date.parse("2026-09-07T10:00:00+08:00"); const t0 = now;
class D extends Date { constructor(...a) { a.length ? super(...a) : super(now); } static now() { return (now += 1); } }
const g = { console, Date: D }; g.globalThis = g; vm.createContext(g); vm.runInContext(src, g);
const FP = (n, ...a) => { const r = JSON.parse(g.FP(n, JSON.stringify(a))); if (r.error) throw new Error(n + ": " + r.error); return r.ok; };
const day = (i) => { now = t0 + i * 864e5; return new Date(now + 8 * 3600e3).toISOString().slice(0, 10); };
const blank = (pf = {}) => { const S = JSON.parse(FP("blank").S); S.profile = { sex: "m", age: 18, height: 175, weight: 65, goal: "gain", activity: 1.375 }; Object.assign(S.prefs, { month: 900, payday: 1, brunch: false }, pf); return JSON.stringify(S); };
let n = 0; const ok = (t) => console.log(`  ✓ ${++n} ${t}`);
const names = (v, s) => v.meals.find((m) => m.slot === s).items.map((x) => x.n);
const good = { meals: {
  b: { t: "牛奶燕麦配香蕉", why: "热水一冲就好，赶课也来得及", items: [{ id: "oats", q: 2 }, { id: "milk", q: 1 }, { id: "banana", q: 1 }] },
  l: { t: "清蒸鱼配番茄炒蛋", why: "两样蛋白，都不辣", items: [{ id: "c_rice", q: 1.5 }, { id: "c_qingzhengyu", q: 1, alt: "c_baiqie" }, { id: "c_fanqiedan", q: 0.5, alt: "c_zhengdan" }, { id: "c_xiaobaicai", q: 1, alt: "c_shengcai" }] },
  s: { t: "苹果加坚果", why: "拿了就能吃", items: [{ id: "apple", q: 1 }, { id: "nuts", q: 1 }] },
  d: { t: "鸡胸西兰花盖饭", why: "蛋白补齐，一锅就能做", items: [{ id: "rice", q: 2 }, { id: "chicken", q: 1.5 }, { id: "broccoli", q: 1 }] } }, tip: "中午吃鱼，晚上补鸡胸" };

{ // 正常的回答
  const S = blank(), d = day(1);
  const i = FP("aiInput", S, d, {}); assert.ok(i.ok); assert.equal(i.payload.meals.length, 4); assert.ok(i.payload.foods.some((r) => r[0] === "c_fanqiedan"));
  assert.ok(!JSON.stringify(i.payload).match(/height|weight|"age"/)); ok("发给 AI 的资料里没有身高、体重、年龄");
  const r = FP("aiApply", S, d, good, {}); assert.ok(r.ok, r.fix); const v = r.v;
  assert.deepEqual(names(v, "l").sort(), ["食堂米饭", "清蒸鱼", "番茄炒蛋", "清炒小白菜"].sort()); ok("AI 挑的菜一样没换");
  assert.ok(v.planned.p >= v.T.protein * 0.93 && Math.abs(v.planned.kcal - v.T.kcal) <= v.T.kcal * 0.1); assert.ok(v.planned.cost <= v.budget * 1.1 + 0.5); ok(`数字核对过：${v.planned.kcal}/${v.T.kcal} 千卡，蛋白 ${v.planned.p}/${v.T.protein}，¥${v.planned.cost}/${v.budget}`);
  const l = v.meals.find((m) => m.slot === "l"); assert.equal(l.title, "清蒸鱼配番茄炒蛋"); assert.equal(l.items.find((x) => x.id === "c_qingzhengyu").alt, "白切鸡"); assert.equal(v.ai.tip, "中午吃鱼，晚上补鸡胸"); ok("菜名、为什么、备选都带到界面");
  assert.equal(FP("aiNeed", r.S, d).need, false); ok("排过的不会重复排");
  // 食堂没有
  const k = l.items.findIndex((x) => x.id === "c_qingzhengyu"), q = FP("noDish", r.S, d, "l", k);
  assert.equal(q.to, "白切鸡"); assert.ok(!FP("aiInput", q.S, day(2), {}).payload.foods.some((f) => f[0] === "c_qingzhengyu")); ok("食堂没有：换成备选，以后不再排这样");
  // 吃了别的以后，后面几顿的菜还在
  let e = FP("eatSlot", r.S, d, "b"); e = FP("eatOther", e.S, d, "l", 2, 15); assert.deepEqual(names(e.v, "d").sort(), ["米饭", "西兰花", "鸡胸肉（生）"].sort()); assert.ok(e.v.ai); ok("午饭吃了别的：晚饭菜不换，只改分量");
  assert.equal(FP("aiInput", e.S, d, { ask: "晚上想吃辣的" }).payload.meals.map((m) => m.slot).join(), "s,d"); assert.equal(FP("aiInput", e.S, d, {}).payload.eaten.length, 2); ok("当天重排只排没吃的几顿");
}
{ // 分量离谱、蛋白不够：改分量、最多加一样
  const bad = JSON.parse(JSON.stringify(good)); bad.meals.d.items = [{ id: "rice", q: 3 }, { id: "greens", q: 1 }]; bad.meals.l.items = [{ id: "c_rice", q: 2 }, { id: "c_fanqiedan", q: 0.5 }, { id: "c_xiaobaicai", q: 1 }];
  const r = FP("aiApply", blank(), day(1), bad, {}); assert.ok(r.ok, r.fix); assert.ok(r.v.planned.p >= r.v.T.protein * 0.93); const add = r.v.meals.flatMap((m) => m.items).filter((x) => x.add); assert.ok(add.length <= 2); ok(`蛋白不够时补了：${add.map((x) => x.n).join("、") || "只改分量"}`);
}
{ // 乱来的回答
  for (const x of [null, "hi", {}, { meals: {} }, { meals: { l: { items: [{ id: "nothing", q: 1 }] } } }, { meals: { b: { items: [{ id: "chicken", q: 1 }] } } }, { meals: { l: { items: "x" } } }]) {
    const a = FP("aiApply", blank(), day(1), x, {}); assert.equal(a.ok, false); assert.ok(a.fix); assert.equal(a.v, null);
    const b = FP("aiApply", blank(), day(1), x, { last: true }); assert.equal(b.ok, false); assert.ok(b.v.meals.every((m) => m.items.length)); assert.equal(b.v.ai, null);
  }
  ok("AI 乱回：先让它改，再不行用饭票自己的排法，不会没饭看");
  const hot = JSON.parse(JSON.stringify(good)); hot.meals.l.items.push({ id: "chicken", q: 2 }, { id: "c_rice", q: 9 }); const r = FP("aiApply", blank(), day(1), hot, {});
  assert.ok(!names(r.v, "l").includes("鸡胸肉（生）")); assert.ok(r.v.meals.flatMap((m) => m.items).every((x) => x.qty <= 4)); ok("午饭在食堂吃：要开火的不会混进来，份数不会离谱");
}
{ // 记口味
  let S = blank(), d = day(0), r = FP("home", S, d); S = r.S;
  const J = JSON.parse(S); J.taste = { tofu: { y: 0, n: 2, x: 0 }, c_mapo: { y: 0, n: 0, x: 1 } }; S = JSON.stringify(J); let tofu = 0, mapo = 0;
  for (let i = 1; i <= 20; i++) { d = day(i); r = FP("home", S, d); S = r.S; const all = r.v.meals.flatMap((m) => m.items.map((x) => x.id)); tofu += all.includes("tofu"); mapo += all.includes("c_mapo"); }
  assert.equal(tofu, 0); assert.equal(mapo, 0); assert.ok(FP("aiInput", S, d, {}).payload.dislikes.includes("北豆腐")); ok("总是换掉的、食堂没有的，20 天一次都没再排");
  const a = FP("aiApply", blank(), day(1), { ...good, heard: "好，以后不排香菜", remember: ["不吃香菜"] }, { ask: "我不吃香菜" }); assert.deepEqual(a.said, ["不吃香菜"]); assert.deepEqual(FP("aiInput", a.S, day(2), {}).payload.says, ["不吃香菜"]); assert.equal(a.v.ai.heard, "好，以后不排香菜"); ok("跟 AI 说过的长期口味会记住");
}
{ // 照着吃 200 天：记录不丢、午饭不重样
  let S = blank(); const lunch = new Set(); for (let i = 0; i < 200; i++) { const d = day(i); let r = FP("home", S, d); S = r.S; if (i < 30) lunch.add(names(r.v, "l").sort().join("+")); for (const s of ["b", "l", "s", "d"]) { r = FP("eatSlot", S, d, s); S = r.S; } }
  assert.equal(Object.keys(JSON.parse(S).days).length, 200); ok("用 200 天，200 天的记录都在"); assert.ok(lunch.size >= 10, String(lunch.size)); ok(`没有 AI 时 30 天午饭也有 ${lunch.size} 种`);
}
{ // 老数据：昨天是「食堂荤菜」那种旧记录，也要能读
  const J = JSON.parse(blank()); J.days[day(0)] = { modes: { b: "cold", l: "out", d: "cook" }, activeKcal: null, tip: "", src: "local", plan: { meals: { b: [], l: [{ id: "c_meat", qty: 1, done: true }, { id: "c_veg", qty: 1, done: true }], d: [], s: [] } } };
  const r = FP("home", JSON.stringify(J), day(0)); assert.ok(names(r.v, "l").includes("食堂荤菜")); ok("老记录照样能看");
}
{ // 食堂按份卖：没有半份；换一个里的「更省钱」也得像一顿饭
  const S = blank(), d = day(1), r = FP("aiApply", S, d, good, {}), l = r.v.meals.find((m) => m.slot === "l");
  assert.ok(l.items.filter((x) => x.id !== "c_rice").every((x) => Number.isInteger(x.qty)), JSON.stringify(l.items.map((x) => [x.n, x.qty]))); ok("食堂的菜都是整份");
  for (let i = 1; i <= 6; i++) for (const o of FP("mealOpts", r.S, day(i), "l").v.opts) assert.ok(o.meal.items.some((x) => !/米饭|杂粮饭|馒头|面包/.test(x.n)), o.n + ":" + o.meal.items.map((x) => x.n)); ok("换一个：每个选择都有菜");
}
{ // 和「上杠」互通：今天练得多多吃一点，休息少吃一点；体重、心情看谁后记的
  const d = day(1), base = FP("home", blank(), d).v.T.kcal, now = 1800000000;
  let r = FP("linkIn", blank(), d, { day: d, name: "臀腿", minutes: 60, kcal: 280, usual: 190, kg: { [d]: { v: 68.2, at: now } }, mood: { [d]: { v: 4, at: now } } }, true);
  assert.ok(r.got.train && r.got.kg && r.got.mood); assert.equal(r.v.x.act.delta, 90); assert.equal(r.v.x.act.train.n, "臀腿"); assert.equal(r.v.x.mood.v, 4); assert.equal(FP("records", r.S, 7).weights.at(-1).kg, 68.2);
  const w0 = FP("linkIn", blank(), d, { day: d, kcal: 190, usual: 190, kg: { [d]: { v: 68.2, at: now } } }, true); assert.ok(r.v.T.kcal > w0.v.T.kcal + 60, `${r.v.T.kcal} ${w0.v.T.kcal} ${base}`); ok("练得多的那天多排一点吃的");
  const same = FP("linkIn", r.S, d, { day: d, name: "臀腿", minutes: 60, kcal: 280, usual: 190, kg: { [d]: { v: 68.2, at: now } }, mood: { [d]: { v: 4, at: now } } }, true); assert.ok(!same.got.train && !same.got.kg && !same.got.mood); ok("一样的再收一次什么都不变");
  const rest = FP("linkIn", r.S, d, { day: d, kcal: 0, usual: 190 }, true); assert.equal(rest.v.x.act.delta, -190); assert.ok(rest.v.T.kcal < w0.v.T.kcal); const off = FP("linkIn", r.S, d, { day: d, kcal: 0, usual: 190 }, false); assert.equal(off.v.x.act.delta, 0); ok("休息少一点；关掉就不调");
  const old = FP("linkIn", r.S, d, { day: day(2), kg: { [d]: { v: 90, at: 5 } }, mood: { [d]: { v: 1, at: 5 } } }, true); assert.equal(FP("records", old.S, 7).weights.at(-1).kg, 68.2); assert.equal(old.v.x.mood.v, 4); assert.equal(old.v.x.act.delta, 90); ok("早先记的盖不掉后记的，别的日子的训练不算今天");
  const big = FP("linkIn", blank(), d, { day: d, kcal: 99999, usual: 0 }, true); assert.equal(big.v.x.act.delta, 400); for (const x of [null, "x", 3, { kg: { x: 1, [d]: { v: 9999, at: 1 } }, mood: { [d]: { v: 77, at: 1 } } }, { kg: null }]) assert.ok(FP("linkIn", blank(), d, x, true).S); ok("乱来的数据不会坏");
  const m = FP("moodSet", r.S, d, 2, []); const o = FP("linkOut", m.S, d); assert.equal(o.mood[d].v, 2); assert.ok(o.mood[d].at > 1700000000); assert.equal(o.kg[d].v, 68.2); assert.equal(o.kg[d].at, now); const a = FP("addWeight", r.S, 67.9); assert.ok(Object.values(FP("linkOut", a.S, d).kg).some((x) => x.v === 67.9 && x.at > 1700000000)); ok("给回去的带着时间");
  const watch = FP("setActive", r.S, d, 500); assert.equal(FP("setActive", w0.S, d, 500).v.T.kcal, watch.v.T.kcal); ok("有手表的数就不重复加");
}
console.log("ALL PASS");
