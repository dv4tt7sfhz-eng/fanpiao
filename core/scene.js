import { skinOf } from "./skin.js";
// 4.5 场景引擎：不同钟点、不同日子打开饭票，给不同的一套页面。
// 这里只算数和判断「现在是哪个场景」，页面长什么样由 iPhone 那边画。
import { dateStr, addDays, dayOf } from "../www/js/store.js";
import { sumItems, planItems, SLOTS, SLOT_NAME } from "../www/js/nutrition.js";
import { makePlan } from "../www/js/planner.js";

const pad = (n) => String(n).padStart(2, "0");
const between = (a, b) => Math.round((Date.parse(b + "T12:00:00") - Date.parse(a + "T12:00:00")) / 864e5);
const clone = (meals) => Object.fromEntries(SLOTS.map((s) => [s, (meals[s] || []).map((it) => ({ ...it }))]));
const emptyMeals = () => ({ b: [], l: [], d: [], s: [] });

// 一顿饭在几点以后还没记，就算「漏记了」；几点开始算「这一顿」
const END = { b: 10.5, l: 14, d: 20.5 };
const WIN = [["b", 4, 10.5], ["l", 10.5, 14], ["s", 14, 16.5], ["d", 16.5, 20.5]];
// 自己设的三餐开始时间（小时，可以有半点）；没设就是 7 / 12 / 18
export function mealTimes(S) {
  const t = (S.prefs && S.prefs.times) || {};
  const c = (v, lo, hi, dft) => { const x = +v; return Number.isFinite(x) && x > 0 ? Math.min(hi, Math.max(lo, x)) : dft; };
  return { b: c(t.b, 5, 10, 7), l: c(t.l, 10.5, 14.5, 12), d: c(t.d, 16, 21, 18) };
}
// 吃了别的、没记具体是什么：按这一顿常见的量估
const EST = { b: [380, 550, 750], l: [550, 800, 1100], d: [550, 800, 1100], s: [150, 280, 450] };
const SIZE_N = ["吃得少", "正常一份", "吃得多"];
// 食堂称重：每 100 克大概多少
const WEIGH = { meat: { k: 210, p: 19, f: 14, cb: 3, n: "肉菜" }, mix: { k: 150, p: 10, f: 9, cb: 8, n: "荤素" }, veg: { k: 90, p: 3, f: 6, cb: 7, n: "素菜" } };
const FEAST_EAT = [[700, 30], [1000, 40], [1400, 50]];

