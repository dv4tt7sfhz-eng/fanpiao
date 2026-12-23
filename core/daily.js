// 5.4 每天的小事：喝水、咖啡因、补剂（蛋白粉算进今天的蛋白）、心情、习惯打卡、手表活动千卡、导出全部数据。
// 都存在 S.days[日期] 里（water / caf / supp / mood / habit），设置存在 S.prefs 里，备份、恢复自动带上。
import { addDays, allFoods, dayOf } from "../www/js/store.js";
import { planItems, sumItems, SLOTS, SLOT_NAME } from "../www/js/nutrition.js";

const r1 = (n) => Math.round(n * 10) / 10;
const pad = (n) => String(n).padStart(2, "0");
/** "08:30" → 8.5；不合法 → null */
export const hm = (t) => { const m = /^(\d{1,2}):(\d{2})$/.exec(String(t || "")); return m ? +m[1] + +m[2] / 60 : null; };
const fmt = (h) => { h = ((h % 24) + 24) % 24; let H = Math.floor(h), M = Math.round((h - H) * 60); if (M === 60) { H = (H + 1) % 24; M = 0; } return `${pad(H)}:${pad(M)}`; };
const nowSec = () => Math.floor(Date.now() / 1000), dayStart = (d) => Math.floor(new Date(d + "T00:00:01").getTime() / 1000);
export const MOODS = ["很差", "不太好", "一般", "不错", "很好"];
const HALF_LIFE = 5; // 咖啡因在身体里的半衰期，一般 4–6 小时，按 5 小时估
const CUT_BEFORE = 8; // 睡前 8 小时以后最好别再喝

/** 设置（没设过的用默认值） */
export function dailyPrefs(S) {
  const p = S.prefs || {}, prof = S.profile || {};
  // 中国居民膳食指南（2022）：成年男性每天喝水 1700 毫升，女性 1500 毫升
  const auto = prof.sex === "f" ? 1500 : 1700;
  return {
    water: +p.water > 0 ? Math.round(+p.water) : auto, waterAuto: !(+p.water > 0), cup: +p.cup > 0 ? Math.round(+p.cup) : 250,
    cafMax: +p.cafMax > 0 ? Math.round(+p.cafMax) : 400, sleep: hm(p.sleep) != null ? p.sleep : "23:30",
    supps: Array.isArray(p.supps) ? p.supps.filter((x) => x && x.id && x.n) : [{ id: "whey", n: "蛋白粉" }, { id: "creatine", n: "肌酸" }],
    habits: Array.isArray(p.habits) ? p.habits.filter((x) => x && x.id && x.n) : [{ id: "water", n: "喝够水", auto: "water" }, { id: "protein", n: "吃够蛋白", auto: "protein" }],
  };
}

const waterOf = (day) => (day && Array.isArray(day.water) ? day.water : []).reduce((a, x) => a + (+x.ml || 0), 0);
const cafOf = (day) => (day && Array.isArray(day.caf) ? day.caf : []).reduce((a, x) => a + (+x.mg || 0), 0);
const wheyOf = (day) => (day && day.plan ? planItems(day.plan, true).filter((x) => x.id === "whey").reduce((a, x) => a + x.qty, 0) : 0);

function habitDone(S, P, h, d, byId, Tp) {
  const day = S.days[d];
  if (!day) return false;
  if (h.auto === "water") return waterOf(day) >= P.water;
  if (h.auto === "protein") {
    if (!day.plan) return false;
    const e = sumItems(planItems(day.plan, true), (id) => byId[id]);
    const t = (day.T && day.T.protein) || Tp;
    return t > 0 && e.p >= t - 5;
  }
  return !!(day.habit && day.habit[h.id]);
}
// 连着几天做到了：今天做到了从今天算，还没做到从昨天算
function habitStreak(S, P, h, d, byId, Tp) {
  let n = 0, x = habitDone(S, P, h, d, byId, Tp) ? d : addDays(d, -1);
  while (n < 365 && habitDone(S, P, h, x, byId, Tp)) { n++; x = addDays(x, -1); }
  return n;
}

