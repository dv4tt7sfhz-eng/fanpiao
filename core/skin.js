// 4.6 痘痘分 / 炎症分。
// 每样食物按「每 1 个单位」算两个数：致痘点数、致炎点数（负数 = 有帮助）。
// 每个因素按证据强弱打折：证据强的算足，证据弱的（盐、辣）按比例少算，但不是不算。
//
// 证据和权重（写给以后改的人看）：
//   升糖负荷 GL           致痘 ×1.0（随机对照试验：低 GL 饮食痘痘明显减少）   致炎 ×0.4（中）
//   牛奶（尤其脱脂）       致痘 ×0.8（多项观察研究 + 荟萃分析，中等）
//   乳清蛋白粉             致痘 ×0.7（病例系列 + 小样本研究，中等偏弱）
//   酸奶、奶酪             致痘 ×0.3（证据不一致，弱）
//   油炸 / 超加工 / 加工肉  致痘 ×0.4（弱到中）                              致炎 ×0.8（中）
//   精制糖                 致痘 ×0.6（中）                                   致炎 ×0.6（中）
//   盐（钠）               致痘 ×0.3（弱）                                   致炎 ×0.3（弱到中）
//   辣                     致痘 ×0.2（很弱，主要是个人经验）
//   鱼的 ω-3               致痘 −×0.4（小样本随机试验，中偏弱）               致炎 −×0.7（中）
//   膳食纤维 / 蔬果         致痘 −×0.3（弱）                                   致炎 −×0.8（中到强）
//   坚果、豆制品、全谷物     致炎 −×0.3~0.4（中）
export const SKIN_FACTORS = [
  { k: "gl", n: "升糖快的碳水", ev: "较强", wa: 1.0, wi: 0.4 },
  { k: "milk", n: "牛奶（尤其脱脂）", ev: "中等", wa: 0.8, wi: 0 },
  { k: "whey", n: "乳清蛋白粉", ev: "中等偏弱", wa: 0.7, wi: 0 },
  { k: "fry", n: "油炸、超加工、加工肉", ev: "弱到中", wa: 0.4, wi: 0.8 },
  { k: "sugar", n: "精制糖", ev: "中等", wa: 0.6, wi: 0.6 },
  { k: "salt", n: "盐", ev: "弱", wa: 0.3, wi: 0.3 },
  { k: "spicy", n: "辣", ev: "很弱", wa: 0.2, wi: 0 },
  { k: "fish", n: "鱼的 ω-3（有帮助）", ev: "中偏弱", wa: -0.4, wi: -0.7 },
  { k: "plant", n: "蔬菜水果、膳食纤维（有帮助）", ev: "中到强", wa: -0.3, wi: -0.8 },
];

// id: [升糖指数 GI, 标记]
// 标记：m 全脂奶 ms 脱脂奶 y 酸奶 w 乳清 f 油炸/超加工 pm 加工肉 sg 加的糖(克) o3 鱼 v 蔬菜 fr 水果 n 坚果 so 豆 wg 全谷 sp 辣
const T = {
  rice: [83, {}], bun: [88, {}], oats: [55, { wg: 1 }], bread_ww: [69, { wg: 1 }], bread_pro: [50, { f: 0.5 }], noodle: [55, {}], soba: [54, { wg: 1 }],
  sweetpotato: [46, {}], corn: [52, { wg: 1 }], potato: [78, {}], baozi_frozen: [80, { f: 0.5 }], dumpling: [60, { f: 0.5 }],
  egg: [0, {}], tea_egg: [0, {}], chicken: [0, {}], chicken_ready: [0, { f: 0.3 }], chicken_sausage: [0, { pm: 1 }], duck_leg: [0, { pm: 0.6 }],
  chicken_leg: [0, {}], beef: [0, {}], pork: [0, {}], fish: [0, { o3: 0.6 }], shrimp: [0, { o3: 0.3 }], tuna: [0, { o3: 0.8 }],
  milk: [37, { m: 1 }], milk_skim: [32, { ms: 1 }], yogurt: [35, { y: 1 }], soymilk: [34, { so: 1 }], tofu: [15, { so: 1 }], dried_tofu: [20, { so: 1 }],
  broccoli: [15, { v: 1 }], cabbage: [15, { v: 1 }], greens: [15, { v: 1 }], mushroom: [15, { v: 1 }], tomato: [15, { v: 1 }], cucumber: [15, { v: 1 }],
  carrot: [39, { v: 1 }], pepper: [15, { v: 1 }], lettuce: [15, { v: 1 }], dried_veg: [30, { v: 0.6 }],
  apple: [36, { fr: 1 }], banana: [51, { fr: 1 }], orange: [43, { fr: 1 }], kiwi: [50, { fr: 1 }], pear: [38, { fr: 1 }],
  nuts: [15, { n: 1 }], peanut: [14, { n: 1 }], pumpkin_seed: [10, { n: 1 }], peanut_butter: [14, { n: 0.6, sg: 1 }], oil: [0, {}],
  inst_noodle: [47, { f: 1.5 }], inst_rice: [85, { f: 0.3 }], onigiri: [80, { f: 0.5, sg: 2 }], whey: [0, { w: 1 }], protein_bar: [40, { f: 1, sg: 3 }],
  c_rice: [83, {}], c_meat: [0, { f: 0.8, sp: 0.5 }], c_veg: [15, { v: 0.8, f: 0.3 }], c_weigh: [0, { f: 0.5, sp: 0.3 }],
  o_baozi: [80, { f: 0.6 }], o_egg: [0, {}], o_soymilk: [34, { so: 1, sg: 4 }], o_jianbing: [75, { f: 1.5 }], o_beefnoodle: [60, { f: 0.5, sp: 0.5 }],
  o_hmj: [75, { f: 1, sp: 0.3 }], o_salad: [35, { v: 1.5 }], o_mlt: [55, { f: 1, sp: 1.5, v: 0.8 }], o_gaifan: [80, { f: 1 }],
  o_youtiao: [75, { f: 2 }], o_latte: [30, { m: 1 }], o_milktea: [65, { sg: 25, m: 0.4, f: 0.5 }], o_cola: [63, { sg: 35 }],
  o_friedchicken: [60, { f: 2 }], o_burger: [66, { f: 1.5, sg: 5 }], o_luosifen: [60, { f: 1.5, sp: 1.5 }],
  o_xiangguo: [50, { f: 1.5, sp: 1.5, v: 0.6 }], o_shaxian: [70, { f: 0.5 }],
};

