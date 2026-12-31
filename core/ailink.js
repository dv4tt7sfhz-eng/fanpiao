// 6.38 AI 连接：把允许看的整理成一份给服务器；AI 让改的在手机上照做；每一样都能撤回。
// 不给的：Apple 健康读来的数、「这几天」（经期）、AI 密钥、备份。体重、身高、年龄、心情要另外打开才给。
import { allFoods, addDays, dayOf } from "../www/js/store.js";
import { sumItems, planItems, SLOTS, SLOT_NAME, GOALS, ACTIVITY } from "../www/js/nutrition.js";
import { PLANS, makeCycle } from "../www/js/plans.js";
import { dailyPrefs, hm } from "./daily.js";
import { mealTimes } from "./scene.js";
import { cashDay } from "./money.js";

const r1 = (n) => Math.round((+n || 0) * 10) / 10, r2 = (n) => Math.round((+n || 0) * 100) / 100;
const clone = (x) => (x === undefined ? undefined : JSON.parse(JSON.stringify(x)));
const J = (x) => JSON.stringify(x === undefined ? null : x);
const isObj = (x) => !!x && typeof x === "object" && !Array.isArray(x);
const fail = (why) => { const e = new Error(why); e.why = why; throw e; };
const DATE = /^\d{4}-\d{2}-\d{2}$/;

// ---------------------------------------------------------------- 设置清单：能看、能改的都在这一张表里
const pref = (k, dflt) => ({ get: (S) => (S.prefs[k] === undefined ? dflt : S.prefs[k]), set: (S, v) => { S.prefs = { ...S.prefs, [k]: v }; } });
const prof = (k, dflt) => ({ get: (S) => ((S.profile || {})[k] === undefined ? dflt : S.profile[k]), set: (S, v) => { S.profile = { ...(S.profile || {}), [k]: v }; } });
const life = (k) => ({ get: (S) => !!(S.life || {})[k], set: (S, v) => { S.life = { ...(S.life || {}), [k]: v }; } });
const time = (k) => ({ get: (S) => { const h = mealTimes(S)[k], H = Math.floor(h), M = Math.round((h - H) * 60); return `${String(H).padStart(2, "0")}:${String(M).padStart(2, "0")}`; }, set: (S, v) => { S.prefs = { ...S.prefs, times: { ...mealTimes(S), [k]: hm(v) } }; } });
const mode = (k) => ({ get: (S) => S.prefs.modes[k], set: (S, v, d) => { S.prefs = { ...S.prefs, modes: { ...S.prefs.modes, [k]: v } }; const x = S.days[d]; if (x && !(x.plan && x.plan.meals[k].some((i) => i.done))) x.modes = { ...x.modes, [k]: v }; } });
const MODES = { out: "在外面吃（食堂、外卖）", cold: "不开火", cook: "自己做" };
const bmi = (S) => { const p = S.profile; return p && p.height > 0 ? p.weight / Math.pow(p.height / 100, 2) : 22; };
const named = (key, auto) => ({
  get: (S) => dailyPrefs(S)[key].map((x) => x.n),
  set: (S, v) => { const old = dailyPrefs(S)[key]; S.prefs = { ...S.prefs, [key]: v.map((n, i) => old.find((x) => x.n === n) || auto.find((x) => x.n === n) || { id: `a${Date.now().toString(36)}${i}`, n }) }; } });