/** 首页要的：今天喝了多少水、咖啡因、补剂、心情、习惯 */
export function dailyView(S, d, T, byId) {
  const P = dailyPrefs(S), day = S.days[d] || {};
  const water = (Array.isArray(day.water) ? day.water : []).filter((x) => x && +x.ml);
  const caf = (Array.isArray(day.caf) ? day.caf : []).filter((x) => x && +x.mg > 0);
  const ml = water.reduce((a, x) => a + +x.ml, 0), mg = caf.reduce((a, x) => a + +x.mg, 0);
  // 睡觉时间：凌晨 4 点前睡也算今天的晚上
  let bed = hm(P.sleep); if (bed < 12) bed += 24;
  const cut = bed - CUT_BEFORE;
  const at = (t) => { let h = hm(t); if (h == null) return null; if (h < 4) h += 24; return h; };
  const atBed = Math.round(caf.reduce((a, x) => { const h = at(x.t); return h == null ? a : a + x.mg * Math.pow(0.5, Math.max(0, bed - h) / HALF_LIFE); }, 0));
  const late = caf.some((x) => { const h = at(x.t); return h != null && h > cut; });
  const whey = wheyOf(day), wf = byId.whey || {};
  const Tp = (T && T.protein) || 0;
  return {
    water: { ml: Math.round(ml), goal: P.water, auto: P.waterAuto, cup: P.cup, log: water.map((x) => ({ t: x.t || "", ml: Math.round(+x.ml) })) },
    caf: { mg: Math.round(mg), max: P.cafMax, sleep: P.sleep, cut: fmt(cut), atBed, late, log: caf.map((x) => ({ t: x.t || "", mg: Math.round(+x.mg), n: x.n || "咖啡因" })) },
    supp: { whey: r1(whey), wheyP: r1((wf.p || 0)), wheyU: wf.u || "勺", items: P.supps.map((s) => ({ id: s.id, n: s.n, protein: s.id === "whey", done: s.id === "whey" ? whey > 0 : !!(day.supp && day.supp[s.id]) })) },
    mood: day.mood && day.mood.v ? { v: day.mood.v, n: MOODS[day.mood.v - 1] || "", tags: day.mood.tags || [] } : null,
    habits: P.habits.map((h) => ({ id: h.id, n: h.n, auto: h.auto || "", done: habitDone(S, P, h, d, byId, Tp), streak: habitStreak(S, P, h, d, byId, Tp) })),
    act: { kcal: Number.isFinite(day.activeKcal) ? day.activeKcal : null, src: day.actSrc || "", train: day.train || null, delta: Number.isFinite(day.trainDelta) ? day.trainDelta : 0 },
  };
}

/** 「这周」每天一行要的小数字 */
export function dayMini(S, d, byId, Tp) {
  const P = dailyPrefs(S), day = S.days[d] || {};
  const done = P.habits.filter((h) => habitDone(S, P, h, d, byId, Tp)).length;
  return { w: Math.round(waterOf(day)), wg: P.water, c: Math.round(cafOf(day)), m: day.mood && day.mood.v ? day.mood.v : 0, h: done, hn: P.habits.length };
}

// 打勾记上一样东西（从柜子里拿的：扣掉、不另花钱）
function eatDone(S, day, slot, id, qty) {
  const arr = day.plan.meals[slot];
  const stk = (S.stock[id] || 0) >= qty * 0.5;
  if (stk) S.stock[id] = Math.max(0, r1(S.stock[id] - qty));
  const hit = arr.find((x) => x.id === id && x.done && !!x.stk === stk);
  if (hit) hit.qty = r1(hit.qty + qty); else arr.push(stk ? { id, qty, done: true, stk: 1 } : { id, qty, done: true });
}

