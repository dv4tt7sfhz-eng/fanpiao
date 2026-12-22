// 把饭票自带 AI 的服务器打成一个文件：server/dist/index.js（零依赖，直接粘贴或上传就能用）
import * as esbuild from "esbuild"; import path from "node:path"; import { fileURLToPath } from "node:url";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
await esbuild.build({ entryPoints: [path.join(root, "server/ai-lite.mjs")], bundle: true, platform: "node", format: "cjs", target: "node18", charset: "utf8", outfile: path.join(root, "server/dist/index.js"),
  footer: { js: 'if (require.main === module) { const p = Number(process.env.FC_SERVER_PORT || process.env.PORT || 9000); module.exports.listen(p).then(() => console.log("饭票 AI 已启动，端口 " + p)); }' }, logLevel: "warning" });
console.log("server/dist/index.js ok");