// t: num 数字 / bool 开关 / enum 选一个 / time 几点 / list 一串名字；re = 改了要重新排今天（还没吃的时候）
export const SETS = [
  { k: "goal", n: "目标", t: "enum", o: Object.fromEntries(Object.entries(GOALS).map(([k, g]) => [k, g.n])), re: 1, ...prof("goal", "keep"), chk: (S, v) => v === "cut" && bmi(S) < 18.5 && "用户现在偏瘦，不适合减脂" },
  { k: "activity", n: "平时活动量", t: "enum", o: Object.fromEntries(ACTIVITY.map((a) => [String(a.v), `${a.n}：${a.d}`])), re: 1, get: (S) => String((S.profile || {}).activity || 1.375), set: (S, v) => { S.profile = { ...(S.profile || {}), activity: +v }; } },
  { k: "plan", n: "饮食计划", t: "enum", o: Object.fromEntries(PLANS.filter((p) => !p.edit && p.id !== "manual" && !p.ai && !p.kai).map((p) => [p.id, `${p.n}：${p.tag}`])), re: 1, get: (S) => (S.cycle ? S.cycle.id : "steady"), set: (S, v, d, h) => { h.setPlan(S, v); }, chk: (S, v) => v === "if168" && ((S.profile || {}).age < 18 || bmi(S) < 18.5) && "未成年或者偏瘦，不适合断食" },
  { k: "kcal", n: "每天热量自己定（0 是自动算）", t: "num", min: 0, max: 6000, re: 1, get: (S) => +(S.profile || {}).kcalOverride || 0, set: (S, v) => { S.profile = { ...(S.profile || {}), kcalOverride: v || undefined }; }, chk: (S, v) => { const lo = (S.profile || {}).sex === "f" ? 1200 : 1500; return v > 0 && v < lo && `太低了，至少 ${lo} 千卡`; } },
  { k: "protein_per_kg", n: "每公斤体重吃多少克蛋白（0 是按目标自动）", t: "num", min: 0, max: 2.5, re: 1, get: (S) => +(S.profile || {}).proteinPerKg || 0, set: (S, v) => { S.profile = { ...(S.profile || {}), proteinPerKg: v || undefined }; }, chk: (S, v) => v > 0 && v < 0.8 && "太低了，至少 0.8" },
  { k: "month", n: "每月饭钱（元，0 是不按月算）", t: "num", min: 0, max: 10000, re: 1, ...pref("month", 0) },
  { k: "payday", n: "每月几号发生活费", t: "num", min: 1, max: 28, int: 1, ...pref("payday", 1) },
  { k: "budget", n: "每天预算（元；填了每月饭钱就用那个）", t: "num", min: 0, max: 500, re: 1, ...pref("budget", 30) },
  { k: "auto_save", n: "花得快时自动换省钱版", t: "bool", re: 1, get: (S) => S.prefs.autoSave !== false, set: (S, v) => { S.prefs = { ...S.prefs, autoSave: v }; } },
  { k: "snack", n: "要不要加餐", t: "bool", re: 1, ...pref("snack", true) },
  { k: "brunch", n: "周末早午饭合成一顿", t: "bool", re: 1, get: (S) => S.prefs.brunch !== false, set: (S, v) => { S.prefs = { ...S.prefs, brunch: v }; } },
  { k: "time_b", n: "早餐几点", t: "time", min: 5, max: 10, ...time("b") }, { k: "time_l", n: "午餐几点", t: "time", min: 10.5, max: 14.5, ...time("l") }, { k: "time_d", n: "晚餐几点", t: "time", min: 16, max: 21, ...time("d") },
  { k: "mode_b", n: "早餐怎么吃", t: "enum", o: MODES, re: 1, ...mode("b") }, { k: "mode_l", n: "午餐怎么吃", t: "enum", o: MODES, re: 1, ...mode("l") }, { k: "mode_d", n: "晚餐怎么吃", t: "enum", o: MODES, re: 1, ...mode("d") },
  { k: "per50", n: "食堂称重每 50 克多少钱", t: "num", min: 0.5, max: 20, ...pref("per50", 2.86) }, { k: "rice", n: "食堂米饭一碗多少钱", t: "num", min: 0, max: 10, ...pref("rice", 1) }, { k: "ship", n: "快递要几天到", t: "num", min: 1, max: 15, int: 1, ...pref("ship", 3) },
  { k: "remind", n: "饭点提醒", t: "bool", get: (S) => !!S.prefs.remind, set: (S, v) => { S.prefs = { ...S.prefs, remind: v }; } },
  { k: "skin", n: "排饭时照顾皮肤（少长痘）", t: "bool", re: 1, get: (S) => !!S.prefs.skin, set: (S, v) => { S.prefs = { ...S.prefs, skin: v }; } },
  { k: "away", n: "现在不在学校", t: "bool", re: 1, ...life("away") }, { k: "busy", n: "这周很忙", t: "bool", get: (S, d) => !!((S.life || {}).busyTo && S.life.busyTo >= d), set: (S, v, d) => { S.life = { ...(S.life || {}), busyTo: v ? addDays(d, 6) : "" }; } },
  { k: "water", n: "每天喝水目标（毫升，0 是按指南）", t: "num", min: 0, max: 4000, int: 1, get: (S) => +S.prefs.water || 0, set: pref("water").set, chk: (S, v) => v > 0 && v < 800 && "太少了，至少 800 毫升" },
  { k: "cup", n: "一杯水多少毫升", t: "num", min: 100, max: 1000, int: 1, ...pref("cup", 250) },
  { k: "caf_max", n: "每天咖啡因上限（毫克）", t: "num", min: 50, max: 400, int: 1, ...pref("cafMax", 400) },
  { k: "sleep", n: "几点睡", t: "time", min: 0, max: 24, get: (S) => dailyPrefs(S).sleep, set: pref("sleep").set },
  { k: "supps", n: "补剂清单", t: "list", ...named("supps", [{ id: "whey", n: "蛋白粉" }, { id: "creatine", n: "肌酸" }]) },
  { k: "habits", n: "打卡清单", t: "list", ...named("habits", [{ id: "water", n: "喝够水", auto: "water" }, { id: "protein", n: "吃够蛋白", auto: "protein" }]) },
];
const BODYSETS = [
  { k: "height", n: "身高（厘米）", t: "num", min: 120, max: 230, re: 1, ...prof("height", 170) }, { k: "age", n: "年龄", t: "num", min: 12, max: 90, int: 1, re: 1, ...prof("age", 18) },
  { k: "sex", n: "性别", t: "enum", o: { m: "男", f: "女" }, re: 1, ...prof("sex", "m") },
];
export function setValue(x, v) { // 不管 AI 怎么写，变成能存的值；不对就说为什么
  if (x.t === "bool") { if (typeof v === "boolean") return v; const s = String(v).toLowerCase(); if (["on", "true", "1", "开"].includes(s)) return true; if (["off", "false", "0", "关"].includes(s)) return false; fail(`${x.n}要写 on 或 off`); }
  if (x.t === "num") { const n = Number(v); if (!Number.isFinite(n) || n < x.min || n > x.max) fail(`${x.n}要在 ${x.min} 到 ${x.max} 之间`); return x.int ? Math.round(n) : r2(n); }
  if (x.t === "time") { const h = hm(v); if (h == null || h < x.min || h > x.max || h >= 24) fail(`${x.n}的时间不对`); return String(v).padStart(5, "0"); }
  if (x.t === "list") { if (!Array.isArray(v) || v.length > 20) fail(`${x.n}要写成一串名字`); return [...new Set(v.map((s) => String(s).trim().slice(0, 12)).filter(Boolean))]; }
  const s = String(v); if (x.o[s] != null) return s; const hit = Object.entries(x.o).find(([, n]) => n === s || n.split("：")[0] === s); if (hit) return hit[0]; fail(`${x.n}只能选：${Object.values(x.o).join("、")}`);
}
const setsOf = (body) => (body ? SETS.concat(BODYSETS) : SETS);

