// 饭票自带 AI 的小服务器：不用注册账号，密钥只放在这里，不进安装包。
// 打包成一个文件：node tools/build-server.mjs → server/dist/index.js
//   放阿里云「函数计算」：内置运行时 Node.js 20，入口 index.handler，HTTP 触发器
//   放自己的电脑或服务器：AI_API_KEY=sk-xxx node index.js（默认端口 9000）
// 环境变量：
//   AI_API_KEY   必填，模型密钥
//   AI_BASE_URL  默认 https://api.deepseek.com
//   AI_MODEL     默认 deepseek-flash
//   PER_DEVICE   每台手机每天最多几次，默认 10
//   DAILY_TOTAL  所有人加起来每天最多几次，默认 500（防止钱被刷光）
import http from "node:http";
import { cleanPayload, aiPlanMessages, cleanAIPlan } from "../www/js/aiplan.js";

const VERSION = "1.0.0";
const MAX_BODY = 120 * 1024;

export function createApp(env = process.env) {
  const AI = { base: (env.AI_BASE_URL || "https://api.deepseek.com").replace(/\/+$/, ""), key: (env.AI_API_KEY || "").trim(), model: env.AI_MODEL || "deepseek-flash" };
  const per = Number(env.PER_DEVICE || 10), total = Number(env.DAILY_TOTAL || 500), perIP = Number(env.PER_IP || 200);
  // 次数只记在内存里（不存任何人的资料）；真正的上限是模型账户里预先充的钱
  let count = { day: "", all: 0, dev: new Map(), ip: new Map() };
  const today = () => new Date(Date.now() + 8 * 3600e3).toISOString().slice(0, 10);
  const roll = () => { const d = today(); if (count.day !== d) count = { day: d, all: 0, dev: new Map(), ip: new Map() }; };

  // 统一的入口：方法、路径、正文、IP → {code, body}
  return async function handle(method, path, text, ip = "") {
    if (method === "OPTIONS") return { code: 204, body: null };
    if (method === "GET" && /^\/(v1\/health)?$/.test(path)) return { code: 200, body: { name: "饭票 AI", version: VERSION, ready: !!AI.key } };
    if (method !== "POST" || path !== "/v1/plan") return { code: 404, body: { error: "没有这个接口" } };
    if (!AI.key) return { code: 501, body: { error: "服务器还没填 AI 密钥" } };
    if (text.length > MAX_BODY) return { code: 413, body: { error: "内容太大" } };
    let b; try { b = JSON.parse(text); } catch (e) { return { code: 400, body: { error: "请求不是合法的 JSON" } }; }
    const dev = String((b && b.device) || "");
    if (!/^[A-Za-z0-9-]{16,64}$/.test(dev)) return { code: 400, body: { error: "缺少 device" } };
    const c = cleanPayload(b.payload);
    if (!c.ok) return { code: 400, body: { error: c.error } };
    roll();
    const used = count.dev.get(dev) || 0, usedIP = count.ip.get(ip) || 0;
    if (used >= per) return { code: 429, body: { error: `今天让 AI 排了 ${per} 次，明天再来` } };
    if (count.all >= total || (ip && usedIP >= perIP)) return { code: 429, body: { error: "今天用 AI 的人太多了，先用饭票自己的排法" } };
    count.dev.set(dev, used + 1); count.ip.set(ip, usedIP + 1); count.all++;
    const back = () => { count.dev.set(dev, Math.max(0, (count.dev.get(dev) || 1) - 1)); count.all = Math.max(0, count.all - 1); }; // 没排成的不算次数

    const body = { model: AI.model, messages: aiPlanMessages(c.p), temperature: 1.0, max_tokens: 2000, response_format: { type: "json_object" } };
    if (/deepseek/.test(AI.base)) body.thinking = { type: "disabled" }; // 不要先「思考」：又慢又贵
    let r;
    try { r = await fetch(AI.base + "/chat/completions", { method: "POST", headers: { "Content-Type": "application/json", Authorization: "Bearer " + AI.key }, body: JSON.stringify(body), signal: AbortSignal.timeout(50000) }); }
    catch (e) { back(); return { code: 502, body: { error: "服务器连不上 AI" } }; }
    if (!r.ok) { back(); return { code: 502, body: { error: r.status === 402 ? "AI 账户没钱了" : r.status === 401 ? "服务器上的 AI 密钥不对" : `AI 出错（${r.status}）` } }; }
    let plan = null, u = {};
    try { const d = await r.json(); u = d.usage || {}; const t = d.choices[0].message.content || ""; const a = t.indexOf("{"), z = t.lastIndexOf("}"); plan = cleanAIPlan(JSON.parse(t.slice(a, z + 1))); } catch (e) {}
    if (!plan) return { code: 502, body: { error: "AI 的回答看不懂" } };
    return { code: 200, body: { plan, left: per - used - 1, tokens: { in: u.prompt_tokens || 0, out: u.completion_tokens || 0 } } };
  };
}

const HEAD = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store", "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET,POST,OPTIONS", "Access-Control-Allow-Headers": "Content-Type" };

// 阿里云函数计算（内置运行时 Node.js + HTTP 触发器）
let app = null;
export async function handler(event) {
  app = app || createApp();
  let e = {}; try { e = JSON.parse(Buffer.isBuffer(event) || event instanceof Uint8Array ? Buffer.from(event).toString("utf8") : typeof event === "string" ? event : JSON.stringify(event || {})); } catch (x) {}
  const h = (e.requestContext && e.requestContext.http) || {};
  const text = e.isBase64Encoded ? Buffer.from(e.body || "", "base64").toString("utf8") : String(e.body || "");
  const r = await app(h.method || "GET", (e.rawPath || h.path || "/").replace(/\/+$/, "") || "/", text, h.sourceIp || "");
  return { statusCode: r.code, headers: HEAD, isBase64Encoded: false, body: r.body ? JSON.stringify(r.body) : "" };
}

// 普通电脑 / 云服务器
export function listen(port, env) {
  const run = createApp(env);
  const srv = http.createServer((req, res) => {
    const chunks = []; let n = 0, dead = false;
    req.on("data", (c) => { n += c.length; if (n > MAX_BODY && !dead) { dead = true; res.writeHead(413, HEAD); res.end('{"error":"内容太大"}'); } else if (!dead) chunks.push(c); });
    req.on("end", async () => { if (dead) return;
      let r; try { r = await run(req.method, new URL(req.url, "http://x").pathname.replace(/\/+$/, "") || "/", Buffer.concat(chunks).toString("utf8"), req.socket.remoteAddress || ""); } catch (e) { r = { code: 500, body: { error: "服务器内部错误" } }; }
      res.writeHead(r.code, HEAD); res.end(r.body ? JSON.stringify(r.body) : ""); });
  });
  return new Promise((ok) => srv.listen(port, "0.0.0.0", () => ok(srv)));
}
