// 6.9 钱的场景：今天能花多少、花得快不快、价钱越用越准、柜子快吃完 / 快过期。
// scene.js（场景页）和 entry.js（排饭）都用这里的算法，保证首页、早上选档、自动排饭说的是同一个数。
import { addDays } from "../www/js/store.js";
import { planItems } from "../www/js/nutrition.js";

export const pad = (n) => String(n).padStart(2, "0");
export const between = (a, b) => Math.round((Date.parse(b + "T12:00:00") - Date.parse(a + "T12:00:00")) / 864e5);
const r1 = (n) => Math.round(n * 10) / 10;

// 这一样东西实际一份多少钱：记过实际花费的用记的，没记的用默认价
export const unitOf = (it, f) => (it && it.$a != null ? +it.$a : (f && f.$) || 0);

// 这一顿 / 这一天现花了多少（柜子里拿的不算，买的时候已经算过了）
export function cashOf(items, byId, S, planned) {
  let c = 0;
  for (const it of items) {
    const f = byId[it.id]; if (!f) continue;
    if (planned ? ((S.stock || {})[it.id] || 0) > 0 : it.stk) continue;
    c += unitOf(it, f) * it.qty;
  }
  return c;
}
export const cashDay = (S, day, byId) => (day && day.plan ? cashOf(planItems(day.plan, true), byId, S, false) : 0);

// 记过实际价钱的几样：把 sumItems 按默认价算的钱改成实际的
export function costFix(items, byId) {
  let x = 0;
  for (const it of items) { const f = byId[it.id]; if (f && it.$a != null) x += (+it.$a - (f.$ || 0)) * it.qty; }
  return x;
}

// 这个生活费周期：从这个月发生活费那天，到下个月发生活费那天
export function cycleOf(d, payday) {
  const [y, m, dd] = d.split("-").map(Number);
  const pd = Math.min(28, Math.max(1, payday | 0 || 1));
  let sy = y, sm = m;
  if (dd < pd) { sm -= 1; if (sm < 1) { sm = 12; sy -= 1; } }
  let ey = sy, em = sm + 1; if (em > 12) { em = 1; ey += 1; }
  return { start: `${sy}-${pad(sm)}-${pad(pd)}`, end: `${ey}-${pad(em)}-${pad(pd)}` };
}

// 今天能花 =（这个月饭钱 − 已经花的）÷ 离下次发生活费还有几天（含今天）
export function moneyOf(S, d, byId) {
  const month = +S.prefs.month || 0, payday = +S.prefs.payday || 1, daily = +S.prefs.budget || 30;
  const { start, end } = cycleOf(d, payday);
  const total = between(start, end), left = Math.max(1, between(d, end)), elapsed = between(start, d);
  let spent = 0;
  const days = [];
  for (let x = start; x < d; x = addDays(x, 1)) { const c = cashDay(S, S.days[x], byId); spent += c; days.push({ d: x, cash: r1(c) }); }
  let bought = 0;
  for (const b of S.buys || []) if (b.d >= start && b.d <= d) { spent += b.amt; bought += b.amt; if (b.d < d) { const k = days.find((y) => y.d === b.d); if (k) k.cash = r1(k.cash + b.amt); } }
  const todayCash = cashDay(S, S.days[d], byId);
  const avg = month ? month / total : daily;
  const can = month ? Math.max(0, (month - spent) / left) : daily;
  const pace = month && elapsed >= 3 ? spent / (avg * elapsed) : 1;
  const state = !month ? "daily" : can < avg * 0.7 ? "tight" : pace > 1.15 && elapsed >= 5 ? "fast" : left <= 5 && can > avg * 1.2 ? "spare" : "ok";
  // 按这几天的速度花下去，钱能撑到哪天
  const perDay = elapsed > 0 ? spent / elapsed : avg;
  const lastDays = perDay > 0 ? Math.floor((month - spent) / perDay) : 999;
  const runout = month && lastDays < left ? addDays(d, Math.max(0, lastDays)) : "";
  const auto = autoOf(S, state);
  return { month, payday, start, end, total, left, elapsed, spent: r1(spent), can: r1(can), avg: r1(avg),
    leftMoney: r1(month ? month - spent - todayCash : 0), todayCash: r1(todayCash), todayLeft: r1(Math.max(0, can - todayCash)), state, isPayday: !!month && d === start,
    pace: Math.round(pace * 100) / 100, perDay: r1(perDay), runout, auto, rec: auto ? "save" : "even", days, bought: r1(bought) };
}

// 花得快 → 自动省钱版；月底钱紧 → 只排最便宜的（设置里能关）
export function autoOf(S, state) {
  if (!(+S.prefs.month > 0) || S.prefs.autoSave === false) return "";
  return state === "tight" ? "cheap" : state === "fast" ? "save" : "";
}

// 排饭用的预算：设了每月饭钱就按「今天能花」，没设就按每天预算
export function planBudget(S, d, byId) {
  if (!(+S.prefs.month > 0)) return { budget: S.prefs.budget, auto: "" };
  const m = moneyOf(S, d, byId);
  const k = m.auto === "cheap" ? 0.7 : m.auto === "save" ? 0.8 : 1;
  return { budget: r1(Math.max(6, m.can * k)), auto: m.auto, can: m.can };
}

// 柜子：每样还剩几天、几天后过期
export function expIn(S, id, today) {
  const e = (S.exp || {})[id];
  return e ? between(today, e) : null;
}