/** 导出全部数据：一张表（Excel、Numbers、WPS 都能打开） */
export function exportCSV(S) {
  const byId = Object.fromEntries(allFoods(S).map((f) => [f.id, f]));
  const P = dailyPrefs(S), hName = Object.fromEntries(P.habits.map((h) => [h.id, h.n])), sName = Object.fromEntries(P.supps.map((x) => [x.id, x.n]));
  const rows = [];
  const add = (d, kind, n, amt, f, note) => rows.push([d, kind, n, amt, f ? Math.round(f.k) : "", f ? r1(f.p) : "", f ? r1(f.f) : "", f ? r1(f.cb) : "", f ? r1(f.cost) : "", note || ""]);
  for (const d of Object.keys(S.days).sort()) {
    const day = S.days[d];
    if (!day) continue;
    if (day.plan) for (const s of SLOTS) for (const it of day.plan.meals[s] || []) {
      if (!it.done) continue;
      const f = byId[it.id] || {};
      add(d, SLOT_NAME[s], f.n || it.id, `${r1(it.qty)} ${f.u || ""}`.trim(),
        { k: (f.k || 0) * it.qty, p: (f.p || 0) * it.qty, f: (f.f || 0) * it.qty, cb: (f.cb || 0) * it.qty, cost: it.stk ? 0 : (f.$ || 0) * it.qty }, it.stk ? "囤货柜里拿的" : "");
    }
    for (const w of Array.isArray(day.water) ? day.water : []) add(d, "喝水", "水", `${Math.round(+w.ml || 0)} 毫升`, null, w.t || "");
    for (const c of Array.isArray(day.caf) ? day.caf : []) add(d, "咖啡因", c.n || "咖啡因", `${Math.round(+c.mg || 0)} 毫克`, null, c.t || "");
    for (const [id, on] of Object.entries(day.supp || {})) if (on) add(d, "补剂", sName[id] || id, "", null, "");
    if (day.mood && day.mood.v) add(d, "心情", MOODS[day.mood.v - 1] || "", "", null, (day.mood.tags || []).join(" "));
    for (const [id, on] of Object.entries(day.habit || {})) if (on) add(d, "习惯", hName[id] || id, "", null, "");
    if (Number.isFinite(day.activeKcal)) add(d, "运动", "活动消耗", `${Math.round(day.activeKcal)} 千卡`, null, day.actSrc === "health" ? "来自 Apple 健康" : "");
  }
  for (const w of S.weights || []) add(w.d, "体重", "体重", `${w.kg} kg`, null, "");
  rows.sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
  const esc = (v) => { const s = String(v); return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
  const head = ["日期", "类型", "名称", "数量", "千卡", "蛋白(克)", "脂肪(克)", "碳水(克)", "花费(元)", "备注"];
  return "﻿" + [head, ...rows].map((r) => r.map(esc).join(",")).join("\r\n");
}

/** 截图、演示用：前几天喝水、心情、打卡的示例（不是任何真人的数据） */
export function dailyDemo(S, today) {
  const moods = [4, 3, 5, 4, 2, 4, 5];
  for (let i = 6; i >= 1; i--) {
    const day = dayOf(S, addDays(today, -i));
    const cups = [7, 5, 8, 6, 4, 7, 7][i];
    day.water = Array.from({ length: cups }, (_, k) => ({ t: fmt(8 + k * 1.8), ml: 250 }));
    day.caf = i % 2 ? [{ t: "09:20", mg: 150, n: "美式" }] : [{ t: "10:00", mg: 150, n: "拿铁" }, { t: "15:00", mg: 100, n: "奶茶" }];
    day.mood = { v: moods[i], tags: [] };
    day.habit = i % 3 ? { train: true } : {};
  }
  const t = dayOf(S, today);
  t.water = [{ t: "08:10", ml: 250 }, { t: "10:30", ml: 250 }, { t: "11:20", ml: 300 }];
  t.caf = [{ t: "09:30", mg: 150, n: "美式" }];
  S.prefs = { ...S.prefs, habits: [{ id: "water", n: "喝够水", auto: "water" }, { id: "protein", n: "吃够蛋白", auto: "protein" }, { id: "train", n: "练了" }] };
}

export function dailyApi({ home, replan, norm }) {
  const nowDay = (S, d) => { const day = dayOf(S, d); if (!day.plan) replan(S, d, false); return day; };
  return {
    // 喝了一杯水（ml 是负数 = 撤销最后一杯）
    waterAdd: (S, d, ml, t) => { S = norm(S); const day = dayOf(S, d); day.water = Array.isArray(day.water) ? day.water : [];
      if (ml < 0) day.water.pop(); else if (ml > 0) day.water.push({ t: hm(t) != null ? t : "", ml: Math.round(Math.min(3000, ml)) });
      return { S, v: home(S, d) }; },
    // 记一杯含咖啡因的；带了食物 id（拿铁、奶茶、可乐）就同时记到那一顿里，热量也算上
    cafAdd: (S, d, n, mg, t, food, slot) => { S = norm(S); const day = dayOf(S, d); day.caf = Array.isArray(day.caf) ? day.caf : [];
      day.caf.push({ t: hm(t) != null ? t : "", mg: Math.round(Math.max(0, Math.min(1000, mg))), n: String(n || "咖啡因").slice(0, 16) });
      if (food && SLOTS.includes(slot)) { const dd = nowDay(S, d); const all = Object.fromEntries(allFoods(S).map((f) => [f.id, f])); if (all[food]) eatDone(S, dd, slot, food, 1); }
      return { S, v: home(S, d) }; },
    cafDel: (S, d, i) => { S = norm(S); const day = dayOf(S, d); if (Array.isArray(day.caf)) day.caf.splice(i, 1); return { S, v: home(S, d) }; },
    // 蛋白粉：一勺直接算进今天的蛋白（记在加餐里）；负数 = 撤销一勺
    wheyAdd: (S, d, qty) => { S = norm(S); const day = nowDay(S, d); const arr = day.plan.meals.s, n = +qty || 1;
      if (n > 0) eatDone(S, day, "s", "whey", n);
      else { const hit = [...arr].reverse().find((x) => x.id === "whey" && x.done);
        if (hit) { const back = Math.min(hit.qty, -n); hit.qty = r1(hit.qty - back); if (hit.stk) S.stock.whey = r1((S.stock.whey || 0) + back); if (hit.qty <= 0) arr.splice(arr.indexOf(hit), 1); } }
      return { S, v: home(S, d) }; },
    suppTick: (S, d, id) => { S = norm(S); const day = dayOf(S, d); day.supp = { ...(day.supp || {}) }; day.supp[id] = !day.supp[id]; if (!day.supp[id]) delete day.supp[id]; return { S, v: home(S, d) }; },
    moodSet: (S, d, v, tags) => { S = norm(S); const day = dayOf(S, d); const x = Math.round(+v || 0);
      day.mood = x >= 1 && x <= 5 ? { v: x, tags: Array.isArray(tags) ? tags.slice(0, 6).map(String) : [], at: nowSec() } : null; return { S, v: home(S, d) }; },
    // 和「上杠」（自己的健身 App）互通：收它给的体重、心情、今天练什么。同一天两边都记了，后记的算数
    linkIn: (S, d, x, adjust) => { S = norm(S); const got = { kg: false, mood: false, train: false }; x = x && typeof x === "object" ? x : {};
      const ok = (k, v) => /^\d{4}-\d{2}-\d{2}$/.test(k) && v && Number.isFinite(+v.v) && Number.isFinite(+v.at);
      for (const [k, v] of Object.entries(x.kg || {})) { if (!ok(k, v) || +v.v < 25 || +v.v > 250) continue; const mine = S.weights.find((w) => w.d === k);
        if (!mine || (Math.abs(mine.kg - v.v) > 0.04 && +v.at > (mine.at || 0))) { S.weights = S.weights.filter((w) => w.d !== k).concat([{ d: k, kg: r1(+v.v), at: +v.at }]).sort((a, b) => (a.d < b.d ? -1 : 1)); got.kg = true; } }
      if (got.kg && S.profile) S.profile.weight = S.weights[S.weights.length - 1].kg;
      for (const [k, v] of Object.entries(x.mood || {})) { const m = Math.round(+(v && v.v)); if (!ok(k, v) || m < 1 || m > 5 || (k !== d && !S.days[k])) continue; const day = dayOf(S, k), mine = day.mood;
        if (!mine || !mine.v || (mine.v !== m && +v.at > (mine.at || 0))) { day.mood = { v: m, tags: (mine && mine.tags) || [], at: +v.at }; got.mood = true; } }
      if (x.day === d) { const day = dayOf(S, d), k = Math.max(0, Math.min(2500, Math.round(+x.kcal || 0))), u = Math.max(0, Math.min(1500, Math.round(+x.usual || 0)));
        let delta = adjust === false || (S.profile && S.profile.kcalOverride > 800) ? 0 : Math.max(-250, Math.min(400, Math.round((k - u) / 10) * 10)); if (Math.abs(delta) < 30) delta = 0;
        const t = { n: x.name ? String(x.name).slice(0, 16) : "", done: !!x.done, kcal: k, min: Math.round(+x.minutes || 0), usual: u };
        if (JSON.stringify(day.train || null) !== JSON.stringify(t) || (day.trainDelta || 0) !== delta) { const moved = (day.trainDelta || 0) !== delta; day.train = t; day.trainDelta = delta; got.train = moved;
          // 今天还一口没吃、也不是 AI 排的：按新的目标重新排
          if (moved && day.src !== "ai" && day.plan && !SLOTS.some((s) => (day.plan.meals[s] || []).some((i) => i.done))) day.plan = null; } }
      return { S, v: home(S, d), got }; },
    linkOut: (S, d) => { S = norm(S); const from = Object.keys(S.days).sort().slice(-30), kg = {}, mood = {};
      for (const w of S.weights.slice(-30)) kg[w.d] = { v: w.kg, at: w.at || dayStart(w.d) };
      for (const k of from) { const m = S.days[k] && S.days[k].mood; if (m && m.v) mood[k] = { v: m.v, at: m.at || dayStart(k) }; }
      return { kg, mood }; },
    habitTick: (S, d, id) => { S = norm(S); const day = dayOf(S, d); day.habit = { ...(day.habit || {}) }; day.habit[id] = !day.habit[id]; if (!day.habit[id]) delete day.habit[id]; return { S, v: home(S, d) }; },
    // 喝水目标、杯子大小、咖啡因上限、几点睡、补剂清单、习惯清单
    dailySet: (S, d, patch) => { S = norm(S); const keep = ["water", "cup", "cafMax", "sleep", "supps", "habits"]; const p = {};
      for (const k of keep) if (patch && patch[k] !== undefined) p[k] = patch[k];
      S.prefs = { ...S.prefs, ...p }; return { S, v: home(S, d) }; },
    // Apple 健康：今天手表上的活动千卡（null = 不用，按平时活动量算）
    setActive: (S, d, kcal) => { S = norm(S); const day = dayOf(S, d); const k = kcal == null ? null : Math.round(+kcal);
      if (k == null || !Number.isFinite(k) || k < 0) { day.activeKcal = null; delete day.actSrc; } else { day.activeKcal = Math.min(4000, k); day.actSrc = "health"; }
      return { S, v: home(S, d) }; },
    exportCSV: (S) => exportCSV(norm(S)),
    // 截图用：给真正的「今天」也放一点喝水、咖啡因的示例
    demoDaily: (S, d) => { S = norm(S); dailyDemo(S, d); return { S }; },
  };
}
