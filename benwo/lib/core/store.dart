// 全局数据：存在手机本地（shared_preferences），改动后同步一份给安卓/iOS 原生的守护服务。
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../guard/guard.dart';
import 'dates.dart';
import 'models.dart';

class AppStore extends ChangeNotifier {
  static const _key = 'benwo.data.v1';
  SharedPreferences? _sp;
  bool loaded = false;

  Profile? profile;
  List<Goal> goals = [];
  String? activeId;
  LlmConfig llm = LlmConfig();
  GuardConfig guard = GuardConfig();
  List<WeeklyReport> reports = [];
  List<Note> notes = [];

  Goal? get active {
    for (final g in goals) {
      if (g.id == activeId) return g;
    }
    return goals.isEmpty ? null : goals.first;
  }

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    final raw = _sp!.getString(_key);
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map;
        profile = m['profile'] is Map ? Profile.fromJson(m['profile'] as Map) : null;
        goals = (m['goals'] as List? ?? []).whereType<Map>().map(Goal.fromJson).toList();
        activeId = m['activeId'] as String?;
        if (m['llm'] is Map) llm = LlmConfig.fromJson(m['llm'] as Map);
        if (m['guard'] is Map) guard = GuardConfig.fromJson(m['guard'] as Map);
        reports = (m['reports'] as List? ?? []).whereType<Map>().map(WeeklyReport.fromJson).toList();
        notes = (m['notes'] as List? ?? []).whereType<Map>().map(Note.fromJson).toList();
      } catch (_) {
        // 数据坏了就从空白开始，不让 App 打不开
      }
    }
    loaded = true;
    notifyListeners();
    await Guard.pushConfig(this);
  }

  Future<void> save() async {
    notifyListeners();
    final m = {
      'profile': profile?.toJson(),
      'goals': goals.map((g) => g.toJson()).toList(),
      'activeId': activeId,
      'llm': llm.toJson(),
      'guard': guard.toJson(),
      'reports': reports.take(30).map((r) => r.toJson()).toList(),
      'notes': notes.take(300).map((n) => n.toJson()).toList(),
    };
    await _sp?.setString(_key, jsonEncode(m));
    await Guard.pushConfig(this);
  }

  DayPlan? dayOf(Goal g, String d) {
    for (final x in g.plan?.days ?? <DayPlan>[]) {
      if (x.date == d) return x;
    }
    return null;
  }

  /// 第几周（从计划开始那天算起，第1周=开始当天起的7天）
  int weekNo(Goal g, String t) {
    final s = g.plan?.start ?? ymd(DateTime.fromMillisecondsSinceEpoch(g.created));
    return daysBetween(s, t) ~/ 7 + 1;
  }

  WeekPlan? currentWeek(Goal g, String t) {
    final w = g.plan?.weeks ?? [];
    final n = weekNo(g, t);
    return n >= 1 && n <= w.length && n <= 26 ? w[n - 1] : null;
  }

  /// 给原生守护服务用的目标摘要：今天完成情况、是否落后、本周目标
  Map<String, dynamic> goalSummary() {
    final g = active;
    if (g == null) return {};
    final t = todayStr();
    final ts = dayOf(g, t)?.tasks ?? [];
    final now = nowHm();
    final behind = ts.where((k) => !k.done && !k.skip && k.time.compareTo(now) < 0).length;
    final w = currentWeek(g, t);
    return {
      'title': g.title,
      'week': w == null ? '' : '${w.focus}；目标：${w.target}',
      'todayDone': ts.where((k) => k.done).length,
      'todayTotal': ts.length,
      'behind': behind > 0,
      'nextTask': ts.where((k) => !k.done && !k.skip).map((k) => '${k.time} ${k.title}').firstOrNull ?? '',
    };
  }
}