// ---------------------------------------------------------------- 比出改了什么，撤回的时候照着放回去
const KEYED = { custom: (x) => x.id, weights: (x) => x.d, says: (x) => x.t };
const SKIP = new Set(["tierCache", "optCache", "pv", "ai.key"]);
function diff(a, b, path, out) {
  if (J(a) === J(b)) return out;
  const top = path.length === 1 ? path[0] : "";
  if (KEYED[top]) {
    const A = new Map((a || []).map((x) => [KEYED[top](x), x])), B = new Map((b || []).map((x) => [KEYED[top](x), x]));
    for (const k of new Set([...A.keys(), ...B.keys()])) if (J(A.get(k)) !== J(B.get(k))) out.push({ p: path, k, a: A.get(k), b: B.get(k), ...(a == null ? { none: 1 } : {}) });
    return out;
  }
  if (isObj(a) && isObj(b)) { for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) if (!SKIP.has(k)) diff(a[k], b[k], [...path, k], out); return out; }
  // 只是在后面加了几样：记下加了什么，撤回只拿走这几样
  if (Array.isArray(b) && (Array.isArray(a) || a == null) && b.length > (a || []).length && J(b.slice(0, (a || []).length)) === J(a || [])) { out.push({ p: path, add: b.slice((a || []).length), none: a == null }); return out; }
  if (path[0] === "stock" && path.length === 2) { out.push({ p: path, by: r2((+b || 0) - (+a || 0)), none: a == null }); return out; }
  out.push({ p: path, a, b }); return out;
}
// 跟着变的那些：后来又变了就算了，不用拦着整条撤回
const soft = (p, tag) => p[0] === "taste" || p[0] === "learn" || p[0] === "buys" || (p[0] === "days" && (tag.set || (p.length >= 3 && ["src", "T", "ai", "auto", "tip", "ok", "picked", "tier", "modes", "trainDelta"].includes(p[2])) || (tag.slot && p[3] === "meals" && p[4] !== tag.slot)));
function at(S, p, make) { let o = S; for (const k of p) { if (o[k] == null) { if (!make) return undefined; o[k] = {}; } o = o[k]; } return o; }
function undo(S, patch) {
  const list = patch.list || [], tag = patch.tag || {}; const N = clone(S);
  for (const c of list) {
    const own = at(N, c.p.slice(0, -1), true), k = c.p[c.p.length - 1], ok = soft(c.p, tag);
    if (c.k !== undefined) {
      const f = KEYED[c.p[0]], arr = N[c.p[0]] || [], cur = arr.find((x) => f(x) === c.k);
      if (J(cur) !== J(c.b)) { if (ok) continue; return null; }
      const rest = arr.filter((x) => f(x) !== c.k); if (c.a) rest.push(c.a); if (c.p[0] === "weights") rest.sort((x, y) => (x.d < y.d ? -1 : 1)); if (c.none && !rest.length) delete N[c.p[0]]; else N[c.p[0]] = rest;
    } else if (c.add) {
      const arr = Array.isArray(own[k]) ? own[k].slice() : []; let miss = false;
      for (const x of c.add) { const i = arr.map(J).lastIndexOf(J(x)); if (i < 0) miss = true; else arr.splice(i, 1); }
      if (miss) { if (ok) continue; return null; }
      if (c.none && !arr.length) delete own[k]; else own[k] = arr;
    } else if (c.by !== undefined) { const v = r2((+own[k] || 0) - c.by); if (c.none && v <= 0) delete own[k]; else own[k] = Math.max(0, v); }
    else { if (J(own[k]) !== J(c.b)) { if (ok) continue; return null; } if (c.a === undefined) delete own[k]; else own[k] = c.a; }
  }
  return N;
}

