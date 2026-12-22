// 全局数据：存在手机本地（shared_preferences），改动后同步一份给安卓/iOS 原生的守护服务。
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/bigfive.dart';
import '../data/challenges.dart';
import '../guard/guard.dart';
import 'cooldown.dart';
import 'dates.dart';
import 'models.dart';
import 'more_models.dart';
import 'rulebook.dart';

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

  // ---------- 第二版 ----------
  List<Habit> habits = [];
  List<LockSchedule> schedules = [];
  LockSession? session;
  List<FocusLog> focusLogs = [];
  List<BigFiveResult> bigFive = [];
  String growthTrait = '';
  List<ChallengeLog> challengeLogs = [];
  List<DayReview> reviews = [];
  List<Person> people = [];
  List<Countdown> countdowns = [];
  BrainSettings brain = BrainSettings();
  String reviewAt = '21:30';
  int retestDays = 60;
  int tipShift = 0;
  bool onboardDone = false;

  /// 「三条路」的第一次设置做过没有
  bool roadsReady = false;

  /// 冷静期里还没生效的改松（到点自动生效，可以撤回）
  List<PendingChange> pendingGuard = [];

  /// 上一次保存时守护设置的样子（用来看这次改松了哪里）
  Map<String, dynamic>? _guardSnap;

  /// 这次保存有几处改松被放进了冷静期（给界面提示用）
  int justDelayed = 0;

  int lastBackup = 0;

  /// 本地大脑是否可以用（模型已下载并打开）；由「本地大脑」页面刷新
  bool brainReady = false;

  Goal? get active {
    for (final g in goals) {
      if (g.id == activeId) return g;
    }
    return goals.isEmpty ? null : goals.first;
  }

  List<T> _list<T>(Map m, String k, T Function(Map) f) => (m[k] as List? ?? []).whereType<Map>().map(f).toList();

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    final raw = _sp!.getString(_key);
    if (raw != null) {
      try {
        _fromMap(jsonDecode(raw) as Map);
      } catch (_) {
        // 数据坏了就从空白开始，不让 App 打不开
      }
    }
    _guardSnap = _copy(guard.toJson());
    loaded = true;
    notifyListeners();
    await Guard.pushConfig(this);
  }

  void _fromMap(Map m) {
    profile = m['profile'] is Map ? Profile.fromJson(m['profile'] as Map) : null;
    goals = _list(m, 'goals', Goal.fromJson);
    activeId = m['activeId'] as String?;
    llm = m['llm'] is Map ? LlmConfig.fromJson(m['llm'] as Map) : LlmConfig();
    guard = m['guard'] is Map ? GuardConfig.fromJson(m['guard'] as Map) : GuardConfig();
    reports = _list(m, 'reports', WeeklyReport.fromJson);
    notes = _list(m, 'notes', Note.fromJson);
    habits = _list(m, 'habits', Habit.fromJson);
    schedules = _list(m, 'schedules', LockSchedule.fromJson);
    session = m['session'] is Map ? LockSession.fromJson(m['session'] as Map) : null;
    focusLogs = _list(m, 'focusLogs', FocusLog.fromJson);
    bigFive = _list(m, 'bigFive', BigFiveResult.fromJson);
    growthTrait = '${m['growthTrait'] ?? ''}';
    challengeLogs = _list(m, 'challengeLogs', ChallengeLog.fromJson);
    reviews = _list(m, 'reviews', DayReview.fromJson);
    people = _list(m, 'people', Person.fromJson);
    countdowns = _list(m, 'countdowns', Countdown.fromJson);
    brain = m['brain'] is Map ? BrainSettings.fromJson(m['brain'] as Map) : BrainSettings();
    reviewAt = '${m['reviewAt'] ?? '21:30'}';
    retestDays = m['retestDays'] is int ? m['retestDays'] as int : 60;
    tipShift = m['tipShift'] is int ? m['tipShift'] as int : 0;
    onboardDone = m['onboardDone'] == true;
    roadsReady = m['roadsReady'] == true;
    pendingGuard = (m['pendingGuard'] is List ? m['pendingGuard'] as List : []).whereType<Map>().map(PendingChange.fromJson).toList();
    lastBackup = m['lastBackup'] is int ? m['lastBackup'] as int : 0;
  }

  Map<String, dynamic> _toMap() => {
        'profile': profile?.toJson(),
        'goals': goals.map((g) => g.toJson()).toList(),
        'activeId': activeId,
        'llm': llm.toJson(),
        'guard': guard.toJson(),
        'reports': reports.take(30).map((r) => r.toJson()).toList(),
        'notes': notes.take(500).map((n) => n.toJson()).toList(),
        'habits': habits.map((h) => h.toJson()).toList(),
        'schedules': schedules.map((x) => x.toJson()).toList(),
        'session': session?.toJson(),
        'focusLogs': focusLogs.take(500).map((x) => x.toJson()).toList(),
        'bigFive': bigFive.take(30).map((x) => x.toJson()).toList(),
        'growthTrait': growthTrait,
        'challengeLogs': challengeLogs.take(400).map((x) => x.toJson()).toList(),
        'reviews': reviews.take(400).map((x) => x.toJson()).toList(),
        'people': people.map((x) => x.toJson()).toList(),
        'countdowns': countdowns.map((x) => x.toJson()).toList(),
        'brain': brain.toJson(),
        'reviewAt': reviewAt,
        'retestDays': retestDays,
        'tipShift': tipShift,
        'onboardDone': onboardDone,
        'roadsReady': roadsReady,
        'pendingGuard': pendingGuard.map((p) => p.toJson()).toList(),
        'lastBackup': lastBackup,
      };

  static Map<String, dynamic> _copy(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  /// 冷静期：到点的改松先生效；这次新改松的排进去（看的是改之前的冷静期设置，所以「把冷静期改短」本身也要等）
  Future<void> _cool() async {
    justDelayed = 0;
    final snap = _guardSnap;
    if (snap == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cur = _copy(guard.toJson());
    for (final p in pendingGuard.where((p) => p.at <= now)) {
      Cooldown.put(snap, p.path, p.value);
      Cooldown.put(cur, p.path, p.value);
    }
    pendingGuard.removeWhere((p) => p.at <= now);
    // 名单还有改动在等的时候又改了名单：把这次的增减也记到等着的那一条上，到点生效时才不会丢
    pendingGuard = [for (final p in pendingGuard) Cooldown.follow(p, snap, cur)];
    final hours = snap['coolHours'] is int ? snap['coolHours'] as int : 0;
    if (hours > 0) {
      await RuleBook.all();
      final d = Cooldown.split(snap, cur, now + hours * 3600000);
      for (var p in d) {
        // 名单类的改动要和还没生效的那一条合起来，否则后改的会把先改的挤掉
        for (final x in pendingGuard.where((x) => x.path == p.path && (p.path == 'skipApps' || p.path == 'packages'))) {
          final a = x.value is List ? x.value as List : const [], n = p.value is List ? p.value as List : const [];
          final v = p.path == 'skipApps' ? {...a, ...n}.toList() : n.where(a.contains).toList();
          p = PendingChange(p.path, v, p.at, p.desc);
        }
        pendingGuard.removeWhere((x) => x.path == p.path);
        pendingGuard.add(p);
      }
      justDelayed = d.length;
    }
    guard = GuardConfig.fromJson(cur);
  }

  /// 撤回一条还在冷静期里的改松
  Future<void> revokePending(PendingChange p) async {
    pendingGuard.remove(p);
    await save();
  }

  /// 冷静期里：这个 App 什么时候起不算「刷的 App」了（没有在等就是 null）
  int? leavingAt(String pkg) {
    for (final p in pendingGuard) {
      final v = p.value is List ? p.value as List : const [];
      if (p.path == 'skipApps' && v.contains(pkg) && !guard.skipApps.contains(pkg)) return p.at;
      if (p.path == 'packages' && !v.contains(pkg) && guard.packages.contains(pkg)) return p.at;
    }
    return null;
  }

  /// 又想把它算回去：从还没生效的改动里拿出来（改严，马上算数）
  void keepScrolling(String pkg) {
    bool same(List a, List b) => a.length == b.length && a.every(b.contains);
    for (var i = pendingGuard.length - 1; i >= 0; i--) {
      final p = pendingGuard[i];
      if (p.path != 'skipApps' && p.path != 'packages') continue;
      final v = [...(p.value is List ? p.value as List : const [])];
      final cur = p.path == 'skipApps' ? guard.skipApps : guard.packages;
      if (p.path == 'skipApps') {
        v.remove(pkg);
      } else if (cur.contains(pkg) && !v.contains(pkg)) {
        v.add(pkg);
      }
      if (same(v, cur)) {
        pendingGuard.removeAt(i);
      } else {
        pendingGuard[i] = PendingChange(p.path, v, p.at, p.desc);
      }
    }
  }

  Future<void> save() async {
    await _cool();
    _guardSnap = _copy(guard.toJson());
    notifyListeners();
    await _sp?.setString(_key, jsonEncode(_toMap()));
    await Guard.pushConfig(this);
  }

  // ---------- 备份和恢复 ----------
  /// 导出备份：所有计划、打卡、复盘、测试结果……为了安全，不包含 AI 的 API Key
  String exportBackup() {
    final m = _toMap();
    final l = Map<String, dynamic>.from(m['llm'] as Map)..['apiKey'] = '';
    m['llm'] = l;
    m['session'] = null;
    return jsonEncode({'app': 'benwo', 'backupVersion': 2, 'exportedAt': DateTime.now().toIso8601String(), 'data': m});
  }

  /// 从备份恢复：成功返回 null，失败返回原因。现在手机上的 API Key 会保留
  Future<String?> importBackup(String raw) async {
    Map m;
    try {
      final j = jsonDecode(raw.trim());
      if (j is! Map || j['app'] != 'benwo' || j['data'] is! Map) return '这不是「本我」的备份文件';
      m = j['data'] as Map;
    } catch (_) {
      return '备份内容不完整，没法读出来';
    }
    final key = llm.apiKey;
    final old = _toMap();
    final ready = roadsReady;
    try {
      if (m['goals'] is! List) throw const FormatException('备份里没有数据');
      _fromMap(m);
      // 旧版本的备份里没有这一项，做过的设置不用再做一遍
      roadsReady = roadsReady || ready;
      if (llm.apiKey.isEmpty) llm.apiKey = key;
    } catch (e) {
      _fromMap(old);
      return '恢复失败：${'$e'.replaceFirst('FormatException: ', '')}';
    }
    await save();
    return null;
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
  /// 还没到的倒数日（加上当前目标的截止日期），近的在前
  List<Countdown> upcoming() {
    final t = todayStr();
    final out = countdowns.where((c) => c.date.compareTo(t) >= 0).toList();
    final g = active;
    if (g != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(g.deadline) && g.deadline.compareTo(t) >= 0) {
      out.add(Countdown(id: 'goal', title: g.title, date: g.deadline));
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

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
      // 原生那边按现在的时间重新算「有没有任务过了时间」，不用等 App 再打开
      'date': t,
      'tasks': ts.map((k) => {'time': k.time, 'title': k.title, 'done': k.done, 'skip': k.skip}).toList(),
    };
  }

  // ---------- 复盘 ----------
  DayReview? reviewOf(String d) {
    for (final r in reviews) {
      if (r.date == d) return r;
    }
    return null;
  }

  // ---------- 大五人格 ----------
  BigFiveResult? get lastBigFive => bigFive.isEmpty ? null : bigFive.first;
  String get trait => growthTrait.isNotEmpty ? growthTrait : (lastBigFive == null ? '' : bfWeakest(lastBigFive!.scores));
  String get retestDue {
    final r = lastBigFive;
    if (r == null) return '';
    return addDays(ymd(DateTime.fromMillisecondsSinceEpoch(r.t)), retestDays);
  }

  // ---------- 每日小挑战 ----------
  int get challengesDone => challengeLogs.where((c) => c.done).length;
  ChallengeLog? challengeLogOf(String d) {
    for (final c in challengeLogs) {
      if (c.date == d) return c;
    }
    return null;
  }

  /// 今天的挑战：已经有记录就用记录里的，没有就按方面和级别挑一个
  Challenge? challengeFor(String d, {int skip = 0}) {
    final tr = trait;
    if (tr.isEmpty) return null;
    final log = challengeLogOf(d);
    if (log != null && skip == 0) return challengeById(log.id);
    final recent = challengeLogs.take(14).map((c) => c.id).toSet();
    if (log != null) recent.add(log.id);
    final done = challengeLogs.where((c) => c.done && c.trait == tr).length;
    return pickChallenge(tr, challengeLevel(done), d, recent, skip: skip);
  }

  Future<void> setChallenge(String d, Challenge c, {bool? done, bool? skip, String? note}) async {
    var log = challengeLogOf(d);
    if (log == null || log.id != c.id) {
      challengeLogs.removeWhere((x) => x.date == d);
      log = ChallengeLog(date: d, id: c.id, trait: c.trait);
      challengeLogs.insert(0, log);
    }
    if (done != null) log.done = done;
    if (skip != null) log.skip = skip;
    if (note != null) log.note = note;
    await save();
  }

  // ---------- 锁机 ----------
  /// 原生那边提前结束了锁机（在拦截页上点了「提前结束」）：记下来，清掉
  Future<void> syncSession(Map<String, dynamic> data) async {
    final s = session;
    if (s == null) return;
    final ended = data['endedLocks'] is Map ? data['endedLocks'] as Map : const {};
    if (ended.containsKey(s.id)) {
      final t = ended[s.id] is int ? ended[s.id] as int : DateTime.now().millisecondsSinceEpoch;
      finishSession(completed: false, at: t);
      await save();
    }
  }

  /// 结束当前的专注 / 见面，记一条记录
  FocusLog? finishSession({required bool completed, int? at, String note = '', int feel = 0}) {
    final s = session;
    if (s == null) return null;
    final end = at ?? DateTime.now().millisecondsSinceEpoch;
    final hi = s.end > s.start ? s.end : s.start;
    final e = end < s.start ? s.start : (end > hi ? hi : end);
    final mins = (s.focusedMs(e) / 60000).round();
    final log = FocusLog(
        t: s.start, minutes: mins, planned: s.cycle ? s.work * s.rounds : s.minutes, kind: s.kind, title: s.title, who: s.who, completed: completed, note: note, feel: feel);
    focusLogs.insert(0, log);
    session = null;
    return log;
  }

  /// 今天所有在锁机中的定时（给界面显示）
  (LockSchedule, DateTime)? activeSchedule() {
    final now = DateTime.now();
    for (final x in schedules) {
      final u = x.activeUntil(now);
      if (u != null) return (x, u);
    }
    return null;
  }

  // ---------- 提醒（交给原生守护服务按时发通知） ----------
  Map<String, dynamic> remindJson() {
    final t = todayStr();
    // 最近的复盘心情（今天或昨天的），给「心情不好时别靠刷」这条规则用
    var mood = 0;
    for (final d in [t, addDays(t, -1)]) {
      final r = reviewOf(d);
      if (r != null) {
        mood = r.mood;
        break;
      }
    }
    return {
      'mood': mood,
      'reviewAt': reviewAt,
      'reviewDone': reviewOf(t) != null ? t : '',
      'retestDue': retestDue,
      'habits': habits
          .where((h) => !h.archived && h.time.isNotEmpty && h.on(t))
          .map((h) => {'id': h.id, 'name': h.name, 'cue': h.cue, 'time': h.time, 'done': h.doneOn(t)})
          .toList(),
    };
  }

  // ---------- 本周统计（报告页、每周体检报告用） ----------
  /// 这周冲动冲浪平均让冲动降了几分 × 10（记录写的是「8→4」）
  int _urgeDrop10(int from) {
    final drops = <int>[];
    for (final n in notes.where((n) => n.kind == 'urge' && n.t >= from)) {
      final p = n.text.split('→');
      final a = p.length == 2 ? int.tryParse(p[0]) : null, b = p.length == 2 ? int.tryParse(p[1]) : null;
      if (a != null && b != null) drops.add(a - b);
    }
    return drops.isEmpty ? 0 : (drops.reduce((x, y) => x + y) * 10 / drops.length).round();
  }

  Map<String, int> weekStats() {
    final from = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    int sumNotes(String k) => notes.where((n) => n.kind == k && n.t >= from).fold(0, (a, n) => a + n.minutes);
    final fl = focusLogs.where((f) => f.t >= from);
    final t = todayStr();
    final hs = habits.where((h) => !h.archived).toList();
    final rate = hs.isEmpty ? 0 : (hs.map((h) => h.rate(t, 7)).reduce((a, b) => a + b) * 100 / hs.length).round();
    final weekAgo = addDays(t, -6);
    return {
      'focusCount': fl.where((f) => f.kind == 'focus').length,
      'focusMin': fl.where((f) => f.kind == 'focus').fold(0, (a, f) => a + f.minutes),
      'focusDone': fl.where((f) => f.kind == 'focus' && f.completed).length,
      'meetMin': fl.where((f) => f.kind == 'meet').fold(0, (a, f) => a + f.minutes),
      'meetCount': fl.where((f) => f.kind == 'meet').length,
      'blankMin': sumNotes('blank'),
      'readMin': sumNotes('read'),
      'talkCount': notes.where((n) => n.kind == 'talk' && n.t >= from).length,
      'urgeCount': notes.where((n) => n.kind == 'urge' && n.t >= from).length,
      'urgeDrop10': _urgeDrop10(from),
      'habitRate': rate,
      'challengeDone': challengeLogs.where((c) => c.done && c.date.compareTo(weekAgo) >= 0).length,
      'reviewDays': reviews.where((r) => r.date.compareTo(weekAgo) >= 0).length,
    };
  }
}
