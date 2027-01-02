// 全局数据：存在手机本地（shared_preferences），改动后同步一份给安卓/iOS 原生的守护服务。
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/bigfive.dart';
import '../data/challenges.dart';
import '../guard/guard.dart';
import 'advise.dart';
import 'care.dart';
import 'cooldown.dart';
import 'dates.dart';
import 'free.dart';
import 'grow.dart';
import 'models.dart';
import 'more_models.dart';
import 'rulebook.dart';
import 'when.dart';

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
  List<DayDiary> diaries = [];

  /// 救大脑做完的时刻。只记什么时候，不记当时在看什么
  List<int> saves = [];

  /// 动物升阶：现在养的是哪只；每只养到哪了，换一只也不丢
  String animal = '';
  Map<String, Grown> grown = {};
  bool diaryAsked = false; // 第一次交给云端写日记之前问过了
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

  /// 哪天自动排过计划（一天最多自动问一次 AI）
  String rolledOn = '';

  /// 换路页写的「第一步」收到哪一条了（那一条的时间）
  int stepAt = 0;

  /// 「记录」页给过的建议，新的在前
  List<Given> advised = [];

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
    saves = [for (final x in m['saves'] is List ? m['saves'] as List : const []) if (x is int) x];
    animal = '${m['animal'] ?? ''}';
    grown = {for (final e in (m['grown'] is Map ? m['grown'] as Map : const {}).entries) if (e.value is Map) '${e.key}': Grown.of(e.value as Map)};
    diaries = _list(m, 'diaries', DayDiary.fromJson).where((x) => isYmd(x.date)).toList();
    diaryAsked = m['diaryAsked'] == true;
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
    rolledOn = '${m['rolledOn'] ?? ''}';
    stepAt = m['stepAt'] is int ? m['stepAt'] as int : 0;
    advised = _list(m, 'advised', Given.fromJson).where((x) => isYmd(x.date)).toList();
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
        'saves': saves.length > 400 ? saves.sublist(saves.length - 400) : saves,
        'animal': animal,
        'grown': grown.map((k, v) => MapEntry(k, v.toJson())),
        'diaries': diaries.take(400).map((x) => x.toJson()).toList(),
        'diaryAsked': diaryAsked,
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
        'rolledOn': rolledOn,
        'stepAt': stepAt,
        'advised': advised.take(30).map((x) => x.toJson()).toList(),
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
      if (p.path.startsWith('sched.')) {
        _schedDue(p);
        continue;
      }
      if (p.path == nightPath) {
        final v = p.value;
        if (v is Map) {
          (profile ??= Profile())
            ..sleep = '${v['sleep']}'
            ..wake = '${v['wake']}';
        }
        continue;
      }
      Cooldown.put(snap, p.path, p.value);
      Cooldown.put(cur, p.path, p.value);
    }
    pendingGuard.removeWhere((p) => p.at <= now);
    // 名单还有改动在等的时候又改了名单：把这次的增减也记到等着的那一条上，到点生效时才不会丢
    pendingGuard = [for (final p in pendingGuard) Cooldown.follow(p, snap, cur)];
    // 又改了同一项（不是名单）：前面等着的那条不算了，不然到点会把后来的主意盖掉
    dynamic at(Map m, String p) => p.split('.').fold<dynamic>(m, (x, k) => x is Map ? x[k] : null);
    pendingGuard.removeWhere((p) => !p.path.startsWith('sched.') && p.path != nightPath && at(snap, p.path) is! List && at(cur, p.path) is! List && '${at(snap, p.path)}' != '${at(cur, p.path)}');
    final hours = snap['coolHours'] is int ? snap['coolHours'] as int : 0;
    if (hours > 0) {
      await RuleBook.all();
      final d = Cooldown.split(snap, cur, now + hours * 3600000);
      for (var p in d) {
        // 名单类的改动要和还没生效的那一条合起来，否则后改的会把先改的挤掉
        for (final x in pendingGuard.where((x) => x.path == p.path && const {'skipApps', 'packages', 'watch', 'pages'}.contains(p.path))) {
          final a = x.value is List ? x.value as List : const [], n = p.value is List ? p.value as List : const [];
          final ak = a.map(Cooldown.keyOf).toSet();
          final v = p.path == 'skipApps' ? {...a, ...n}.toList() : n.where((x) => ak.contains(Cooldown.keyOf(x))).toList();
          p = PendingChange(p.path, v, p.at, p.desc);
        }
        pendingGuard.removeWhere((x) => x.path == p.path);
        pendingGuard.add(p);
      }
      justDelayed = d.length;
    }
    guard = GuardConfig.fromJson(cur);
  }

  /// 严格定时的改松到点了：value 是改后的那条，null 是删掉
  void _schedDue(PendingChange p) {
    final i = schedules.indexWhere((x) => p.path == 'sched.${x.id}');
    if (i < 0) return;
    final v = p.value;
    v is Map ? schedules[i] = LockSchedule.fromJson(v) : schedules.removeAt(i);
  }

  static const nightPath = 'profile.night';

  /// 改作息。睡觉时间决定夜里拦不拦（购物、新闻只在那时候算「刷」），所以改短、挪走算改松：
  /// 等冷静期，而且最早等这一晚过完，不然半夜把起床时间一改就绕过去了。多出来的那一段马上生效；别的（上课、精力）也马上生效。
  /// 要等的时候返回什么时候生效，不用等返回 null。存还是调用的人存
  DateTime? setProfile(Profile next, {DateTime? now}) {
    final old = profile, n = now ?? DateTime.now();
    // 前面还有一条在等：它之前的时间一直带着，撤回时才回得去
    final wait = pendingGuard.where((p) => p.path == nightPath).firstOrNull?.value, first = wait is Map && wait['was'] is Map ? wait['was'] as Map : null;
    pendingGuard.removeWhere((p) => p.path == nightPath);
    profile = next;
    if (old == null) return null;
    final was = Night.of(old.sleep, old.wake), want = Night.of(next.sleep, next.wake);
    if (!want.looserThan(was)) return null;
    // 冷静期按上次存下的算：恢复备份时，备份里写的「没有冷静期」不算数
    final kept = _guardSnap?['coolHours'], hours = kept is int && kept > guard.coolHours ? kept : guard.coolHours;
    var at = was.after(n.add(Duration(hours: hours)));
    // 离睡觉不到 5 小时才改松：今晚照旧，明天起算。不然睡前五分钟往后一推，今晚就没有睡觉时间了
    final lead = (was.from - n.hour * 60 - n.minute) % 1440, tonight = was.after(n.add(Duration(minutes: lead)));
    if (lead <= 300 && tonight.isAfter(at)) at = tonight;
    if (!at.isAfter(n)) return null;
    pendingGuard.add(PendingChange(nightPath, {'sleep': next.sleep, 'wake': next.wake, 'was': first ?? {'sleep': old.sleep, 'wake': old.wake}}, at.millisecondsSinceEpoch,
        '睡觉时间从 ${Night.text(old.sleep, old.wake)} 改成 ${Night.text(next.sleep, next.wake)}'));
    // 先用两段拼起来的：早睡的那头、晚起的那头现在就算
    next
      ..sleep = want.has(was.from) ? next.sleep : old.sleep
      ..wake = want.has((was.to + 1439) % 1440) ? next.wake : old.wake;
    return at;
  }

  /// 撤回一条还在冷静期里的改松
  Future<void> revokePending(PendingChange p) async {
    pendingGuard.remove(p);
    // 作息在等的时候先用的是拼起来的一段：撤回就回到改之前的样子
    final was = p.path == nightPath && p.value is Map ? (p.value as Map)['was'] : null;
    if (was is Map && was['sleep'] is String && was['wake'] is String) {
      profile
        ?..sleep = was['sleep'] as String
        ..wake = was['wake'] as String;
    }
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
    final m = _toMap()..remove('diaryAsked'); // 换了设备要重新问一次
    final l = Map<String, dynamic>.from(m['llm'] as Map)..['apiKey'] = '';
    m['llm'] = l;
    m['session'] = null;
    return jsonEncode({'app': 'benwo', 'backupVersion': 2, 'exportedAt': DateTime.now().toIso8601String(), 'data': m});
  }

  /// 从备份恢复：成功返回 null，失败返回原因。
  /// 恢复换的是目标、计划、记录和设置，不能当成解锁的办法：正在进行的专注、开着的严格定时锁机、
  /// 冷静期里等着的改松，都以这台设备现在的为准；守护设置改松的部分照样走冷静期（save 里比）
  Future<String?> importBackup(String raw) async {
    Map m;
    try {
      final j = jsonDecode(raw.trim());
      if (j is! Map || j['app'] != 'benwo' || j['data'] is! Map) return '这不是「本我」的备份文件';
      m = j['data'] as Map;
    } catch (_) {
      return '备份内容不完整，没法读出来';
    }
    final old = _toMap(), ready = roadsReady, ai = llm, on = session, waiting = pendingGuard, step = stepAt, me = profile;
    final strict = [for (final x in schedules) if (x.on && x.strict) x];
    try {
      if (m['goals'] is! List) throw const FormatException('备份里没有数据');
      _fromMap(m);
      // 旧版本的备份里没有这一项，做过的设置不用再做一遍
      roadsReady = roadsReady || ready;
      // 这台设备上填好了云端 AI 就整套留着：只留 Key 的话，会把它发到备份里写的那个地址去
      if (ai.apiKey.isNotEmpty) llm = ai;
    } catch (e) {
      _fromMap(old);
      session = on;
      return '恢复失败：${'$e'.replaceFirst('FormatException: ', '')}';
    }
    session = on;
    pendingGuard = [...waiting];
    // 作息也一样：备份里的睡觉时间更短，照样要等
    if (me != null) {
      final late = pendingGuard.where((p) => p.path == nightPath).firstOrNull, from = profile;
      profile = me;
      if (from != null && (from.sleep != me.sleep || from.wake != me.wake)) {
        setProfile(from);
      } else {
        profile = from ?? me;
        if (late != null && !pendingGuard.contains(late)) pendingGuard.add(late);
      }
    }
    if (step > stepAt) stepAt = step; // 收过的「第一步」不再放一次
    final ids = {for (final x in strict) x.id};
    schedules = [...strict, for (final x in schedules) if (!ids.contains(x.id)) x];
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

  // ---------- 往计划里放事 ----------
  /// 现在这个目标，计划也备好；一个目标都没有就先建「我的小事」
  Goal ensureGoal({required DateTime now, int min = 10}) {
    var g = active;
    if (g == null) {
      goals.add(g = Goal(title: '我的小事', days: 7, minutes: min));
      activeId = g.id;
      g.plan = Plan(by: 'me', start: ymd(now));
    }
    g.plan ??= Plan(by: 'tpl', start: ymd(now));
    return g;
  }

  /// 那一天；没有就添一天（计划还没排过它）
  DayPlan dayFor(Goal g, String d) {
    var x = dayOf(g, d);
    if (x == null) g.plan!.days.add(x = DayPlan(d, [], by: ''));
    return x;
  }

  /// 今天起 3 天，把「每天固定」的事补齐。已经在的不动。有变化返回 true
  bool fillDaily(Goal g, DateTime now) {
    final t = ymd(now);
    var hit = false;
    for (final x in g.daily) {
      // 开始那天最多是明天；比明天还晚，说明当时系统时间不对，不理它
      final from = isYmd(x.since) && daysBetween(t, x.since) == 1 ? 1 : 0;
      for (var i = from; i < 3; i++) {
        final d = addDays(t, i);
        if (dayOf(g, d)?.tasks.any((k) => k.from == x.id) == true) continue;
        dayFor(g, d).tasks.add(TaskItem(title: x.title, time: x.at, min: x.min, how: x.cue.isEmpty ? '' : '${x.cue}就做', cue: x.cue, src: x.src, from: x.id));
        hit = true;
      }
    }
    return hit;
  }

  /// 「每天固定」里停掉一件：今天起还没做的也拿走，做过的留着
  void dropDaily(Goal g, Daily x, DateTime now) {
    g.daily.remove(x);
    for (final d in g.plan?.days ?? <DayPlan>[]) {
      if (d.date.compareTo(ymd(now)) >= 0) d.tasks.removeWhere((k) => k.from == x.id && !k.done);
    }
  }

  /// 今天起 3 天里计划还没排到的日子。「我的小事」没有计划可接；过了截止日期就不再排
  List<String> gaps(Goal g, String t) => [
        if (g.plan != null && g.plan!.by != 'me')
          for (final d in [t, addDays(t, 1), addDays(t, 2)])
            if ((dayOf(g, d)?.by ?? '').isEmpty && !(isYmd(g.deadline) && d.compareTo(g.deadline) > 0)) d
      ];

  /// 换路页写的「第一步」：放进今天，放到马上。同一条只放一次；超过一天的是以前写的，记下就算。放了返回 true
  Future<bool> takeFirstStep(Map roads, {DateTime? now}) async {
    final m = roads['firstStep'], n = now ?? DateTime.now();
    if (m is! Map || m['t'] is! num) return false;
    final at = (m['t'] as num).toInt();
    var text = '${m['text'] ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length < 2 || at <= 0 || at == stepAt) return false;
    if (text.length > 60) text = text.substring(0, 60);
    stepAt = at;
    var put = n.millisecondsSinceEpoch - at < 86400000 && careFor(text) == null; // 写的是难受的话，不排成一件事
    if (put) {
      final day = dayFor(ensureGoal(now: n), ymd(n));
      put = !day.tasks.any((k) => k.src == 'road' && k.title == text && !k.done);
      if (put) day.tasks.add(TaskItem(title: text, time: soonHm(n), min: 5, src: 'road'));
    }
    await save();
    return put;
  }

  /// 给原生守护服务用的目标摘要。全部留在这台设备上，标题不许发给云端。
  /// date、tasks、todayDone 这些是给旧版原生的，只有推的那一天有效。
  /// days 是今天起 3 天：原生自己按「今天的日期」取那一天，现算「过了点还没做的」和「下一件」，
  /// 所以早上没打开本我也知道今天要做什么。
  /// at 是 HH:MM，没定时间就是空的；cue 是接在哪件事后面，可以是空的；按时间排好，跳过的不带
  Map<String, dynamic> goalSummary({DateTime? now}) {
    final g = active;
    if (g == null) return {};
    final n = now ?? DateTime.now(), t = ymd(n), hm = hmOf(n), w = currentWeek(g, t);
    List<TaskItem> of(String d) => [...?dayOf(g, d)?.tasks]..sort((a, b) => (a.at.isEmpty ? '99' : a.at).compareTo(b.at.isEmpty ? '99' : b.at));
    final ts = of(t), next = ts.where((k) => !k.done && !k.skip).firstOrNull;
    return {
      'title': g.title,
      'week': w == null ? '' : '${w.focus}；目标：${w.target}',
      'todayDone': ts.where((k) => k.done).length,
      'todayTotal': ts.length,
      'behind': ts.any((k) => !k.done && !k.skip && k.at.isNotEmpty && k.at.compareTo(hm) < 0),
      'nextTask': next == null ? '' : '${next.at} ${next.title}'.trim(),
      'date': t,
      'tasks': ts.map((k) => {'time': k.at, 'title': k.title, 'done': k.done, 'skip': k.skip}).toList(),
      'days': [
        for (final d in [t, addDays(t, 1), addDays(t, 2)])
          {
            'date': d,
            'tasks': [
              for (final k in of(d))
                if (!k.skip) {'id': k.id, 't': k.title, 'at': k.at, 'min': k.min, 'cue': k.cue, 'done': k.done, 'own': k.src != 'plan'}
            ],
          }
      ],
    };
  }

  /// 还没到的倒数日（加上当前目标的截止日期），近的在前
  List<Countdown> upcoming() {
    final t = todayStr();
    final out = countdowns.where((c) => c.date.compareTo(t) >= 0).toList();
    final g = active;
    if (g != null && isYmd(g.deadline) && g.deadline.compareTo(t) >= 0) {
      out.add(Countdown(id: 'goal', title: g.title, date: g.deadline));
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  /// 换成一个新目标：之前随口加的「我的小事」（每天固定的、今天起还排着的）跟着过来，不然计划页上一下子全没了
  void adoptSmall(Goal g, {DateTime? now}) {
    final old = active, n = now ?? DateTime.now(), t = ymd(n);
    if (old == null || old.id == g.id || old.plan?.by != 'me') return;
    g.daily.addAll(old.daily);
    old.daily.clear();
    for (final d in old.plan!.days.where((d) => d.date.compareTo(t) >= 0)) {
      if (d.tasks.isEmpty) continue;
      dayFor(g, d.date).tasks.addAll(d.tasks);
      d.tasks.clear();
    }
    for (final d in g.plan?.days ?? const <DayPlan>[]) {
      if (d.date.compareTo(t) >= 0) fitDay(profile, d, now: n);
    }
  }

  // ---------- 动物升阶 ----------
  Grown get growing => grown[animal] ??= Grown();

  /// 最近七天救了几次大脑
  int savesWeek(DateTime now) => saves.where((t) => now.millisecondsSinceEpoch - t < 7 * 86400000).length;

  // ---------- 日记 ----------
  DayDiary? diaryOf(String d) => diaries.where((x) => x.date == d).firstOrNull;

  Future<void> saveDiary(DayDiary x) async {
    diaries.removeWhere((y) => y.date == x.date);
    diaries
      ..add(x)
      ..sort((a, b) => b.date.compareTo(a.date));
    await save();
  }

  // ---------- 复盘 ----------
  DayReview? reviewOf(String d) {
    for (final r in reviews) {
      if (r.date == d) return r;
    }
    return null;
  }

  /// 存复盘，也让它改变明天：「明天第一件事」放进明天（再存一次是换掉，不叠加），心情很低就把明天减半。
  /// 返回放进去的那件事，没写就是 null
  Future<TaskItem?> saveReview(DayReview r, {DateTime? now}) async {
    reviews.removeWhere((x) => x.date == r.date);
    reviews.insert(0, r);
    final d = addDays(r.date, 1), wake = RegExp(r'^\d{2}:\d{2}$').hasMatch(profile?.wake ?? '') ? profile!.wake : '07:00';
    for (final g in goals) {
      dayOf(g, d)?.tasks.removeWhere((k) => k.src == 'review' && !k.done);
    }
    TaskItem? k;
    if (r.next.trim().isNotEmpty && careFor(r.next) == null) {
      final w = readWhen(r.next, wake: wake), l = dayFor(ensureGoal(now: now ?? DateTime.now()), d).tasks;
      k = TaskItem(title: w.title.length > 60 ? w.title.substring(0, 60) : w.title, time: w.at.isEmpty ? addMin(wake, 60) : w.at, min: w.min, src: 'review');
      if (!l.any((x) => x.src == 'review' && x.title == k!.title)) l.add(k);
    }
    if (active != null) ease(active!, d);
    await save();
    return k;
  }

  /// 前一天心情 1～2 档：这天计划排的减半（最少 5 分钟，只减一次）。心情改回来就还原
  void ease(Goal g, String d) {
    final m = reviewOf(addDays(d, -1))?.mood ?? 3, low = m == 1 || m == 2;
    for (final k in dayOf(g, d)?.tasks ?? <TaskItem>[]) {
      if (k.src != 'plan' || k.done) continue;
      if (low && k.full == 0 && k.min > 5) {
        k.full = k.min;
        k.min = k.min ~/ 2 < 5 ? 5 : k.min ~/ 2;
      } else if (!low && k.full > 0) {
        k.min = k.full;
        k.full = 0;
      }
    }
  }

  // ---------- 照你的记录给一条能做的事 ----------
  /// 今天这一条：一天只给一条，给过的记着，14 天内不重复。数据还不够就是 null
  Advice? adviceToday(List<DoTip> all, Map roads, {DateTime? now}) {
    if (peakOf(rhythmOf(roads['rhythm'])) == null) {
      // 记录删掉了（或者还太少）：以前照着它给的那条不能再说「你最常在几点」
      if (roads['rhythm'] is List && advised.isNotEmpty) {
        advised.clear();
        save();
      }
      return null;
    }
    final t = ymd(now ?? DateTime.now()), had = advised.where((x) => x.date == t).firstOrNull, tip = all.where((x) => x.id == had?.id).firstOrNull;
    if (tip != null) return Advice(tip, had!.road, had.slot);
    final a = pickAdvice(all, rhythm: rhythmOf(roads['rhythm']), roads: roadWeeks(roads), date: t, recent: [for (final x in advised) if (daysBetween(x.date, t).abs() < 14) x.id]);
    if (a != null) {
      advised.insert(0, Given(t, a.tip.id, a.road, a.slot));
      save();
    }
    return a;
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
    // 救大脑不算专注：做完只记一次，没做完什么都不记
    if (s.kind == 'save') {
      if (completed) saves.add(s.end);
      session = null;
      return null;
    }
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
          // 整份都给，带上哪几天做、哪天做完的：手机第二天没打开本我，也知道今天该不该叫
          .where((h) => !h.archived && h.time.isNotEmpty)
          .map((h) => {'id': h.id, 'name': h.name, 'cue': h.cue, 'time': h.time, 'days': h.days, 'doneOn': h.doneOn(t) ? t : ''})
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