const r1 = (x) => Math.round(x * 10) / 10;

/** 一个单位的食物：{ a 致痘点数, i 致炎点数, why 主要原因 } */
export function skinOf(f) {
  if (!f) return { a: 0, i: 0, why: "" };
  const row = T[f.id];
  const gi = row ? row[0] : (f.cb || 0) > 5 ? 65 : 0;
  const g = row ? row[1] : {};
  const gl = (gi * (f.cb || 0)) / 100;
  const na = (f.na || 0) / 1000; // 克钠
  const fb = f.fb || 0;
  const part = {
    gl,
    milk: (g.m || 0) * 12 + (g.ms || 0) * 16 + (g.y || 0) * 5,
    whey: (g.w || 0) * 14,
    fry: ((g.f || 0) + (g.pm || 0)) * 8,
    sugar: (g.sg || 0) * 1.2,
    salt: na * 10,
    spicy: (g.sp || 0) * 6,
    fish: (g.o3 || 0) * 14,
    plant: fb * 2 + ((g.v || 0) + (g.fr || 0) * 0.7) * 6,
  };
  let a = 0, i = 0, top = "", topV = 0;
  for (const x of SKIN_FACTORS) {
    const va = part[x.k] * x.wa, vi = part[x.k] * x.wi;
    a += va; i += vi;
    if (va > topV) { topV = va; top = x.n; }
  }
  i += -((g.n || 0) * 6 * 0.4 + (g.so || 0) * 6 * 0.3 + (g.wg || 0) * 6 * 0.35);
  return { a: r1(a), i: r1(i), why: topV >= 4 ? top : "" };
}

/** 一样食物的标签：2 = 容易长痘，-1 = 抗炎、对皮肤友好，0 = 普通 */
export function skinTag(s, qty = 1, k = 0) {
  const a = s.a * qty, i = s.i * qty;
  // 按「每 100 千卡」比较，不然份量大的（比如 100 克干面）会被冤枉
  const dense = k > 0 ? (s.a / k) * 100 : s.a / 1.5;
  if (dense >= 13 && a >= 8) return 2;
  if (a <= 2 && i <= -6) return -1;
  return 0;
}

/** 致痘点数 → 0–100 分 */
export const acneScore = (a) => Math.round(100 * (1 - Math.exp(-Math.max(0, a) / 180)));

/**
 * 一天的分数。items: [{ f, qty }]
 * acne：0–100，越高越容易长痘；infl：0–100，50 是普通，越高越容易发炎，越低越抗炎
 */
export function skinDay(items) {
  let a = 0, i = 0;
  const per = [];
  for (const { f, qty } of items) {
    if (!f) continue;
    const s = skinOf(f);
    a += s.a * qty; i += s.i * qty;
    per.push({ id: f.id, n: f.n, a: r1(s.a * qty), i: r1(s.i * qty), why: s.why });
  }
  const acne = acneScore(a);
  const infl = Math.round(50 + 50 * Math.tanh(i / 120));
  const top = per.filter((x) => x.a >= 6).sort((x, y) => y.a - x.a).slice(0, 3);
  const good = per.filter((x) => x.i <= -6).sort((x, y) => x.i - y.i).slice(0, 3);
  return { acne, infl, a: r1(a), i: r1(i), top, good, level: acne >= 60 ? 2 : acne >= 35 ? 1 : 0, ilevel: infl >= 62 ? 2 : infl >= 45 ? 1 : 0 };
}

// 换一样能明显降分的：高升糖主食 → 低升糖主食；牛奶 → 无糖豆浆
const SWAPS = [
  [["rice", "c_rice", "inst_rice", "bun", "baozi_frozen", "o_baozi", "onigiri"], ["soba", "oats", "sweetpotato", "corn"]],
  [["milk", "milk_skim"], ["soymilk"]],
  [["inst_noodle", "o_jianbing", "o_gaifan"], ["soba", "o_salad"]],
];

/** 给一天找一条最划算的替换建议。items: [{ f, qty, slot }]，换过去的食物要适合那一顿 */
export function skinSwap(items, byId) {
  let best = null;
  for (const { f, qty, slot } of items) {
    if (!f) continue;
    for (const [from, to] of SWAPS) {
      if (!from.includes(f.id)) continue;
      for (const tid of to) {
        const t = byId[tid];
        if (!t || (slot && t.s && !t.s.includes(slot))) continue;
        const save = (skinOf(f).a - skinOf(t).a) * qty;
        if (save > 4 && (!best || save > best.save)) best = { from: f.n, to: t.n, save: Math.round(save), slot: slot || "" };
      }
    }
  }
  return best;
}