export function sceneApi(h) {
  const { ctx, replan, rebalance, home, norm, r1, qtyText, MODE_S, stockView, weekOf } = h;

  // ---------- 钱 ----------
  // 这一顿 / 这一天现花了多少（柜子里拿的不算，买的时候已经算过了）
  function cashOf(items, byId, S, planned) {
    let c = 0;
    for (const it of items) {
      const f = byId[it.id]; if (!f) continue;
      if (planned ? (S.stock[it.id] || 0) > 0 : it.stk) continue;
      c += (f.$ || 0) * it.qty;
    }
    return c;
  }
  const cashDay = (S, day, byId) => (day && day.plan ? cashOf(planItems(day.plan, true), byId, S, false) : 0);

  function cycleOf(d, payday) {
    const [y, m, dd] = d.split("-").map(Number);
    const pd = Math.min(28, Math.max(1, payday | 0 || 1));
    let sy = y, sm = m;
    if (dd < pd) { sm -= 1; if (sm < 1) { sm = 12; sy -= 1; } }
    let ey = sy, em = sm + 1; if (em > 12) { em = 1; ey += 1; }
    return { start: `${sy}-${pad(sm)}-${pad(pd)}`, end: `${ey}-${pad(em)}-${pad(pd)}` };
  }

  // 每月饭钱 → 今天能花多少。花多了后面每天少一点，省了后面多一点
  function money(S, d) {
    const { byId } = ctx(S, d);
    const month = +S.prefs.month || 0, payday = +S.prefs.payday || 1, daily = +S.prefs.budget || 30;
    const { start, end } = cycleOf(d, payday);
    const total = between(start, end), left = Math.max(1, between(d, end)), elapsed = between(start, d);
    let spent = 0;
    for (let x = start; x < d; x = addDays(x, 1)) spent += cashDay(S, S.days[x], byId);
    for (const b of S.buys || []) if (b.d >= start && b.d <= d) spent += b.amt;
    const todayCash = cashDay(S, S.days[d], byId);
    const avg = month ? month / total : daily;
    const can = month ? Math.max(0, (month - spent) / left) : daily;
    const pace = month && elapsed >= 3 ? spent / (avg * elapsed) : 1;
    const state = !month ? "daily" : can < avg * 0.7 ? "tight" : pace > 1.15 && elapsed >= 5 ? "fast" : left <= 5 && can > avg * 1.2 ? "spare" : "ok";
    return { month, payday, start, end, total, left, elapsed, spent: r1(spent), can: r1(can), avg: r1(avg),
      leftMoney: r1(month ? month - spent - todayCash : 0), todayCash: r1(todayCash), state, isPayday: !!month && d === start };
  }

  // ---------- 排一份（整天，或者只排其中一顿） ----------
  function planVariant(S, d, o) {
    const c = ctx(S, d, true), { day, info, byId } = c, T = o.T || c.T;
    // include：平时没打开、这次也可以用的（比如外卖）；exclude：这次不用的
    let enabled = c.enabled.filter((f) => !(o.exclude && o.exclude.has(f.id)));
    if (o.include) enabled = enabled.concat(c.foods.filter((f) => o.include.includes(f.id) && !f.on));
    const cur = day.plan ? day.plan.meals : emptyMeals();
    const locked = {}, skip = [...info.skip];
    for (const s of SLOTS) locked[s] = cur[s].filter((it) => it.done && byId[it.id]);
    let shareFix = null;
    if (o.slot) {
      // 只排这一顿：别的几顿原样不动
      for (const s of SLOTS) if (s !== o.slot) { locked[s] = cur[s].filter((it) => byId[it.id]); if (!skip.includes(s)) skip.push(s); }
      shareFix = {}; let used = 0;
      for (const s of SLOTS) if (s !== o.slot) { const k = sumItems(locked[s], (id) => byId[id]).kcal / (T.kcal || 1); shareFix[s] = k; used += k; }
      shareFix[o.slot] = Math.max(0.05, 1 - used);
    }
    const stock = S.stock || {};
    const pool = enabled.map((f) => ((stock[f.id] || 0) > 0 ? { ...f, $: 0 } : f));
    const extra = SLOTS.flatMap((s) => locked[s]).map((it) => byId[it.id]).filter(Boolean);
    const plan = makePlan({ skinA: S.prefs.skin ? (f) => skinOf(f).a : null, foods: pool, T, modes: o.modes || day.modes, budget: o.budget, snack: S.prefs.snack, locked, avoid: o.avoid || {},
      seed: o.seed || Date.now(), skip, plate: info.plate, shareFix, extra, runs: o.runs || 4 });
    return plan.meals;
  }

  // 给页面看的一顿饭：每样吃什么、多少、现花多少钱
  function mealView(S, s, items, byId) {
    const lines = items.map((it) => { const f = byId[it.id] || {}; const stk = !it.done && (S.stock[it.id] || 0) > 0;
      return { n: f.n || "（已删除）", qtyText: qtyText(it.qty), u: f.u || "", kcal: Math.round((f.k || 0) * it.qty), p: r1((f.p || 0) * it.qty),
        cash: it.done ? (it.stk ? 0 : r1((f.$ || 0) * it.qty)) : stk ? 0 : r1((f.$ || 0) * it.qty), stk: stk || !!it.stk, done: !!it.done }; });
    return { slot: s, name: SLOT_NAME[s], items: lines, kcal: lines.reduce((a, x) => a + x.kcal, 0), p: r1(lines.reduce((a, x) => a + x.p, 0)), cash: r1(lines.reduce((a, x) => a + x.cash, 0)) };
  }
  function dayView(S, meals, byId) {
    const ms = SLOTS.map((s) => mealView(S, s, meals[s] || [], byId)).filter((m) => m.items.length);
    return { meals: ms, kcal: ms.reduce((a, m) => a + m.kcal, 0), p: r1(ms.reduce((a, m) => a + m.p, 0)), cash: r1(ms.reduce((a, m) => a + m.cash, 0)),
      stockN: ms.reduce((a, m) => a + m.items.filter((x) => x.stk).length, 0) };
  }

  // ---------- 给 iPhone 的接口 ----------
  const api = {
    // 现在是哪个场景。hour：手机上的钟点（小数）；last：上次打开是哪天
    now: (S, d, hour, last) => {
      S = norm(S);
      const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      const { info } = ctx(S, d);
      const m = money(S, d), life = S.life || {}, seen = S.seen || {};
      const eh = hour < 4 ? hour + 24 : hour;
      // 4.5.2：三餐时间可以自己设（我的 → 设置 → 钱和饭点），场景按自己的饭点切
      const tm = mealTimes(S);
      const END = { b: tm.l - 1.5, l: tm.l + 2, d: tm.d + 2.5 };
      const WIN = [["b", 4, END.b], ["l", END.b, END.l], ["s", END.l, Math.max(END.l, tm.d - 1.5)], ["d", tm.d - 1.5, END.d]];
      const plan = day.plan;
      const done = (s) => plan.meals[s].some((it) => it.done);
      const has = (s) => plan.meals[s].length > 0;
      const skipped = new Set([...(day.skipped || []), ...info.skip]);
      const feast = day.feast && !day.feast.done ? day.feast.slot : "";
      const missing = ["b", "l", "d"].filter((s) => eh >= END[s] && has(s) && !done(s) && !skipped.has(s) && s !== feast).slice(-2);
      const busy = !!(life.busyTo && life.busyTo >= d);
      const gap = last ? between(last, d) : 0;
      let key = "meal", slot = "", upcoming = false, startH = 0;
      if (life.away) key = "away";
      else if (gap >= 2 && seen.back !== d) key = "back";
      else if (m.isPayday && seen.payday !== m.start) key = "payday";
      else if (eh >= 23) key = "night";
      else if (feast && eh >= (feast === "l" ? END.b : tm.d - 1.5)) { key = "feast"; slot = feast; }
      else if (missing.length && eh < END.d - 0.5 && !busy) { key = "fill"; slot = missing[0]; }
      else if (busy) key = eh >= END.d - 1 ? "wrap" : "busy";
      else if (!day.ok && eh < END.b + 0.5 && !done("b") && !done("l")) key = day.flags && day.flags.early ? "early" : "plan";
      else if (eh >= END.d - 0.5 || (eh >= tm.d && ["b", "l", "d"].every((s) => done(s) || skipped.has(s) || !has(s)))) key = "wrap";
      else {
        const w = WIN.find(([s, , b]) => eh < b && (s === "s" ? done("l") || skipped.has("l") : !done(s) && !skipped.has(s)));
        if (!w) key = "wrap";
        else { slot = w[0]; startH = w[1]; upcoming = eh < w[1]; key = slot === "s" ? "snack" : slot === feast ? "feast" : "meal"; }
      }
      const wd = new Date(d + "T12:00:00").getDay();
      const byIdW = ctx(S, d).byId;
      let weekCash = 0;
      for (let i = 0; i < 7; i++) { const x = addDays(d, -i); weekCash += cashDay(S, S.days[x], byIdW); }
      for (const b of S.buys || []) if (b.d > addDays(d, -7) && b.d <= d) weekCash += b.amt;
      const ship = +S.prefs.ship || 3;
      const low = stockView(S).items.filter((x) => x.days <= ship + 1).slice(0, 4).map((x) => ({ id: x.id, n: x.n, left: x.left, days: x.days, u: x.u }));
      const prev = (S.days[addDays(d, -1)] || {}).plan;
      return { key, slot, upcoming, startH, missing, money: m, flags: day.flags || {}, feast: day.feast || null, ok: !!day.ok, busy, away: !!life.away,
        gap, sunday: wd === 0, weekCash: r1(weekCash), weekDays: weekOf(S, d), stockLow: low, sameOk: !!(prev && planItems(prev).length), picked: day.picked || {},
        hour: eh, sick: !!(day.flags && day.flags.sick) };
    },

    money: (S, d) => money(norm(S), d),

    // 早上：三个价位各排一份（省钱版、刚好、吃好点），外加「和昨天一样」
    tiers: (S, d) => {
      S = norm(S);
      const { T, byId } = ctx(S, d);
      const m = money(S, d), seed = Date.now();
      // 「刚好」按今天能花的排；省钱版压到它的七成；吃好点多给钱、蛋白多一成
      const base = Math.max(10, Math.min(m.can, m.avg * 1.4));
      S.tierCache = { d, plans: {} };
      const mk = (key, n, budget, extra) => {
        const meals = planVariant(S, d, { budget: r1(budget), seed: seed + key.length * 7919, ...(extra || {}) });
        S.tierCache.plans[key] = meals;
        const v = dayView(S, meals, byId);
        return { key, n, budget: r1(budget), ...v, ok: v.p >= T.protein * 0.95 };
      };
      const even = mk("even", "刚好", base);
      let save = mk("save", "省钱版", Math.max(5, even.cash * 0.7));
      if (save.cash >= even.cash - 0.5) save = mk("save", "省钱版", Math.max(3, even.cash * 0.45));
      // 吃好点：午饭、晚饭点外卖（黄焖鸡、牛肉面这类），不排最便宜的食堂菜
      const day0 = dayOf(S, d);
      const treat = mk("treat", "吃好点", Math.max(base * 1.3, even.cash * 1.6), { modes: { ...day0.modes, l: "out", d: "out" },
        exclude: new Set(["c_rice", "c_meat", "c_veg", "c_weigh"]), include: ["o_beefnoodle", "o_hmj", "o_salad", "o_mlt", "o_gaifan", "o_jianbing"] });
      const tiers = [save, even, treat];
      let same = null;
      const prev = (S.days[addDays(d, -1)] || {}).plan;
      if (prev && planItems(prev).length) {
        const meals = Object.fromEntries(SLOTS.map((s) => [s, prev.meals[s].map((x) => ({ id: x.id, qty: x.qty, done: false }))]));
        S.tierCache.plans.same = meals;
        const v = dayView(S, meals, byId);
        same = { key: "same", n: "和昨天一样", budget: v.cash, ...v, ok: v.p >= T.protein * 0.95 };
      }
      return { S, v: { tiers, same, protein: T.protein, kcal: T.kcal, can: m.can } };
    },
    pickTier: (S, d, key) => {
      S = norm(S); const day = dayOf(S, d);
      const cache = S.tierCache && S.tierCache.d === d ? S.tierCache.plans[key] : null;
      if (key === "keep" || !cache) { if (!day.plan) replan(S, d, false); }
      else {
        const cur = day.plan ? day.plan.meals : emptyMeals();
        const meals = clone(cache);
        // 已经打勾的不动
        for (const s of SLOTS) { const keep = cur[s].filter((x) => x.done); const ids = new Set(keep.map((x) => x.id)); meals[s] = keep.concat(meals[s].filter((x) => !x.done && !ids.has(x.id))); }
        day.plan = { meals }; day.src = "tier"; day.pv = (day.pv || 0) + 1;
      }
      day.ok = true; day.tier = key; delete S.tierCache;
      return { S, v: home(S, d) };
    },

    // 饭点：这一顿给 2–3 个选择（照计划、更省钱、换个吃法）
    mealOpts: (S, d, slot) => {
      S = norm(S);
      const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      const { byId } = ctx(S, d), m = money(S, d);
      const cur = day.plan.meals[slot];
      const others = SLOTS.filter((s) => s !== slot).flatMap((s) => day.plan.meals[s]);
      const otherCash = cashOf(others.filter((x) => !x.done), byId, S, true) + cashOf(others.filter((x) => x.done), byId, S, false);
      const curCash = cashOf(cur, byId, S, true);
      const mode = day.modes[slot] || "cold";
      const alt = slot === "s" ? "" : mode === "out" ? "cold" : "out";
      const seed = Date.now();
      const opts = [];
      if (cur.length) opts.push({ key: "plan", n: "照计划", sub: slot === "s" ? "" : MODE_S[mode] || "", meals: clone({ [slot]: cur }) });
      opts.push({ key: "cheap", n: "更省钱", sub: "同样吃法，少花一点", meals: planVariant(S, d, { slot, budget: r1(otherCash + Math.max(3, curCash * 0.55)), seed, runs: 3 }) });
      opts.push({ key: "alt", n: alt ? (alt === "out" ? "去食堂 / 外卖" : "在宿舍吃") : "换一样", sub: alt ? MODE_S[alt] : "",
        meals: planVariant(S, d, { slot, modes: alt ? { ...day.modes, [slot]: alt } : day.modes, budget: Math.max(m.can, otherCash + 8), seed: seed + 1, runs: 3,
          avoid: { [slot]: new Set(cur.map((x) => x.id)) } }) });
      // 一样的就只留一个
      const sig = (items) => items.map((x) => x.id + ":" + x.qty).sort().join(",");
      const seenSig = new Set(), out = [];
      S.optCache = { d, slot, alt, opts: {} };
      for (const o of opts) {
        const items = o.meals[slot] || [];
        if (!items.length) continue;
        const g = sig(items); if (seenSig.has(g)) continue; seenSig.add(g);
        S.optCache.opts[o.key] = items;
        out.push({ key: o.key, n: o.n, sub: o.sub, meal: mealView(S, slot, items, byId) });
      }
      return { S, v: { slot, mode: MODE_S[mode] || "", opts: out } };
    },
    pickOpt: (S, d, slot, key) => {
      S = norm(S); const day = dayOf(S, d);
      const c = S.optCache && S.optCache.d === d && S.optCache.slot === slot ? S.optCache : null;
      const items = c && c.opts[key];
      if (items) {
        const keep = day.plan.meals[slot].filter((x) => x.done), ids = new Set(keep.map((x) => x.id));
        day.plan.meals[slot] = keep.concat(items.filter((x) => !x.done && !ids.has(x.id)).map((x) => ({ id: x.id, qty: x.qty, done: false })));
        if (key === "alt" && c.alt) day.modes[slot] = c.alt;
      }
      day.picked = { ...(day.picked || {}), [slot]: key };
      delete S.optCache;
      return { S, v: home(S, d) };
    },

    // 照计划吃了：这一顿全部打勾（柜子里的扣掉）
    eatSlot: (S, d, slot) => {
      S = norm(S); const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      for (const it of day.plan.meals[slot]) if (!it.done) {
        it.done = true;
        if ((S.stock[it.id] || 0) >= it.qty * 0.5) { S.stock[it.id] = Math.max(0, r1(S.stock[it.id] - it.qty)); it.stk = 1; }
      }
      return { S, v: home(S, d) };
    },
    // 直接记一样吃了的（柜子里有就从柜子里扣）
    eatFood: (S, d, slot, id, qty) => {
      S = norm(S); const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      const it = { id, qty: +qty || 1, done: true };
      if ((S.stock[id] || 0) >= it.qty * 0.5) { S.stock[id] = Math.max(0, r1(S.stock[id] - it.qty)); it.stk = 1; }
      day.plan.meals[slot].push(it);
      return { S, v: home(S, d) };
    },
    // 吃了别的：只问吃了多少、花了多少，按常见的量估
    eatOther: (S, d, slot, size, cost) => {
      S = norm(S); const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      const k = EST[slot][Math.max(0, Math.min(2, size | 0))];
      day.plan.meals[slot] = day.plan.meals[slot].filter((x) => x.done);
      const id = "q" + Date.now().toString(36);
      S.custom.push({ id, n: `${SLOT_NAME[slot]}（${SIZE_N[size | 0]}，估算）`, u: "份", c: "other", r: "manual", k, p: Math.round((k * 0.17) / 4), f: Math.round((k * 0.32) / 9),
        cb: Math.round((k * 0.51) / 4), $: +cost || 0, na: 0, fb: 0, st: 1, mx: 1, on: false });
      day.plan.meals[slot].push({ id, qty: 1, done: true });
      day.picked = { ...(day.picked || {}), [slot]: "other" };
      // 4.8 习惯记忆：下次补记这一顿，默认就是这次的分量和价钱
      S.learn = { ...(S.learn || {}) };
      S.learn.cost = { ...(S.learn.cost || {}), [slot]: +cost || 0 };
      S.learn.size = { ...(S.learn.size || {}), [slot]: size | 0 };
      rebalance(S, d, slot);
      return { S, v: home(S, d) };
    },
    // 食堂称重：刷了多少钱 → 大概多少克 → 多少蛋白
    eatWeigh: (S, d, slot, yuan, kind, rice) => {
      S = norm(S); const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      const per50 = +S.prefs.per50 || 2.86, g = (yuan / per50) * 50, W = WEIGH[kind] || WEIGH.mix;
      S.learn = { ...(S.learn || {}), weigh: { yuan: +yuan, kind, rice: rice | 0 } };
      day.plan.meals[slot] = day.plan.meals[slot].filter((x) => x.done);
      const t = Date.now().toString(36);
      S.custom.push({ id: "q" + t, n: `食堂称重·${W.n} ${Math.round(g)} 克`, u: "份", c: "other", r: "manual", k: Math.round((W.k * g) / 100), p: r1((W.p * g) / 100),
        f: r1((W.f * g) / 100), cb: r1((W.cb * g) / 100), $: r1(yuan), na: Math.round(g * 4), fb: r1(g / 100), st: 1, mx: 1, on: false });
      day.plan.meals[slot].push({ id: "q" + t, qty: 1, done: true });
      const n = rice | 0;
      if (n > 0) {
        S.custom.push({ id: "r" + t, n: `米饭 ${n} 碗`, u: "份", c: "other", r: "manual", k: 230 * n, p: 4.5 * n, f: 0.5 * n, cb: 51 * n, $: (S.prefs.rice == null ? 1 : +S.prefs.rice) * n, na: 0, fb: 0.5 * n, st: 1, mx: 1, on: false });
        day.plan.meals[slot].push({ id: "r" + t, qty: 1, done: true });
      }
      day.picked = { ...(day.picked || {}), [slot]: "weigh" };
      rebalance(S, d, slot);
      return { S, v: home(S, d) };
    },
    // 没吃：这一顿的量分给后面
    skipMeal: (S, d, slot) => {
      S = norm(S); const day = dayOf(S, d); if (!day.plan) replan(S, d, false);
      day.plan.meals[slot] = day.plan.meals[slot].filter((x) => x.done);
      day.skipped = [...new Set([...(day.skipped || []), slot])];
      rebalance(S, d, slot);
      return { S, v: home(S, d) };
    },

    // 今天不一样：要练、赶早八、不舒服、有饭局
    setFlag: (S, d, key, val) => {
      S = norm(S); const day = dayOf(S, d);
      day.flags = { ...(day.flags || {}) };
      if (key === "feast") {
        if (val) { day.feast = { slot: val, done: false }; if (day.plan) day.plan.meals[val] = day.plan.meals[val].filter((x) => x.done); }
        else delete day.feast;
        replan(S, d, false);
      } else if (key === "early") {
        day.flags.early = !!val;
        if (val) { day.modes.b = "cold"; if (!day.plan) replan(S, d, false); if (!day.plan.meals.b.some((x) => x.done)) day.plan.meals.b = planVariant(S, d, { slot: "b", modes: { ...day.modes, b: "cold" }, runs: 3 }).b; }
      } else day.flags[key] = val;
      return { S, v: home(S, d) };
    },
    feastDone: (S, d, size, cost) => {
      S = norm(S); const day = dayOf(S, d); if (!day.feast) return { S, v: home(S, d) };
      const [k, p] = FEAST_EAT[Math.max(0, Math.min(2, size | 0))], s = day.feast.slot;
      const id = "q" + Date.now().toString(36);
      S.custom.push({ id, n: `饭局（${SIZE_N[size | 0]}，估算）`, u: "顿", c: "other", r: "manual", k, p, f: Math.round((k * 0.38) / 9), cb: Math.round((k * 0.42) / 4), $: +cost || 0, na: 0, fb: 0, st: 1, mx: 1, on: false });
      day.plan.meals[s] = day.plan.meals[s].filter((x) => x.done).concat([{ id, qty: 1, done: true }]);
      day.feast.done = true;
      rebalance(S, d, s);
      return { S, v: home(S, d) };
    },
    // 不在学校、这周很忙
    setLife: (S, d, patch) => { S = norm(S); S.life = { ...(S.life || {}), ...patch }; return { S, v: home(S, d) }; },
    // 欢迎回来、发生活费：看过一次就不再出现
    seen: (S, d, key) => { S = norm(S); const m = money(S, d); S.seen = { ...(S.seen || {}), [key]: key === "payday" ? m.start : d }; return { S, v: home(S, d) }; },

    // 晚上：问明天的情况，先把明天排好
    tomorrow: (S, d, flags) => {
      S = norm(S); const t = addDays(d, 1), day = dayOf(S, t);
      const f = flags || {};
      day.flags = { ...(day.flags || {}), ...(f.train !== undefined ? { train: f.train } : {}), ...(f.early !== undefined ? { early: !!f.early } : {}) };
      if (f.early) day.modes.b = "cold";
      if (f.feast) day.feast = { slot: f.feast, done: false }; else if (f.feast === "") delete day.feast;
      if (!day.plan || !planItems(day.plan, true).length) replan(S, t, true);
      return { S, v: home(S, t) };
    },
    okDay: (S, d) => { S = norm(S); const day = dayOf(S, d); day.ok = true; return { S, v: home(S, d) }; },

    // 发生活费那天：这个月先囤什么（按每元蛋白排，算上快递几天到）
    monthPlan: (S, d) => {
      S = norm(S); const { byId, T } = ctx(S, d); const m = money(S, d);
      const st = stockView(S).items, inStock = new Set(st.map((x) => x.id));
      const ship = +S.prefs.ship || 3;
      const buy = [];
      for (const x of st) if (x.days <= 10) { const f = byId[x.id]; if (!f || !(f.$ > 0)) continue;
        const n = Math.min(30, Math.max(1, Math.ceil((x.daily || f.st || 1) * 10 - x.left)));
        buy.push({ id: x.id, n: f.n, u: f.u, qty: n, price: f.$, cost: r1(n * f.$), gpy: r1((f.p || 0) / f.$), why: `还够 ${x.days} 天` }); }
      const best = Object.values(byId).filter((f) => f.on && !inStock.has(f.id) && f.r !== "manual" && (f.$ || 0) > 0 && (f.p || 0) >= 5 && !f.out)
        .map((f) => ({ f, gpy: (f.p || 0) / f.$ })).sort((a, b) => b.gpy - a.gpy).slice(0, 3);
      for (const { f, gpy } of best) buy.push({ id: f.id, n: f.n, u: f.u, qty: 7 * (f.st || 1), price: f.$, cost: r1(7 * (f.st || 1) * f.$), gpy: r1(gpy), why: "每元蛋白排得靠前" });
      const total = r1(buy.reduce((a, x) => a + x.cost, 0));
      return { money: m, buy, total, ship, protein: T.protein };
    },

    // 截图用：今天还什么都没吃、还没定方案
    demoMorning: (S) => { S = norm(S); const d = dateStr(); const day = dayOf(S, d); day.plan = null; day.ok = false; delete day.flags; delete day.feast;
      S.prefs.month = S.prefs.month || 900; S.prefs.payday = S.prefs.payday || 1; replan(S, d, false); return { S }; },
    demoMoney: (S) => { S = norm(S); S.prefs.month = 900; S.prefs.payday = 1; S.prefs.ship = 3; const d = dateStr();
      S.buys = [{ d: addDays(d, -3), amt: 36 }];
      // 让这个月花的钱看起来像真的：大约按每天 ¥29 花到昨天
      const m = money(S, d), want = 29 * m.elapsed - m.spent;
      if (want > 0) S.buys.unshift({ d: m.start, amt: r1(want) });
      return { S }; },
  };
  return api;
}
