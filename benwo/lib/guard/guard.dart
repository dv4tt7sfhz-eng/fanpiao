// 和原生守护功能通话的桥：安卓（无障碍服务、拦截页、30秒识别、本地大脑、每小时分析、屏幕使用时间）
// 和 iOS（屏幕使用时间）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/store.dart';
import '../win/watch.dart';

class AppInfo {
  final String pkg, label, category;
  AppInfo(this.pkg, this.label, this.category);
}

/// 识别出来的类别，和安卓端 Classifier 一致
const categoryNames = {
  'study': '学习',
  'reading': '阅读',
  'chat': '聊天',
  'tool': '工具',
  'news': '新闻资讯',
  'shortvideo': '短视频',
  'feed': '刷信息流',
  'video': '长视频',
  'game': '游戏',
  'shopping': '购物',
  'adult': '成人内容',
  'other': '其他',
};

/// 本地大脑的动作

/// 信息饮食：营养 / 中性 / 垃圾
String dietOf(String cat) {
  if (cat == 'study' || cat == 'reading') return 'good';
  if (cat == 'shortvideo' || cat == 'feed' || cat == 'game' || cat == 'video' || cat == 'shopping' || cat == 'adult') return 'junk';
  return 'neutral';
}

Map<String, dynamic> _obj(String? s) {
  if (s == null) return {};
  try {
    final v = jsonDecode(s);
    return v is Map ? Map<String, dynamic>.from(v) : {};
  } catch (_) {
    return {};
  }
}

class Guard {
  static const _ch = MethodChannel('benwo/guard');

  /// 测试时用来假装是安卓或 iPhone（正常运行时不用）
  static String? testPlatform;
  static bool get android => testPlatform == null ? Platform.isAndroid : testPlatform == 'android';
  static bool get ios => testPlatform == null ? Platform.isIOS : testPlatform == 'ios';
  static bool get win => testPlatform == null ? Platform.isWindows : testPlatform == 'win';

  /// 说「手机」还是「电脑」
  static String get dev => win ? '电脑' : '手机';

  /// 能放背景声的平台
  static bool get sound => android || win;
  static List<AppInfo>? _apps;

  /// iPhone：换路页、共享屏幕页关掉以后，原生会叫一声，让页面重新读一次
  static void onRefresh(void Function() f) => _ch.setMethodCallHandler((c) async {
        if (c.method == 'refresh') f();
      });

  /// 只在调试版截图时用
  static Future<String> demo() async => await _call<String>('demo') ?? '';

