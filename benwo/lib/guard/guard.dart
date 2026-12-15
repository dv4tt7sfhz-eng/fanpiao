// 和原生守护功能通话的桥：安卓（无障碍服务、拦截页、30秒识别、每小时分析）和 iOS（屏幕使用时间）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/store.dart';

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

/// 信息饮食：营养 / 中性 / 垃圾
String dietOf(String cat) {
  if (cat == 'study' || cat == 'reading') return 'good';
  if (cat == 'shortvideo' || cat == 'feed' || cat == 'game' || cat == 'video' || cat == 'shopping' || cat == 'adult') return 'junk';
  return 'neutral';
}

class Guard {
  static const _ch = MethodChannel('benwo/guard');
  static bool get android => Platform.isAndroid;
  static bool get ios => Platform.isIOS;

  static Future<T?> _call<T>(String m, [dynamic arg]) async {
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

  /// 把设置交给原生：要守护的 App、松紧模式、AI 接口、目标摘要
  static Future<void> pushConfig(AppStore s) async {
    final cfg = {
      ...s.guard.toJson(),
      'llm': s.llm.toJson(),
      'goal': s.goalSummary(),
    };
    await _call('setConfig', jsonEncode(cfg));
  }

  // ---------- 安卓 ----------
  static Future<void> open(String what) async => _call('open', what);

  static Future<List<AppInfo>> listApps() async {
    final r = await _call<String>('apps');
    if (r == null) return [];
    return (jsonDecode(r) as List).whereType<Map>().map((m) => AppInfo('${m['pkg']}', '${m['label']}', '${m['cat']}')).toList();
  }

  /// 用量、拦截记录、每小时分析结果
  static Future<Map<String, dynamic>> data() async {
    final r = await _call<String>('data');
    if (r == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(r) as Map);
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>?> analyzeNow() async {
    final r = await _call<String>('analyzeNow');
    if (r == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(r) as Map);
    } catch (_) {
      return null;
    }
  }

  /// 从拦截页点「去留白」「去读书」等跳回来时，取走要打开的页面
  static Future<String?> takeRoute() => _call<String>('takeRoute');

  // ---------- iOS ----------
  static Future<bool> requestAuth() async => await _call<bool>('requestAuth') ?? false;
  static Future<int> pickApps() async => await _call<int>('pickApps') ?? 0;
  static Future<void> setShield(bool on) async => _call('setShield', on);
  static Future<void> allowFor(int minutes) async => _call('allowFor', minutes);
  static Future<void> setAdult(bool on) async => _call('setAdult', on);
  static Future<void> relockIfNeeded() async => _call('relockIfNeeded');
}
