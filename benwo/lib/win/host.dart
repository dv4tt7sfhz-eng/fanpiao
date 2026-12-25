// 和 Windows 原生部分（windows/runner/host.cpp）说话。
import 'package:flutter/services.dart';

/// 前台窗口的样子
class Snap {
  final int hwnd, idle;
  final bool own, full, covering, visible;
  final String exe, title, cls;

  /// 程序文件里写的名字（「微信」「Visual Studio Code」）
  final String desc;
  const Snap({this.hwnd = 0, this.idle = 0, this.own = false, this.full = false, this.covering = false, this.visible = false, this.exe = '', this.title = '', this.cls = '', this.desc = ''});
  factory Snap.of(Map m) => Snap(
        hwnd: m['hwnd'] is int ? m['hwnd'] as int : 0,
        idle: m['idle'] is int ? m['idle'] as int : 0,
        own: m['own'] == true,
        full: m['full'] == true,
        covering: m['covering'] == true,
        visible: m['visible'] == true,
        exe: '${m['exe'] ?? ''}',
        title: '${m['title'] ?? ''}',
        cls: '${m['cls'] ?? ''}',
        desc: '${m['desc'] ?? ''}',
      );
}

class WinHost {
  static const ch = MethodChannel('benwo/win');

  static Future<T?> _call<T>(String m, [Map<String, Object?>? a]) async {
    try {
      return await ch.invokeMethod<T>(m, a);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<Snap> snap() async => Snap.of(await _call<Map>('snap') ?? const {});
  /// 读网址要问浏览器，偶尔会很慢：最多等 2 秒
  static Future<String> url(int hwnd) async => await _call<String>('url', {'hwnd': hwnd}).timeout(const Duration(seconds: 2), onTimeout: () => null) ?? '';
  static Future<void> cover(int hwnd, {bool minimize = false}) => _call('cover', {'hwnd': hwnd, 'minimize': minimize});
  static Future<void> reveal() => _call('reveal');
  static Future<void> uncover({int minimize = 0, int back = 0, bool stay = false}) => _call('uncover', {'minimize': minimize, 'back': back, 'stay': stay});
  static Future<void> quit() => _call('quit');
  static Future<void> front() => _call('front');
  static Future<void> show() => _call('show');
  static Future<void> minimize(int hwnd) => _call('minimize', {'hwnd': hwnd});
  /// 托盘菜单最上面那一行「下一件」；空的就不显示
  static Future<void> next(String text, String route) => _call('next', {'text': text, 'route': route});
  static Future<void> canQuit(bool on) => _call('canQuit', {'on': on});
  static Future<void> sound(String path, {bool loop = true}) => _call('sound', {'path': path, 'loop': loop});
  static Future<void> notify(String title, String text, [String route = '']) => _call('notify', {'title': title, 'text': text, 'route': route});
  static Future<bool> autostart([bool? on]) async => await _call<bool>('autostart', on == null ? const {} : {'on': on}) ?? false;
  static Future<String> pick(String kind) async => await _call<String>('pick', {'kind': kind}) ?? '';
  static Future<String> decode(Uint8List bytes) async => await _call<String>('decode', {'bytes': bytes}) ?? '';
  static Future<bool> open(String path) async => await _call<bool>('open', {'path': path}) ?? false;
  static Future<Map<String, String>> resolve(List<String> links) async {
    final r = await _call<Map>('resolve', {'paths': links});
    return r == null ? {} : {for (final e in r.entries) '${e.key}': '${e.value}'};
  }
}
