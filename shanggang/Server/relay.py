# 阿里云函数计算（Python 事件函数，HTTP 触发器）：有网址的门口，只把 AI 的请求转给服务器。
# 环境变量 UP = https://<服务器>。不存、不打印任何内容；手机不走这里。
import base64, json, os, urllib.error, urllib.request

def handler(event, context):
    e = json.loads(event); h = {k.lower(): v for k, v in (e.get("headers") or {}).items()}
    path = e.get("rawPath") or "/"; method = ((e.get("requestContext") or {}).get("http") or {}).get("method", "GET")
    if not (path == "/" or path.startswith(("/ai/", "/mcp/"))) or method not in ("GET", "POST", "DELETE", "OPTIONS"): return {"statusCode": 404, "body": ""}
    b = e.get("body") or ""; b = base64.b64decode(b) if e.get("isBase64Encoded") else b.encode()
    keep = {k: h[k] for k in ("authorization", "content-type", "accept", "mcp-protocol-version", "mcp-session-id") if k in h}
    r = urllib.request.Request(os.environ["UP"] + path, data=b if method == "POST" else None, headers=keep, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as x: c, t, o = x.status, x.headers.get("Content-Type"), x.read()
    except urllib.error.HTTPError as x: c, t, o = x.code, x.headers.get("Content-Type"), x.read()
    except Exception: c, t, o = 502, "application/json", '{"ok":false,"why":"❌ 上杠的服务器现在没有回应，过一会儿再试"}'.encode()
    return {"statusCode": c, "headers": {"Content-Type": t or "application/json; charset=utf-8", "Cache-Control": "no-store"}, "body": o.decode()}