export function aiLinkApi(h) {
  const { norm, home, ctx, replan, rebalance, api } = h;
  // 引擎里的动作会先复制一份再改，改完把结果放回这一份
  const call = (S, name, ...a) => { const n = api[name](S, ...a).S; for (const k of Object.keys(S)) if (!(k in n)) delete S[k]; Object.assign(S, n); };
  const day0 = (S, d) => { const x = dayOf(S, d); if (!x.plan) replan(S, d, false); return dayOf(S, d); };
  const take = (S, it) => { if ((S.stock[it.id] || 0) >= it.qty * 0.5) { S.stock[it.id] = Math.max(0, r1(S.stock[it.id] - it.qty)); it.stk = 1; } };
  const back = (S, it) => { if (it.stk) { S.stock[it.id] = r1((S.stock[it.id] || 0) + it.qty); delete it.stk; } };
  // AI 带来的新东西：编号跟着这一条的编号走，再做一遍也是同一个
  const news = (S, b, act) => (b.news || []).map((x, i) => { const id = `${x.keep ? "u" : "q"}ai${String(act).replace(/[^a-z0-9]/gi, "").slice(0, 10).toLowerCase()}${i}`;
    const f = { id, n: String(x.n).slice(0, 24), u: String(x.u || "份").slice(0, 6), c: x.keep ? x.c || "other" : "other", r: x.keep ? x.r || "meal" : "manual", k: r1(x.k), p: r1(x.p), f: r1(x.f), cb: r1(x.cb), $: r2(x.$), na: Math.round(+x.na || 0), fb: r1(x.fb), st: x.keep ? 0.5 : 1, mx: x.keep ? 3 : 1, on: !!x.keep, ...(x.keep ? { ck: 0, s: "bld", out: !!x.out } : {}) };
    S.custom = S.custom.filter((y) => y.id !== id).concat([f]); return id; });
  const DO = {
    meal: (S, today, b, act) => {
      const d = b.date, s = b.slot; if (!DATE.test(d) || !SLOTS.includes(s)) fail("哪一天哪一顿没写对");
      const day = day0(S, d), ids = news(S, b, act), all = Object.fromEntries(allFoods(S).map((f) => [f.id, f])); let ate = false;
      const idOf = (x) => { const id = x.new != null ? ids[x.new] : x.id; if (!all[id]) fail("有一样食物已经不在食物库里了"); return id; };
      if (b.plan) { call(S, "eatSlot", d, s); ate = true; }
      let m = day.plan.meals[s];
      if (b.instead) m = m.filter((x) => x.done);
      for (const id of b.drop || []) { const i = m.findIndex((x) => x.id === id); if (i < 0) fail(`这一顿里没有「${(all[id] || {}).n || id}」了`); back(S, m[i]); m.splice(i, 1); }
      for (const c of b.set || []) { const it = m.find((x) => x.id === c.id); if (!it) fail(`这一顿里没有「${(all[c.id] || {}).n || c.id}」了`);
        if (c.qty > 0 && c.qty !== it.qty) { const was = !!it.stk; back(S, it); it.qty = r2(c.qty); if (was) take(S, it); }
        if (c.done === true && !it.done) { it.done = true; take(S, it); ate = true; } else if (c.done === false && it.done) { it.done = false; back(S, it); } }
      for (const x of b.add || []) { const it = { id: idOf(x), qty: r2(x.qty) || 1, done: !!x.done }; const hit = !it.done && m.find((y) => y.id === it.id && !y.done); if (it.done) { const w = m.findIndex((y) => y.id === it.id && !y.done); if (w >= 0) m.splice(w, 1); take(S, it); ate = true; } if (hit) hit.qty = r2(hit.qty + it.qty); else m.push(it); }
      day.plan.meals[s] = m;
      if (b.cost != null) call(S, "actualCost", d, s, b.cost);
      if (d === today && ate && s !== "s") rebalance(S, d, s);
    },
    skip: (S, today, b) => { const day = day0(S, b.date); day.plan.meals[b.slot] = day.plan.meals[b.slot].filter((x) => x.done); day.skipped = [...new Set([...(day.skipped || []), b.slot])]; if (b.date === today) rebalance(S, b.date, b.slot); },
    // AI 自己排的一整天：菜和分量照它的，吃过的不动
    day: (S, today, b, act) => {
      if (b.date < today) fail("过去的日子不能重新排"); const day = day0(S, b.date), ids = news(S, b, act), all = Object.fromEntries(allFoods(S).map((f) => [f.id, f]));
      for (const s of SLOTS) { if (!b.meals[s]) continue; const keep = day.plan.meals[s].filter((x) => x.done);
        day.plan.meals[s] = keep.concat(b.meals[s].map((x) => { const id = x.new != null ? ids[x.new] : x.id; if (!all[id]) fail("有一样食物已经不在食物库里了"); return { id, qty: r2(x.qty) || 1, done: false }; }).filter((x) => !keep.some((y) => y.id === x.id))); }
      day.src = "ai"; day.ok = true; day.auto = ""; day.skipped = (day.skipped || []).filter((s) => !(b.meals[s] || []).length); day.ai = { t: b.titles || {}, why: {}, tip: String(b.tip || "").slice(0, 80), at: Date.now() };
    },
    replan: (S, today, b) => { if (b.date < today) fail("过去的日子不能重新排"); const day = day0(S, b.date); if (b.how) { call(S, "tiers", b.date); if (!(S.tierCache && S.tierCache.plans[b.how])) fail("这一档现在排不出来"); call(S, "pickTier", b.date, b.how); } else { delete day.ai; replan(S, b.date, true); } },
    nodish: (S, today, b) => { const day = day0(S, b.date), i = day.plan.meals[b.slot].findIndex((x) => x.id === b.id && !x.done); if (i < 0) fail("这一顿里没有这样，或者已经吃了"); call(S, "noDish", b.date, b.slot, i); },
    flag: (S, today, b) => { if (b.date < today) fail("过去的日子改不了"); day0(S, b.date); call(S, "setFlag", b.date, b.key, b.value); if (b.key === "train" && b.date === today) { const x = dayOf(S, today); if (!planItems(x.plan, true).length && !x.ai) replan(S, today, false); } },
    water: (S, today, b) => { const day = dayOf(S, b.date), a = Array.isArray(day.water) ? day.water.slice() : []; const one = { t: hm(b.time) != null ? b.time : "", ml: Math.round(b.ml) }; day.water = b.total ? (one.ml > 0 ? [one] : []) : a.concat([one]); },
    caf: (S, today, b) => { const day = dayOf(S, b.date), a = Array.isArray(day.caf) ? day.caf.slice() : []; day.caf = b.clear ? [] : a.concat([{ t: hm(b.time) != null ? b.time : "", mg: Math.round(b.mg), n: String(b.name || "咖啡因").slice(0, 16) }]); },
    supp: (S, today, b) => { const s = dailyPrefs(S).supps.find((x) => x.id === b.id); if (!s) fail("补剂清单里没有这样"); if (b.id === "whey") { day0(S, b.date); call(S, "wheyAdd", b.date, b.on === false ? -(b.qty || 1) : b.qty || 1); return; } const day = dayOf(S, b.date); day.supp = { ...(day.supp || {}) }; if (b.on === false) delete day.supp[b.id]; else day.supp[b.id] = true; },
    habit: (S, today, b) => { const x = dailyPrefs(S).habits.find((y) => y.id === b.id); if (!x) fail("打卡清单里没有这一项"); if (x.auto) fail("这一项是自动打勾的"); const day = dayOf(S, b.date); day.habit = { ...(day.habit || {}) }; if (b.on === false) delete day.habit[b.id]; else day.habit[b.id] = true; },
    mood: (S, today, b) => { dayOf(S, b.date).mood = { v: b.v, tags: (b.tags || []).slice(0, 6).map(String), at: Math.floor(Date.now() / 1000) }; },
    weight: (S, today, b) => { if (!(b.kg >= 25 && b.kg <= 250)) fail("体重不对"); S.weights = S.weights.filter((w) => w.d !== b.date).concat([{ d: b.date, kg: r1(b.kg), at: Math.floor(Date.now() / 1000) }]).sort((x, y) => (x.d < y.d ? -1 : 1)); if (S.profile) S.profile = { ...S.profile, weight: S.weights[S.weights.length - 1].kg }; },
    say: (S, today, b) => { for (const t of b.del || []) S.says = (S.says || []).filter((x) => x.t !== t); for (const t of b.add || []) { const y = String(t).trim().slice(0, 60); if (y) S.says = [...(S.says || []).filter((x) => x.t !== y), { t: y, d: today }].slice(-20); } if ((b.forget || []).length) { S.taste = { ...(S.taste || {}) }; for (const id of b.forget) delete S.taste[id]; } },
    food: (S, today, b, act) => {
      if (b.news) { news(S, b, act); return; }
      const f = allFoods(S).find((x) => x.id === b.id); if (!f) fail("食物库里没有这样了");
      if (b.del) { if (!S.custom.some((x) => x.id === b.id)) fail("自带的食物不能删，只能关掉"); if (Object.values(S.days).some((x) => x && x.plan && planItems(x.plan).some((i) => i.id === b.id))) fail("以前的记录里用过它，不能删，可以关掉"); S.custom = S.custom.filter((x) => x.id !== b.id); return; }
      const p = {}; for (const k of ["on", "$", "k", "p", "f", "cb", "n"]) if (b.patch[k] !== undefined) p[k] = b.patch[k];
      if (S.custom.some((x) => x.id === b.id)) S.custom = S.custom.map((x) => (x.id === b.id ? { ...x, ...p } : x)); else { delete p.n; S.pantry = { ...S.pantry, [b.id]: { ...(S.pantry[b.id] || {}), ...p } }; }
    },
    stock: (S, today, b) => { if (!allFoods(S).some((x) => x.id === b.id)) fail("食物库里没有这样了"); if (b.set != null) call(S, "setStock", b.id, b.set); else if (b.add > 0) { if (b.total > 0) S.buys = [...(S.buys || []), { d: today, amt: r1(b.total), id: b.id }]; S.stock[b.id] = r1((S.stock[b.id] || 0) + b.add); const p = { on: true, ...(b.total > 0 ? { $: r2(b.total / b.add) } : {}) }; if (S.custom.some((x) => x.id === b.id)) S.custom = S.custom.map((x) => (x.id === b.id ? { ...x, ...p } : x)); else S.pantry = { ...S.pantry, [b.id]: { ...(S.pantry[b.id] || {}), ...p } }; }
      if (b.exp !== undefined) { S.exp = { ...(S.exp || {}) }; if (b.exp) S.exp[b.id] = b.exp; else delete S.exp[b.id]; } },
    setting: (S, today, b, act, can) => { const x = setsOf(can && can.body).find((y) => y.k === b.key); if (!x) fail("没有这一项设置，更新饭票再试"); const v = setValue(x, b.value), bad = x.chk && x.chk(S, v); if (bad) fail(bad); x.set(S, v, today, { setPlan: (T, id) => { T.cycle = makeCycle(T, id); } }); if (x.re) { const t = S.days[today]; if (t && t.plan && !planItems(t.plan, true).length) { t.plan = null; delete t.ai; } } },
  };
  // 哪个开关管哪一种
  const NEED = { meal: "note", skip: "note", water: "note", caf: "note", supp: "note", habit: "note", mood: "note", weight: "note", day: "plan", replan: "plan", nodish: "plan", flag: "plan", say: "plan", food: "plan", stock: "plan", setting: "set" };
  const WHY = { note: "用户关掉了「帮我记」", plan: "用户关掉了「排饭和食物」", set: "用户关掉了「改设置」" };
  return {
    // 照做一样。can：手机上的开关
    aiDo: (S, today, kind, b, act, can) => {
      S = norm(S); home(S, today); const a = clone(S);
      try {
        if (!DO[kind]) fail("这一样现在的版本还不会做，更新饭票再试"); if (!(can || {})[NEED[kind]]) fail(WHY[NEED[kind]]);
        if (b.date !== undefined && !DATE.test(b.date)) fail("日期不对");
        // 引擎里有几个动作自己会先复制一份再改：这里要的是改同一份
        DO[kind](S, today, b, act, can); const v = home(S, today);
        const list = diff(a, clone(S), [], []);
        return { S, v, ok: true, why: "", patch: JSON.stringify({ list, tag: { slot: ["meal", "skip"].includes(kind) ? b.slot : "", set: kind === "setting" ? 1 : 0 } }) };
      } catch (e) { return { S: a, v: home(clone(a), today), ok: false, why: e.why || "做不了", patch: "" }; }
    },
    aiUndo: (S, today, patch) => { S = norm(S); const n = undo(S, JSON.parse(patch)); if (!n) return { S, v: null, ok: false }; const N = norm(n); return { S: N, v: home(N, today), ok: true }; },
    // 给服务器的那一份。extra：手机界面那边的设置（首页样式、配色这些），一起放进清单
    aiSnap: (S0, today, can, extra, tz) => {
      const S = norm(clone(S0)), v = home(S, today), { byId } = ctx(S, today), P = dailyPrefs(S), o = { app: "fanpiao", v: 1, tz, can };
      const it = (x) => ({ id: x.id, name: x.n, qty: x.qty, unit: x.u, kcal: x.kcal, protein: x.p, yuan: x.cost, eaten: x.done });
      const tot = (t) => ({ kcal: t.kcal, protein: t.p, fat: t.f, carb: t.cb, yuan: r1(t.cost) });
      const view = (w) => ({ date: w.date, goal: { kcal: w.T.kcal, protein: w.T.protein, fat: w.T.fat, carb: w.T.carb }, eaten: tot(w.eaten), planned: tot(w.planned), planned_by: w.src === "ai" ? "AI" : "饭票", tip: (w.ai && w.ai.tip) || undefined,
        meals: w.meals.map((m) => ({ meal: m.name, slot: m.slot, how: m.mode || undefined, title: m.title || undefined, skipped: (w.skipped || []).includes(m.slot) || undefined, items: m.items.map(it) })) });
      o.foods = allFoods(S).filter((f) => f.r !== "manual").map((f) => [f.id, f.n, f.u, r2(f.$), r1(f.k), r1(f.p), r1(f.f), r1(f.cb), f.on ? 1 : 0, f.custom ? 1 : 0]);
      o.supps = P.supps.map((x) => [x.id, x.n]); o.habits = P.habits.map((x) => [x.id, x.n, x.auto ? 1 : 0]); o.cup = P.cup;
      if (can.set) o.settings = setsOf(can.body).map((x) => ({ k: x.k, n: x.n, t: x.t, v: x.get(S, today), min: x.min, max: x.max, o: x.o })).concat(extra || []);
      if (can.food) {
        const T = addDays(today, 1), has = S.days[T] && S.days[T].plan, days = [];
        for (let i = 60; i >= 0; i--) { const d = addDays(today, -i), x = S.days[d]; if (!x) continue; const e = x.plan ? planItems(x.plan, true) : []; const w = (Array.isArray(x.water) ? x.water : []).reduce((a, y) => a + (+y.ml || 0), 0), c = (Array.isArray(x.caf) ? x.caf : []).reduce((a, y) => a + (+y.mg || 0), 0); if (!e.length && !w && !c) continue;
          const t = sumItems(e, (id) => byId[id]); days.push({ date: d, kcal: Math.round(t.kcal), protein: r1(t.p), yuan: r1(cashDay(S, x, byId)), protein_goal: x.T ? x.T.protein : undefined, meals: Object.fromEntries(SLOTS.filter((s) => x.plan && x.plan.meals[s].some((y) => y.done)).map((s) => [SLOT_NAME[s], x.plan.meals[s].filter((y) => y.done).map((y) => [y.id, (byId[y.id] || {}).n || "?", y.qty])])), water_ml: Math.round(w), caffeine_mg: Math.round(c) }); }
        const says = api.says(S), st = api.stock(S), X = v.x;
        o.food = { today: view(v), tomorrow: has ? view(home(clone(S), T)) : null, days, money: { month_budget: v.money.month || 0, today_can_spend: v.money.can, left_this_month: v.money.leftMoney, days_left: v.money.left, state: v.money.state },
          drink: { water_ml: X.water.ml, water_goal: X.water.goal, caffeine_mg: X.caf.mg, caffeine_max: X.caf.max, last_coffee_before: X.caf.cut }, supplements: X.supp.items.map((s) => ({ name: s.n, done: s.done })), habits: X.habits.map((s) => ({ name: s.n, done: s.done, streak: s.streak })),
          stock: st.items.map((x) => ({ id: x.id, name: x.n, left: x.left, unit: x.u, days: x.days, expires_in: x.exp == null ? undefined : x.exp, expires: x.expD || undefined })), taste: { says: says.says.map((x) => x.t), likes: says.likes.map((x) => x.n), dislikes: says.dislikes.map((x) => x.n), canteen_none: says.none.map((x) => x.n) }, flags: v.flags, streak: v.streak };
      }
      if (can.body) { const p = S.profile || {}; o.body = { profile: { sex: p.sex === "f" ? "女" : "男", age: p.age, height_cm: p.height, weight_kg: p.weight }, weights: S.weights.slice(-120).map((w) => ({ date: w.d, kg: w.kg })), mood: Object.keys(S.days).sort().slice(-60).filter((d) => S.days[d].mood && S.days[d].mood.v).map((d) => ({ date: d, value: S.days[d].mood.v, tags: S.days[d].mood.tags || [] })) }; }
      return { text: JSON.stringify(o) };
    },
  };
}
