// 6.33 AI 排饭：把「要排什么」整理给 AI；AI 挑完菜，这里核对热量、蛋白和钱，不对就只改分量，菜不换。
import { addDays, dayOf } from "../www/js/store.js";
import { sumItems, planItems, SLOTS, SLOT_NAME } from "../www/js/nutrition.js";
import { makePlan, scorePlan, candidates, shareOf } from "../www/js/planner.js";
import { cleanPayload, aiPlanMessages, cleanAIPlan } from "../www/js/aiplan.js";
import { planBudget, expIn } from "./money.js";
import { skinOf } from "./skin.js";

const r1 = (n) => Math.round(n * 10) / 10;

// ---------- 口味：吃了 +1；换掉、排了没吃记一次「不想吃」；食堂没有记一次「没有」 ----------
export function taste(S, id, k, n = 1) {
  if (!id || /^[qr][a-z0-9]{7,}$/.test(id)) return; // 「吃得少（估算）」这种临时的一样，不算口味
  S.taste = { ...(S.taste || {}) };
  const x = { y: 0, n: 0, x: 0, ...(S.taste[id] || {}) };
  x[k] = Math.max(0, r1(x[k] + n)); S.taste[id] = x;
}
export const dislikes = (S, id) => { const x = (S.taste || {})[id]; return !!x && x.n >= 2 && x.n > x.y; };
export const missing = (S, id) => { const x = (S.taste || {})[id]; return !!x && x.x >= 1; };