  static Future<T?> _call<T>(String m, [dynamic arg]) async {
    if (win && testPlatform == null) {
      try {
        return await Win.me.call(m, arg) as T?;
      } catch (_) {
        return null;
      }
    }
    try {
      return await _ch.invokeMethod<T>(m, arg);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<Map<String, dynamic>> status() async {
    final r = await _call<Map>('status');
    return r == null ? {} : Map<String, dynamic>.from(r);
  }

  /// 把设置交给原生：刷的 App、AI 接口、目标摘要、本地大脑、锁机、提醒
  static Future<void> pushConfig(AppStore s) async {
    final cfg = {
      ...s.guard.toJson(),
      'llm': s.llm.toJson(),
      'goal': s.goalSummary(),
      'brain': s.brain.toJson(),
      'session': s.session?.toJson(),
      'schedules': s.schedules.map((x) => x.toJson()).toList(),
      'remind': s.remindJson(),
      'profile': s.profile?.toJson(),
      'countdowns': s.upcoming().map((c) => c.toJson()).toList(),
    };
    await _call('setConfig', jsonEncode(cfg));
  }

  // ---------- 安卓 ----------
  static Future<void> open(String what) async => _call('open', what);

  /// 通知攒着给：{today: 今天攒了几条, next: 下一次几点给}
  static Future<Map<String, dynamic>> batch() async => _obj(await _call<String>('batch'));

  static Future<List<AppInfo>> listApps({bool fresh = false}) async {
    if (_apps != null && !fresh) return _apps!;
    final r = await _call<String>('apps');
    if (r == null) return [];
    final list = (jsonDecode(r) as List).whereType<Map>().map((m) => AppInfo('${m['pkg']}', '${m['label']}', '${m['cat']}')).toList();
    list.sort((a, b) => a.label.compareTo(b.label));
    return _apps = list;
  }

  /// 用量、拦截记录、每小时分析结果、本地大脑的判断记录
  static Future<Map<String, dynamic>> data() async => _obj(await _call<String>('data'));

  static Future<Map<String, dynamic>?> analyzeNow() async {
    final r = await _call<String>('analyzeNow');
    return r == null ? null : _obj(r);
  }

  /// 从拦截页点「去留白」「去读书」等跳回来时，取走要打开的页面
  static Future<String?> takeRoute() => _call<String>('takeRoute');

  /// 电脑：开机自动启动
  static Future<bool> autostart(bool on) async => await _call<bool>('autostart', on) ?? false;

  // ---------- 三条路（安卓、iPhone、电脑） ----------
  /// 三条路现在的样子；没有原生部分时是空的
  static Future<Map<String, dynamic>> roads() async => _obj(await _call<String>('roads'));

  /// 在三条路上做一个操作。返回空字符串表示成功，否则是给人看的原因
  static Future<String> roadsDo(Map<String, dynamic> op) async => await _call<String>('roadsDo', jsonEncode(op)) ?? '这台手机还不支持。';

  /// 现在该读的那一页
  static Future<({String title, String text})> page() async {
    final m = _obj(await roadsDo({'op': 'page'}));
    return (title: '${m['title'] ?? ''}', text: '${m['text'] ?? ''}');
  }

  /// 选一本自己的书（txt）放进来。返回空字符串表示放好了或者取消了，否则是原因
  static Future<String> pickBook() async => await _call<String>('pickBook') ?? '';

  /// 最常刷的时刻：{granted, peaks: [{h, min}]}，多的在前
  static Future<Map<String, dynamic>> usagePeaks() async => _obj(await _call<String>('usagePeaks'));

  static Future<bool> launch(String pkg) async => await _call<bool>('launch', pkg) ?? false;
  static Future<bool> dial(String number) async => await _call<bool>('dial', number) ?? false;
  static Future<bool> sms(String number) async => await _call<bool>('sms', number) ?? false;

  /// 系统记录的屏幕使用时间（要先打开「使用情况访问权限」）
  static Future<Map<String, dynamic>> usageDaily(int days) async => _obj(await _call<String>('usageDaily', days));

  // ---------- 本地大脑 ----------
  static Future<Map<String, dynamic>> brainStatus() async => _obj(await _call<String>('brainStatus'));
  static Future<String> modelDownload(String id, String src, bool cellular) async =>
      await _call<String>('modelDownload', {'id': id, 'src': src, 'cellular': cellular}) ?? '没能开始下载';
  static Future<void> modelCancel(String id) async => _call('modelCancel', id);
  static Future<void> modelDelete(String id) async => _call('modelDelete', id);
  static Future<void> brainUnload() async => _call('brainUnload');
  static Future<void> brainReset() async => _call('brainReset');

  /// 试一试：返回 {loadMs, decision, backend}；失败时抛出带原因的异常
  static Future<Map<String, dynamic>> brainTest() async {
    try {
      return _obj(await _ch.invokeMethod<String>('brainTest'));
    } on PlatformException catch (e) {
      throw Exception(e.message ?? '本地大脑出错了');
    } on MissingPluginException {
      throw Exception('这台手机不支持本地大脑');
    }
  }

  /// 用本地大脑要一个 JSON（离线排计划、写报告）
  static Future<Map<String, dynamic>> brainChat(String system, String user, {int maxOut = 2048}) async {
    try {
      final r = await _ch.invokeMethod<String>('brainChat', {'system': system, 'user': user, 'maxOut': maxOut});
      return _obj(r);
    } on PlatformException catch (e) {
      throw Exception(e.message ?? '本地大脑出错了');
    } on MissingPluginException {
      throw Exception('这台手机不支持本地大脑');
    }
  }

  // ---------- 防冲动卸载（安卓，可选的设备管理） ----------
  static Future<void> adminRequest() async => _call('adminRequest');

  // ---------- 守护体检（安卓） ----------
  static Future<Map<String, dynamic>> selfTest() async {
    final r = await _call<String>('selfTest');
    if (r == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(r) as Map);
    } catch (_) {
      return {};
    }
  }

  // ---------- 备份和恢复（安卓） ----------
  /// 存到手机「下载/本我」文件夹，返回保存的位置；失败抛出原因
  static Future<String> backupSave(String name, String json) async {
    try {
      if (win && testPlatform == null) return await Win.me.call('backupSave', {'name': name, 'json': json}) as String;
      return await _ch.invokeMethod<String>('backupSave', {'name': name, 'json': json}) ?? '';
    } on PlatformException catch (e) {
      throw Exception(e.message ?? '保存失败');
    } on MissingPluginException {
      throw Exception('这台手机不支持保存文件');
    }
  }

  /// 让你选一个备份文件，返回文件内容；没选就是 null
  static Future<String?> backupPick() => _call<String>('backupPick');

  // ---------- 白噪音（安卓） ----------
  /// type：off / white / pink / brown
  static Future<String> noise(String type) async => await _call<String>('noise', type) ?? 'off';
  static Future<String> noiseType() async => await _call<String>('noiseType') ?? 'off';

  // ---------- iOS ----------
  static Future<bool> requestAuth() async => await _call<bool>('requestAuth') ?? false;
  static Future<int> pickApps() async => await _call<int>('pickApps') ?? 0;
  static Future<void> setShield(bool on) async => _call('setShield', on);
  /// 专注、见面时锁住选好的 App，到点系统自己解开；0 = 提前结束
  static Future<void> lockFor(int minutes) async => _call('lockFor', minutes);
  static Future<void> allowFor(int minutes) async => _call('allowFor', minutes);
  static Future<void> setAdult(bool on) async => _call('setAdult', on);
  static Future<void> relockIfNeeded() async => _call('relockIfNeeded');
}
