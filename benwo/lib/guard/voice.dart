// 点光球说话：把原生的语音识别接过来。声音不保存；只能联网认的手机，要先问过用户。
import 'dart:async';

import 'package:flutter/services.dart';

import 'guard.dart';

enum VoiceState { off, on }

class _Turn {
  _Turn(this.onText, this.onLevel, this.onEnd);
  final void Function(String) onText, onEnd;
  final void Function(double)? onLevel;
  String text = '';
  bool started = false, stopping = false;
  StreamSubscription<dynamic>? sub;
  Timer? timeout;

  void close() {
    timeout?.cancel();
    sub?.cancel();
  }
}

class Voice {
  static const _ch = MethodChannel('benwo/voice');
  static const _events = EventChannel('benwo/voice/events');
  static _Turn? _now;

  static bool get _has => Guard.android || Guard.ios;

  /// 从点下去到 onEnd 之间都算在听（等权限时也算，免得连点开两次）
  static bool get listening => _now != null;

  static Future<T?> _call<T>(String m, [dynamic arg]) async {
    try {
      return await _ch.invokeMethod<T>(m, arg);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 'device' 手机自己能认；'online' 只能联网认；'none' 认不了（Windows 一直是 none）
  static Future<String> able() async => _has ? await _call<String>('able') ?? 'none' : 'none';

  /// 开始听。返回 ''=开始了；'online'=这台手机只能联网认，要先问用户；'denied'=没给话筒权限；'none'=认不了
  static Future<String> start({bool online = false, required void Function(String text) onText, void Function(double level)? onLevel, required void Function(String finalText) onEnd}) async {
    if (!_has) return 'none';
    // 不等它：_now 要马上换好，紧跟着点的停才接得住
    cancel();
    final t = _now = _Turn(onText, onLevel, onEnd);
    // 先问一声能不能认：没有原生部分时就不去订事件了
    final how = await able();
    if (_now != t) return '';
    if (how == 'none' || (how == 'online' && !online)) {
      _now = null;
      return how;
    }
    t.sub = _events.receiveBroadcastStream().listen((e) => _on(t, e), onError: (_) => _finish(t, t.text));
    final r = await _call<String>('start', {'online': online}) ?? 'none';
    // 等回话的时候已经被取消了
    if (_now != t) return '';
    if (r != '') {
      _now = null;
      t.close();
      return r;
    }
    t.started = true;
    if (t.stopping) _stop(t);
    return '';
  }

  static void _on(_Turn t, dynamic e) {
    // 开始之前到的是上一轮剩下的
    if (_now != t || !t.started || e is! Map) return;
    final text = '${e['text'] ?? ''}';
    switch (e['kind']) {
      case 'text':
        t.text = text;
        t.onText(text);
      case 'level':
        final v = e['level'];
        if (v is num) t.onLevel?.call(v.toDouble().clamp(0.0, 1.0));
      case 'end':
        _finish(t, text.isEmpty ? t.text : text);
      case 'error':
        // 听到过字就当说完了；没听到就是空的
        _finish(t, t.text);
    }
  }

  static void _finish(_Turn t, String text) {
    if (_now != t) return;
    _now = null;
    t.close();
    t.onEnd(text);
  }

  /// 说完了：停下，马上会收到 onEnd
  static Future<void> stop() async {
    final t = _now;
    if (t == null || t.stopping) return;
    t.stopping = true;
    // 还在等开始的话，开始以后再停
    if (t.started) await _stop(t);
  }

  static Future<void> _stop(_Turn t) async {
    // 原生一直不回话也不能让光球卡住
    t.timeout = Timer(const Duration(seconds: 3), () {
      _call<void>('cancel');
      _finish(t, t.text);
    });
    await _call<void>('stop');
  }

  /// 不要了：停下，不回调
  static Future<void> cancel() async {
    final t = _now;
    if (t == null) return;
    _now = null;
    t.close();
    await _call<void>('cancel');
  }
}