export function aiDayApi(h) {
  const { ctx, replan, home, norm, autoBrunch } = h;

  // 这一天还要排哪几顿：已经吃了的、说了不吃的、饭局那顿不排
  function frame(S, d) {
    autoBrunch(S, d, dayOf(S, d));
    const c = ctx(S, d, true), { day, info, T, byId } = c;
    const locked = {}, skip = new Set(info.skip || []);
    for (const s of SLOTS) locked[s] = day.plan ? day.plan.meals[s].filter((x) => x.done && byId[x.id]) : [];
    const eatenK = sumItems(SLOTS.flatMap((s) => locked[s]), (id) => byId[id]).kcal;
    // 今天：吃过一顿以后，这顿和它之前的都不再排
    let last = -1; const order = ["b", "l", "s", "d"]; order.forEach((s, i) => { if (locked[s].length) last = i; });
    const slots = order.filter((s, i) => !skip.has(s) && i > last && (s !== "s" || S.prefs.snack));
    const base = shareOf(S.prefs.snack, info.skip || []), sum = slots.reduce((a, s) => a + (base[s] || 0), 0) || 1, left = Math.max(0, T.kcal - eatenK);
    const share = {}; for (const s of SLOTS) share[s] = slots.includes(s) ? ((base[s] || 0) / sum) * (left / T.kcal) : 0;
    const enabled = c.enabled.filter((f) => !missing(S, f.id));
    const stock = S.stock || {};
    const pool = enabled.map((f) => ((stock[f.id] || 0) > 0 ? { ...f, $: 0 } : f));
    return { ...c, locked, slots, share, pool, eatenK, fresh: eatenK === 0, budget: planBudget(S, d, byId).budget };
  }

  function recentText(S, d, byId, n) {
    const out = [];
    for (let i = 1; i <= n; i++) {
      const x = addDays(d, -i), day = S.days[x]; if (!day || !day.plan) continue;
      const ate = SLOTS.map((s) => { const it = day.plan.meals[s].filter((y) => y.done).map((y) => (byId[y.id] || {}).n).filter(Boolean); return it.length ? SLOT_NAME[s] + " " + it.join("+") : ""; }).filter(Boolean);
      if (ate.length) out.push(`${i === 1 ? "前一天" : i + " 天前"}：${ate.join("；")}`);
    }
    return out;
  }
  const planText = (day, slots, byId) => slots.map((s) => { const it = (day.plan ? day.plan.meals[s] : []).filter((y) => !y.done).map((y) => (byId[y.id] || {}).n).filter(Boolean); return it.length ? SLOT_NAME[s] + "：" + it.join("、") : ""; }).filter(Boolean).join("；");

  function build(S, d, o) {
    const f = frame(S, d), { day, byId, T, pool, slots, locked } = f;
    const mode = (s) => (s === "s" ? "cold" : day.modes[s] || "cold");
    const use = new Map();
    for (const s of slots) for (const x of candidates(s, mode(s), pool)) { if (!use.has(x.id)) use.set(x.id, { f: x, s: "" }); use.get(x.id).s += s; }
    const tasteOf = Object.entries(S.taste || {}).filter(([id]) => byId[id]);
    const nm = (id) => byId[id].n;
    const flags = day.flags || {}, notes = [];
    if (flags.train === "lift") notes.push("这天要练力量，练完那顿蛋白多一点"); if (flags.train === "run") notes.push("这天要跑步，碳水多一点");
    if (flags.early) notes.push("要赶早八，早餐拿了就能走"); if (flags.sick) notes.push("身体不舒服，清淡、软一点");
    if (flags.brunch) notes.push("周末睡懒觉，午餐是早午饭"); if (day.feast && !day.feast.done) notes.push("有一顿饭局，那顿不用排，其他顿清淡点");
    if (S.prefs.skin) notes.push("在控痘：少排油炸、甜口、牛奶和乳清");
    const row = ({ f: x, s }) => [x.id, x.n, x.u, x.k, x.p, x.f, x.cb, x.na || 0, x.$, s, x.out ? "外食" : x.ck === 0 ? "即食" : x.ck === 1 ? "热水冲" : "要开火", x.mx, x.t || (x.junk ? "少排" : "")];
    const stock = Object.entries(S.stock || {}).filter(([id, n]) => n > 0 && use.has(id)).map(([id, left]) => ({ id, left: r1(left), exp: expIn(S, id, d) }));
    const get = (id) => byId[id];
    const payload = {
      v: 1, date: d, goal: { gain: "增肌", cut: "减脂", keep: "保持" }[T.goal],
      T: { kcal: T.kcal, protein: T.protein, fatMin: T.fatMin, fatMax: T.fatMax, carb: T.carb, naMax: T.naMax, fbMin: T.fbMin }, budget: r1(f.budget || 0),
      meals: slots.map((s) => ({ slot: s, mode: mode(s), kcal: Math.round(f.share[s] * T.kcal) })),
      eaten: SLOTS.filter((s) => locked[s].length).map((s) => { const t = sumItems(locked[s], get); return `${SLOT_NAME[s]}：${locked[s].map((x) => byId[x.id].n).join("、")}（${Math.round(t.kcal)} 千卡，蛋白 ${Math.round(t.p)} 克，花了 ${r1(t.cost)} 元）`; }),
      foods: [...use.values()].map(row), stock,
      recent: recentText(S, d, byId, 5),
      likes: tasteOf.filter(([id, x]) => x.y >= 3 && x.y > x.n * 2 && byId[id].r !== "staple").sort((a, b) => b[1].y - a[1].y).slice(0, 12).map(([id]) => nm(id)),
      dislikes: tasteOf.filter(([id]) => dislikes(S, id)).map(([id]) => nm(id)), none: tasteOf.filter(([id]) => missing(S, id)).map(([id]) => nm(id)),
      says: (S.says || []).map((x) => x.t), notes,
      ask: o.ask || "", prev: o.again ? planText(day, slots, byId) : "", fix: o.fix || "",
      weigh: S.learn && S.learn.weigh ? +S.prefs.per50 || 2.86 : 0,
    };
    return { f, payload };
  }

  // 核对：热量、蛋白、钱、菜
  function check(meals, f) {
    const get = (id) => f.byAll[id], t = sumItems(SLOTS.flatMap((s) => meals[s]), get), T = f.T, miss = [];
    if (t.p < T.protein * 0.93) miss.push(`全天蛋白只有 ${Math.round(t.p)} 克，要到 ${T.protein} 克`);
    if (t.kcal < T.kcal * 0.9) miss.push(`全天热量只有 ${Math.round(t.kcal)} 千卡，要到 ${T.kcal} 千卡`);
    if (t.kcal > T.kcal * 1.1 && f.eatenK < T.kcal * 0.8) miss.push(`全天热量 ${Math.round(t.kcal)} 千卡，超过了 ${T.kcal} 千卡`);
    if (f.budget > 0 && t.cost > f.budget * 1.06 + 0.3) miss.push(`全天要花 ${r1(t.cost)} 元，超过了 ${r1(f.budget)} 元`);
    for (const s of f.slots) if (s !== "s" && !meals[s].length) miss.push(`${SLOT_NAME[s]}没有排`);
    return { t, miss };
  }

  function tune(meals, f, S) {
    const extra = SLOTS.flatMap((s) => f.locked[s]).map((x) => f.byId[x.id]).filter(Boolean);
    const o = { foods: f.pool, T: f.T, modes: f.day.modes, budget: f.budget, snack: S.prefs.snack, skip: SLOTS.filter((s) => !f.slots.includes(s) && !f.locked[s].length), plate: f.info.plate, shareFix: f.fresh ? null : fullShare(f), extra,
      skinA: S.prefs.skin ? (x) => skinOf(x).a : null };
    return makePlan({ ...o, start: Object.fromEntries(SLOTS.map((s) => [s, [...f.locked[s].map((x) => ({ ...x, done: true })), ...(meals[s] || []).filter((x) => !x.done)]])), seed: 7,
      near: Object.fromEntries(SLOTS.flatMap((s) => (meals[s] || []).filter((x) => !x.done).map((x) => [s + x.id, x.qty]))) }).meals;
  }
  // 已经吃了的那几顿按实际算，剩下的按计划分
  function fullShare(f) { const out = { ...f.share }; for (const s of SLOTS) if (f.locked[s].length) out[s] = sumItems(f.locked[s], (id) => f.byId[id]).kcal / f.T.kcal; return out; }

  // 分量怎么调都不够：加一样（比如多一个鸡蛋），最多加两样，AI 挑的菜都还在
  function patch(meals, f, S) {
    let cur = meals, best = check(cur, f);
    for (let k = 0; k < 2 && best.miss.length; k++) {
      const low = best.t.p < f.T.protein * 0.93 || best.t.kcal < f.T.kcal * 0.9; if (!low) break;
      const cand = Object.fromEntries(SLOTS.map((s) => [s, f.slots.includes(s) ? candidates(s, s === "s" ? "cold" : f.day.modes[s] || "cold", f.pool) : []]));
      const cx = { T: f.T, budget: f.budget, byId: f.byAll, cand, avoid: null, snack: S.prefs.snack, skip: [], plate: f.info.plate, shareFix: f.fresh ? null : fullShare(f) };
      let top = null;
      for (const s of f.slots) {
        if (cur[s].length >= 5) continue;
        for (const x of cand[s]) {
          if (cur[s].some((y) => y.id === x.id) || x.r === "meal" || x.junk || dislikes(S, x.id)) continue;
          const m = { ...cur, [s]: [...cur[s], { id: x.id, qty: x.st, done: false, add: 1 }] }, sc = scorePlan(m, cx);
          if (!top || sc < top.sc) top = { sc, m };
        }
      }
      if (!top) break;
      const added = SLOTS.flatMap((s) => top.m[s].filter((x) => x.add).map((x) => s + x.id));
      cur = tune(top.m, f, S);
      for (const s of SLOTS) for (const x of cur[s]) if (added.includes(s + x.id)) x.add = 1;
      best = check(cur, f);
    }
    return { meals: cur, ...best };
  }

  // 把调好的放进这一天
  function put(S, d, f, meals, ai) {
    const day = f.day;
    const keep = Object.fromEntries(SLOTS.map((s) => [s, day.plan ? day.plan.meals[s].filter((x) => x.done) : []]));
    day.plan = { meals: Object.fromEntries(SLOTS.map((s) => [s, keep[s].concat(meals[s].filter((x) => !x.done).map((x) => ({ id: x.id, qty: x.qty, done: false, ...(x.alt ? { alt: x.alt } : {}), ...(x.add ? { add: 1 } : {}) })))])) };
    day.src = "ai"; day.ai = ai; day.tip = ai.tip || ""; day.ok = true; day.auto = ""; day.T = { kcal: f.T.kcal, protein: f.T.protein }; day.pv = (day.pv || 0) + 1;
  }

  const api = {
    // 要不要、能不能让 AI 排这一天（自己选过档、改过、已经吃完的不动）
    aiNeed: (S, d) => { S = norm(S); const day = S.days[d]; const f = frame(S, d);
      const mine = !!day && ["tier", "copy", "hand"].includes(day.src);
      return { need: !!S.profile && f.slots.length > 0 && !mine && !(day && day.ai), slots: f.slots, src: day ? day.src : "", ai: !!(day && day.ai) }; },
    // 整理好发给 AI 的资料。o: {ask 他说的话, again 想换一份, fix 上次哪里不对}
    aiInput: (S, d, o) => { S = norm(S); const { payload } = build(S, d, o || {}); const c = cleanPayload(payload); return { ok: c.ok, error: c.error, payload: c.p, body: JSON.stringify(c.p), messages: c.ok ? aiPlanMessages(c.p) : [] }; },
    // AI 排回来了：核对、改分量。last = 最后一次机会（还不行就用饭票自己的排法）
    aiApply: (S, d, raw, o) => {
      S = norm(S); o = o || {};
      const f = frame(S, d); f.byAll = { ...f.byId, ...Object.fromEntries(f.pool.map((x) => [x.id, x])) };
      const got = cleanAIPlan(raw);
      const fail = (why) => { if (!o.last) return { S, ok: false, fix: why, v: null };
        replan(S, d, true); const day = dayOf(S, d); delete day.ai; return { S, ok: false, fix: why, v: home(S, d) }; };
      if (!got || !f.slots.length) return fail("没有给出能用的 JSON");
      const meals = { b: [], l: [], d: [], s: [] }, seen = {}; let bad = [];
      for (const s of f.slots) {
        const can = new Map(candidates(s, s === "s" ? "cold" : f.day.modes[s] || "cold", f.pool).map((x) => [x.id, x]));
        for (const x of (got.meals[s] || {}).items || []) {
          const y = can.get(x.id); if (!y) { bad.push(x.id); continue; }
          const room = y.mx - (seen[x.id] || 0); if (room < y.st || meals[s].some((z) => z.id === x.id) || meals[s].length >= 5) continue;
          const q = Math.min(room, Math.max(y.st, Math.round(x.q / y.st) * y.st)); seen[x.id] = (seen[x.id] || 0) + q;
          meals[s].push({ id: x.id, qty: q, done: false, ...(x.alt && can.has(x.alt) && y.out ? { alt: x.alt } : {}) });
        }
      }
      const alt = {}; for (const s of SLOTS) for (const x of meals[s]) if (x.alt) alt[s + x.id] = x.alt;
      let r = patch(tune(meals, f, S), f, S);
      for (const s of SLOTS) for (const x of r.meals[s]) if (alt[s + x.id]) x.alt = alt[s + x.id];
      if (r.miss.length) {
        // 钱超一点、或者本来就排不到（预算太紧）：和饭票自己排的比，不比它差多少就用 AI 的
        const mine = JSON.parse(JSON.stringify(S)); replan(mine, d, true);
        const m2 = check(dayOf(mine, d).plan.meals, f);
        const near = r.t.p >= m2.t.p * 0.95 && Math.abs(r.t.kcal - f.T.kcal) <= Math.max(Math.abs(m2.t.kcal - f.T.kcal) * 1.3, f.T.kcal * 0.1) && r.t.cost <= Math.max(m2.t.cost * 1.1, f.budget * 1.1) + 0.5 && f.slots.every((s) => s === "s" || r.meals[s].length);
        if (!near) return fail(r.miss.concat(bad.length ? [`用了不能用的 id：${bad.slice(0, 5).join("、")}`] : []).join("；"));
      }
      const t = {}, why = {}; for (const s of f.slots) if (got.meals[s]) { t[s] = got.meals[s].t; why[s] = got.meals[s].why; }
      put(S, d, f, r.meals, { t, why, tip: got.tip, ...(o.ask ? { ask: String(o.ask).slice(0, 200), heard: got.heard } : {}), at: Date.now() });
      if (o.ask) for (const x of got.remember) addSay(S, x, d);
      return { S, ok: true, fix: "", said: o.ask ? got.remember : [], v: home(S, d) };
    },
    // 食堂没有这样：换成备选（AI 给过备选就用它，没有就挑一样差不多的），并且以后不再排
    noDish: (S, d, slot, i) => {
      S = norm(S); const f = frame(S, d), day = f.day, it = day.plan && day.plan.meals[slot][i]; if (!it || it.done) return { S, v: home(S, d) };
      const old = f.byId[it.id] || {}; taste(S, it.id, "x");
      const can = candidates(slot, slot === "s" ? "cold" : day.modes[slot] || "cold", f.pool).filter((x) => x.id !== it.id && !missing(S, x.id) && !day.plan.meals[slot].some((y) => y.id === x.id));
      const like = (x) => Math.abs(x.p - (old.p || 0)) * 3 + Math.abs(x.k - (old.k || 0)) / 12 + Math.abs(x.$ - (old.$ || 0)) * 2 + (dislikes(S, x.id) ? 50 : 0);
      const to = can.find((x) => x.id === it.alt) || can.filter((x) => x.r === old.r).sort((a, b) => like(a) - like(b))[0];
      if (to) { it.id = to.id; it.qty = Math.min(to.mx, Math.max(to.st, Math.round(it.qty / to.st) * to.st)); delete it.alt; if (day.ai && day.ai.t) { day.ai = { ...day.ai, t: { ...day.ai.t, [slot]: "" }, why: { ...day.ai.why, [slot]: "" } }; } }
      return { S, to: to ? to.n : "", from: old.n || "", v: home(S, d) };
    },
    // 他说过的话（长期的口味）：看、加、删
    says: (S) => { S = norm(S); const { byId } = ctx(S, h.today()); const tt = Object.entries(S.taste || {}).filter(([id]) => byId[id]);
      return { says: S.says || [], likes: tt.filter(([id, x]) => x.y >= 3 && x.y > x.n * 2 && byId[id].r !== "staple").sort((a, b) => b[1].y - a[1].y).slice(0, 12).map(([id]) => ({ id, n: byId[id].n })),
        dislikes: tt.filter(([id]) => dislikes(S, id)).map(([id]) => ({ id, n: byId[id].n })), none: tt.filter(([id]) => missing(S, id)).map(([id]) => ({ id, n: byId[id].n })) }; },
    addSay: (S, t) => { S = norm(S); addSay(S, t, h.today()); return { S }; },
    delSay: (S, i) => { S = norm(S); S.says = (S.says || []).filter((_, k) => k !== i); return { S }; },
    forget: (S, id) => { S = norm(S); S.taste = { ...(S.taste || {}) }; delete S.taste[id]; return { S }; },
  };
  function addSay(S, t, d) { t = String(t || "").trim().slice(0, 60); if (!t) return; S.says = [...(S.says || []).filter((x) => x.t !== t), { t, d }].slice(-20); }

  // 记完一顿以后：AI 排的后面几顿菜不换，只把分量重新调一下；调不到就返回 false，交给原来的重排
  function keepTune(S, d) {
    const f = frame(S, d); if (!f.day.ai || !f.slots.length) return false;
    f.byAll = { ...f.byId, ...Object.fromEntries(f.pool.map((x) => [x.id, x])) };
    const cur = Object.fromEntries(SLOTS.map((s) => [s, f.slots.includes(s) ? f.day.plan.meals[s].filter((x) => !x.done && f.byAll[x.id]).map((x) => ({ ...x })) : []]));
    if (f.slots.some((s) => s !== "s" && !cur[s].length)) return false;
    const extra = {}; for (const s of SLOTS) for (const x of cur[s]) extra[s + x.id] = x;
    const m = tune(cur, f, S);
    for (const s of f.slots) f.day.plan.meals[s] = f.day.plan.meals[s].filter((x) => x.done).concat(m[s].filter((x) => !x.done).map((x) => ({ ...x, ...(extra[s + x.id] && extra[s + x.id].alt ? { alt: extra[s + x.id].alt } : {}) })));
    f.day.pv = (f.day.pv || 0) + 1;
    return true;
  }
  return { api, keepTune };
}
