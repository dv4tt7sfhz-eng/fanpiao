"""iPhone 端桥接层：直接复用安卓版的 android_bridge.py（它又复用电脑版的 app/core.py 等解析核心）。

Swift 端通过 C 函数 py_call(函数名, JSON 参数) 调这里的函数，每个函数都收一个 dict、返回 JSON 字符串。
手机上没有 ffmpeg：分开下载的视频流和音频流由 Swift 端用 AVFoundation 合并成 MP4。
YouTube 的 JS 验证交给 Swift 端的 JavaScriptCore（C 模块 _iosnative.js_eval）。
"""
import json
import os
import threading
import time
import traceback

_bridge = None
_jobs = {}
_jobs_lock = threading.Lock()
_next_job = [0]


def _ok(d):
    return json.dumps(d, ensure_ascii=False)


class _JsEngine:
    """给 android_bridge 的 V8 接口换成 iPhone 自带的 JavaScriptCore。"""

    def available(self):
        try:
            import _iosnative
            return True if _iosnative else False
        except Exception:  # noqa: BLE001
            return False

    def evaluate(self, code):
        import _iosnative
        out = _iosnative.js_eval(code)
        if out.startswith('__JSERR__:'):
            raise RuntimeError(out[len('__JSERR__:'):])
        return out


class _MediaCaps:
    """iPhone 上只用 AVFoundation 直接拼接（不转码）：MP4 里放 H.264 / H.265 + AAC。
    AV1、VP9 拼接不稳，先不列出来（YouTube 2K / 4K 只有这两种，所以 iPhone 版最高 1080p）。"""

    def container_for(self, fam, w, h, fps, hdr=False):
        return ''


def init(a):
    """App 启动时调用一次：{files_dir, cache_dir, ca_file}"""
    global _bridge
    if _bridge is not None:
        return _ok({'ok': True})
    ca = a.get('ca_file') or ''
    if ca and os.path.isfile(ca):
        os.environ['SSL_CERT_FILE'] = ca
        os.environ['REQUESTS_CA_BUNDLE'] = ca
    try:
        import android_bridge as b
        b.init(a['files_dir'], a['cache_dir'])
        b.set_media_caps(_MediaCaps())
        try:
            b.set_js_engine(_JsEngine())
        except Exception:  # noqa: BLE001 - 注册失败只影响 YouTube
            traceback.print_exc()
        _bridge = b
        ver = ''
        try:
            import yt_dlp.version
            ver = yt_dlp.version.__version__
        except Exception:  # noqa: BLE001
            pass
        return _ok({'ok': True, 'ytdlp': ver})
    except Exception as e:  # noqa: BLE001
        return _ok({'ok': False, 'error': f'{type(e).__name__}: {e}', 'trace': traceback.format_exc()[-2000:]})


def parse(a):
    try:
        return _bridge.parse(a['url'], probe=False)
    except Exception as e:  # noqa: BLE001
        return _ok({'error': f'解析出错：{e}', 'raw': traceback.format_exc()[-1500:]})


def extract_urls(a):
    try:
        r = _bridge.extract_urls(a.get('text') or '')
        return r if isinstance(r, str) else _ok(list(r))
    except Exception:  # noqa: BLE001
        return _ok([])


class _Job:
    def __init__(self):
        self.done = 0
        self.total = 0
        self.speed = 0
        self.stage = ''
        self.cancelled = False
        self.result = None
        self.t0 = time.monotonic()

    # android_bridge 要的回调接口
    def on_progress(self, done, total, speed, stage=''):
        self.done, self.total, self.speed, self.stage = done, total, speed, stage

    def is_cancelled(self):
        return self.cancelled


def start(a):
    """开始下载：{key, index, out_dir} → {job}"""
    with _jobs_lock:
        _next_job[0] += 1
        jid = _next_job[0]
        job = _jobs[jid] = _Job()

    def run():
        try:
            r = _bridge.download(a['key'], int(a['index']), a['out_dir'], job, want_subs=False)
            job.result = json.loads(r)
        except Exception as e:  # noqa: BLE001
            job.result = {'error': f'下载出错：{e}', 'raw': traceback.format_exc()[-1500:]}

    threading.Thread(target=run, daemon=True, name=f'dl-{jid}').start()
    return _ok({'job': jid})


def poll(a):
    job = _jobs.get(int(a['job']))
    if job is None:
        return _ok({'error': '没有这个任务'})
    return _ok({'done': job.done, 'total': job.total, 'speed': job.speed, 'stage': job.stage,
                'finished': job.result is not None, 'result': job.result})


def cancel(a):
    job = _jobs.get(int(a['job']))
    if job is not None:
        job.cancelled = True
    return _ok({'ok': True})


def forget(a):
    with _jobs_lock:
        _jobs.pop(int(a['job']), None)
    return _ok({'ok': True})


def core_info(a):
    try:
        return _bridge.core_info()
    except Exception as e:  # noqa: BLE001
        return _ok({'error': str(e)})


def dispatch(name, arg_json):
    """C 端统一入口：py_call(name, json) → 这里"""
    fn = globals().get(name)
    if fn is None or name.startswith('_') or name == 'dispatch':
        return _ok({'error': f'没有这个函数：{name}'})
    try:
        a = json.loads(arg_json) if arg_json else {}
    except ValueError:
        a = {}
    return fn(a)
