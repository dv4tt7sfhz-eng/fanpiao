/// 三条路的存储（RoadStore.kt 的 Dart 版）：判断都在 roads.dart，这里负责存、交给界面、执行操作。
/// 换路页要的流程（原来在 RoadActivity.kt / GuardService.kt 里）放在 [RoadStore.reach] 和 [Reach] 上。
/// 不碰 Flutter 和 dart:io，现在几点都由外面传进来。
library;

import 'dart:convert';

import 'roads.dart';

export 'roads.dart';

/// 存东西的地方，由外面给
abstract class KV {
  String? get(String k);
  Future<void> set(String k, String v);
}

/// 电脑上现在的使用迹象：连续用了几分钟、连续学了几分钟、5 分钟切换几次、30 分钟里回到电脑几次
typedef Activity = ({int screen, int study, int switches5, int pickups30});

/// 「为什么」：标题、讲法、可靠程度、知识库里第几条（从 0 数）
typedef Why = ({String title, String why, String ev, int index});

/// 计划里的一件事。at 是 "19:30"，没定时间就是空的
typedef DayTask = ({String id, String t, String at, int min, String cue, bool done, bool own});

class RoadStore {
  final KV kv;
  RoadStore(this.kv, {this.onStart, this.onTry, this.activity, this.label, this.reads});

  /// 「现在」页点了某条路：打开换路页
  void Function(String road)? onStart;

  /// 点了「试一次换路页」
  void Function()? onTry;
  Activity Function(DateTime now)? activity;

  /// App 标识 → 显示的名字
  String Function(String app)? label;

  /// 自带短文（assets/reads.json）
  List Function()? reads;

  RoadState? _mem;
  Future<void> _saving = Future.value();
  int _seenAt = 0;
  int _ticks = 0;

  RoadState get state => _mem ??= _load();

  RoadState _load() {
    try {
      final v = jsonDecode(kv.get('state') ?? '{}');
      return v is Map ? RoadState.of(v) : RoadState();
    } catch (_) {
      return RoadState();
    }
  }

  void _put(String k, String v) {
    final w = kv.set(k, v).catchError((_) {});
    _saving = Future.wait([_saving, w]);
  }

  /// 等写盘做完
  Future<void> flush() => _saving;

  /// 改完就存
  T edit<T>(T Function(RoadState s) f) {
    final r = f(state);
    _put('state', jsonEncode(state.json()));
    return r;
  }

  /// 推进阶段；真的变了才存
  void advance(DateTime now) {
    final s = state;
    String mark() => '${s.started} ${s.buildAt} ${s.tightenAt} ${s.checked} ${s.roads.values.map((r) => '${r.stage} ${r.paused} ${r.firstAll}').join()}';
    final before = mark();
    Roads.advance(s, now.millisecondsSinceEpoch);
    if (mark() != before) _put('state', jsonEncode(s.json()));
  }

  /// 学习软件、书名这些小设置
  String opt(String k) => kv.get('o_$k') ?? '';
  void setOpt(String k, String v) => _put('o_$k', v);

  // ---------------- 现在的迹象 ----------------

  static int? _hm(Object? v) {
    final p = '${v ?? ''}'.trim().split(RegExp('[:：]'));
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    if (h == null || m == null || h < 0 || h > 24 || m < 0 || m > 59) return null;
    return (h * 60 + m) % 1440;
  }

  /// 收下 Guard.pushConfig 交来的设置：只用作息和目标摘要
  void setConfig(Map cfg) {
    final p = cfg['profile'] is Map ? cfg['profile'] as Map : const {};
    final g = cfg['goal'] is Map ? cfg['goal'] as Map : const {};
    setOpt('sleep', '${p['sleep'] ?? ''}');
    setOpt('wake', '${p['wake'] ?? ''}');
    setOpt('behind', g['behind'] == true ? '1' : '');
    setOpt('nextTask', '${g['nextTask'] ?? ''}');
    // 推来的是几天的任务，过没过点到时候现算；老格式只有推的那一天
    var days = g['days'];
    if (days is! List && g['tasks'] is List && g['date'] != null) {
      days = [
        {
          'date': g['date'],
          'tasks': [
            for (final k in (g['tasks'] as List).whereType<Map>())
              if (k['skip'] != true) {'t': k['title'], 'at': k['time'], 'done': k['done']}
          ]
        }
      ];
    }
    setOpt('days', days is List ? jsonEncode(days) : '');
  }

  /// 推送那一刻的「下一件」。要现在的用 [next]
  String get nextTask => opt('nextTask');

  // ---------------- 今天的事 ----------------

  static String _date(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

  /// 今天的任务，按时间排（没定时间的在后面）。null = 这份设置里没有任务清单
  List<DayTask>? today(DateTime now) {
    final raw = opt('days');
    if (raw.isEmpty) return null;
    try {
      final day = (jsonDecode(raw) as List).whereType<Map>().where((d) => d['date'] == _date(now.toLocal())).firstOrNull;
      final out = <DayTask>[];
      for (final k in (day?['tasks'] as List? ?? const []).whereType<Map>()) {
        final m = _hm(k['at']), title = '${k['t'] ?? ''}'.trim();
        if (title.isEmpty) continue;
        final at = m == null ? '' : '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}';
        out.add((id: '${k['id'] ?? ''}', t: title, at: at, min: k['min'] is num ? (k['min'] as num).toInt() : 0, cue: '${k['cue'] ?? ''}'.trim(), done: k['done'] == true, own: k['own'] == true));
      }
      String key(DayTask k) => k.at.isEmpty ? '99:99' : k.at;
      return out..sort((a, b) => key(a).compareTo(key(b)));
    } catch (_) {
      return null;
    }
  }

  /// 下一件没做的事，写成「19:30 背 10 个单词」；没有就是空的
  String next(DateTime now) {
    final l = today(now);
    if (l == null) return nextTask;
    final k = nextOf(now);
    return k == null ? '' : '${k.at} ${k.t}'.trim();
  }

  DayTask? nextOf(DateTime now) => today(now)?.where((k) => !k.done).firstOrNull;

  /// 点提醒、点托盘「下一件」打开哪一件：有编号就指名那一件
  static String focusRoute(DayTask? k) => k == null || k.id.isEmpty ? 'focusNew' : 'focus:${k.id}';

  /// 有事过了点还没做
  bool pending(DateTime now) {
    final l = today(now);
    if (l == null) return opt('behind') == '1';
    final m = _minute(now.toLocal());
    return l.any((k) => !k.done && k.at.isNotEmpty && _hm(k.at)! < m);
  }

  // ---------------- 写下的第一步 ----------------

  /// 留给首页问一句「接着做吗」：只要第一行，24 字内
  void setFirstStep(String text, DateTime now) {
    final line = text.trim().split('\n').first.trim();
    if (line.length < 2) return;
    setOpt('firstStep', String.fromCharCodes(line.runes.take(24)));
    setOpt('firstStepAt', '${now.millisecondsSinceEpoch}');
  }

  Map<String, dynamic>? get firstStep {
    final t = int.tryParse(opt('firstStepAt')) ?? 0, s = opt('firstStep');
    return t > 0 && s.isNotEmpty ? {'text': s, 't': t} : null;
  }

  void _dropStep() {
    setOpt('firstStep', '');
    setOpt('firstStepAt', '');
  }

  static int _minute(DateTime t) => t.hour * 60 + t.minute;

  /// 睡觉、起床时间：没填就按 23:00 和 6:30
  Sig sig(DateTime now) {
    final a = activity?.call(now);
    return Sig(_minute(now.toLocal()),
        sleep: _hm(opt('sleep')) ?? 23 * 60,
        wake: _hm(opt('wake')) ?? 6 * 60 + 30,
        screen: a?.screen ?? 0,
        study: a?.study ?? 0,
        pending: pending(now),
        switches5: a?.switches5 ?? 0,
        pickups30: a?.pickups30 ?? 0);
  }

  // ---------------- 给界面 ----------------

  /// 新习惯的名字：打开学习软件这一种，显示你选的那个
  String habitName(Habit h) {
    if (h.kind != 'app') return h.name;
    final l = opt('appLabel');
    return l.isEmpty ? '打开学习软件' : '打开$l';
  }

  /// 和安卓 `roads` 返回的一样
  Map<String, dynamic> snapshot(DateTime now) {
    final g = sig(now);
    advance(now);
    final s = state, ms = now.millisecondsSinceEpoch;
    final guess = Roads.recognise(s, g, ms);
    final names = <String, String>{};
    final calm = s.calms.where((c) => c.end > ms).firstOrNull;
    // 你的规律：最近 14 天，每两小时伸手几次、最多的原因
    final slots = List.generate(12, (_) => [0, 0, 0]);
    var i = 0;
    for (final r in s.roads.values) {
      for (final h in r.hits) {
        if (h.r != Roads.SELF && ms - h.t < 14 * Roads.DAY) slots[DateTime.fromMillisecondsSinceEpoch(h.t).hour ~/ 2][i]++;
      }
      i++;
    }
    return {
      'day': (ms - s.started) ~/ Roads.DAY + 1,
      'line': line(s, g, guess, ms),
      'roads': [
        for (final r in s.roads.values)
          () {
            final h = r.h();
            final amt = h.ladder[Roads.amountIdx(s, r, ms)];
            final w = Roads.worth(r);
            final real = r.hits.where((x) => x.r != Roads.SEEN).toList();
            return <String, dynamic>{
              'id': r.id, 'name': Roads.NAMES[r.id], 'habit': r.habit, 'habitName': habitName(h),
              'do': h.say(amt), 'amount': amt, 'unit': h.unit,
              'stage': r.stage, 'stageName': r.paused ? '先停一停' : Roads.STAGES[r.stage],
              'paused': r.paused, 'swap': r.swap, 'next': Roads.nextText(s, r, ms),
              'worthLine': Roads.worthLine(r),
              'worth': <String, dynamic>{'n': w.n, 'bad': w.bad, 'fine': w.fine},
              'week': Roads.week(r, ms), 'weekBefore': Roads.week(r, ms, 1),
              'last': [for (final x in real.skip(real.length > 10 ? real.length - 10 : 0)) x.r],
              'hits': [
                for (final x in r.hits.reversed.take(60))
                  <String, dynamic>{...x.json(), 'label': x.p.isEmpty ? '' : names.putIfAbsent(x.p, () => label?.call(x.p) ?? x.p)}
              ],
            };
          }()
      ],
      'habits': <String, dynamic>{
        for (final e in Roads.HABITS.entries)
          e.key: [for (final h in e.value) <String, dynamic>{'k': h.k, 'name': habitName(h), 'tiny': h.say(h.ladder.first), 'kind': h.kind}]
      },
      'studyApp': opt('app'),
      'book': opt('book'),
      'calm': calm == null ? null : <String, dynamic>{'start': calm.start, 'end': calm.end, 'on': ms >= calm.start},
      'softToday': Roads.softToday(s, ms),
      'softLeft': Roads.softLeft(s, ms),
      'notice': s.notice,
      'trying': opt('try') == '1',
      'selfWeek': s.roads.values.fold(0, (n, r) => n + Roads.week(r, ms)[Roads.SELF]!),
      'steps': Roads.steps(s, ms),
      'stepsBefore': Roads.steps(s, ms, 1),
      'guesses': s.guesses,
      'wrongs': s.wrongs,
      'rhythm': slots,
      'firstStep': firstStep,
      'calmLog': [
        for (final c in s.calms.reversed)
          if (c.end <= ms) {'start': c.start, 'end': c.end, 'worth': c.worth}
      ],
    };
  }

  /// 「现在」页最上面那句话
  String line(RoadState s, Sig sig, Guess g, int now) {
    if (Roads.calmNow(s, now) != null) return '现在是你定好的安心刷，好好看。';
    if (s.started > 0 && now - s.started < Roads.OBSERVE_DAYS * Roads.DAY) return '头 3 天只看不拦，先认识你。';
    if (Roads.softToday(s, now)) return '今天放轻，每条路都只做最小的。';
    final last = _lastNight(s, sig, now);
    if (last != null) return last;
    final r = s.road(g.road);
    final say = r.h().say(r.h().ladder[Roads.amountIdx(s, r, now)]);
    return switch (g.road) {
      Roads.TIRED => Roads.asleep(sig) ? '到睡觉时间了，$say 就好。' : '${g.why}，歇一歇：$say。',
      Roads.AVOID => '有事还没做，$say 就算开始。',
      _ => '现在挺平稳，想做什么就去做。',
    };
  }

  /// 昨晚走了旧路：早上只说一句，把今晚的变小。没有扣分
  String? _lastNight(RoadState s, Sig sig, int now) {
    if (sig.minute < 300 || sig.minute >= 720 || Roads.asleep(sig)) return null;
    final r = s.road(Roads.TIRED);
    if (r.paused || r.stage == Roads.OBSERVE) return null;
    final today = Roads.dayStart(now);
    final last = r.hits.where((h) => h.t >= today - 4 * Roads.HOUR && h.t < today + 6 * Roads.HOUR).lastOrNull;
    return last?.r == Roads.OLD ? '昨晚走了旧路。今晚只${r.h().say(r.h().ladder[r.amount])}。' : null;
  }

  /// 界面上的操作。返回空字符串表示成功，否则是给人看的原因
  String apply(Map op, DateTime now) {
    String str(String k) => '${op[k] ?? ''}';
    int num_(String k) {
      final v = op[k];
      return v is num && v.isFinite ? v.toInt() : int.tryParse('$v') ?? 0;
    }

    final road = str('road'), ok = Roads.ALL.contains(road), ms = now.millisecondsSinceEpoch;
    switch (str('op')) {
      case 'habit':
        return edit((s) {
          if (ok) Roads.setHabit(s, road, str('k'));
          return '';
        });
      case 'app':
        setOpt('app', str('pkg'));
        setOpt('appLabel', str('label'));
        return '';
      case 'calm':
        return edit((s) => Roads.planCalm(s, num_('start'), num_('end'), ms));
      case 'calmCancel':
        return edit((s) => Roads.cancelCalm(s, num_('start'), ms) ? '' : '已经开始了，不能取消。');
      case 'soft':
        return edit((s) => Roads.soften(s, ms) ? '' : '这周的 2 次用完了。');
      case 'moved':
        edit(Roads.moved);
        return '';
      case 'resume':
        if (ok) edit((s) => Roads.resume(s, road));
        return '';
      case 'try':
        setOpt('try', '1');
        onTry?.call();
        return '';
      case 'seen':
        edit((s) => s.notice = '');
        return '';
      // 记错了：只能在「拦下后走了新路」「走了旧路」「直接离开」之间改，不影响阶段以外的东西
      case 'fix':
        return edit((s) {
          final t = num_('t'), r = str('r');
          final h = ok ? s.road(road).hits.where((x) => x.t == t).firstOrNull : null;
          if (h == null || !const [Roads.NEW, Roads.OLD, Roads.LEFT].contains(r)) return '没找到这条记录。';
          h.r = r;
          return '';
        });
      case 'clear':
        edit((s) {
          for (final r in s.roads.values) {
            r.hits.clear();
          }
          s.base.clear();
          s.fixes.clear();
          s.works.clear();
          for (final c in s.calms) {
            c.worth = -1;
          }
        });
        _dropStep();
        return '';
      // 放一本自己的书（txt 的内容）；空的就是换回自带的短文
      case 'book':
        _put('book_text', str('text'));
        setOpt('book', str('title'));
        setOpt('at_book', '0');
        _pages = null;
        return '';
      case 'start':
        if (!ok) return '没有这条路。';
        if (onStart == null) return '这台电脑还不支持。';
        onStart!(road);
        return '';
      // 自己把新习惯做到最小的了：和换路页里「自己来走」记的一样
      case 'did':
        if (!ok) return '没有这条路。';
        record(road, Roads.SELF, '', now);
        return '';
      // 好点了吗：只记在 2 小时内、这条路最后那次走新路上
      case 'feel':
        final v = op['v'] is num ? num_('v') : -1;
        if (ok && v >= 0 && v <= 2) {
          final h = state.road(road).hits.lastOrNull;
          if (h != null && (h.r == Roads.SELF || h.r == Roads.NEW) && ms - h.t >= 0 && ms - h.t <= 2 * Roads.HOUR) edit((_) => h.feel = v);
        }
        return '';
      case 'page':
        try {
          final p = page(reads?.call() ?? const []);
          return jsonEncode({'title': p.title, 'text': p.text});
        } catch (_) {
          return '';
        }
      case 'turn':
        try {
          page(reads?.call() ?? const []); // 先切好页，才知道翻的是自己的书还是短文
          nextPage();
        } catch (_) {}
        return '';
      case 'first':
        setFirstStep(str('text'), now);
        return '';
      // 首页把第一步收走了
      case 'stepTaken':
        if (num_('t') == firstStep?['t']) _dropStep();
        return '';
      default:
        return '不认识这个操作。';
    }
  }

  // ---------------- 放行 ----------------

  /// 这次打开以后放行过的
  final _given = <String>{};
  void allow(String app, int minutes, DateTime now) {
    _given.add(app);
    _put('allow_$app', '${now.millisecondsSinceEpoch + minutes * Roads.MIN}');
  }

  /// 救大脑：刚才放行的都收回来
  void stopAllow() {
    for (final a in _given) {
      _put('allow_$a', '0');
    }
    _given.clear();
  }

  bool isAllowed(String app, DateTime now) {
    final left = (int.tryParse(kv.get('allow_$app') ?? '') ?? 0) - now.millisecondsSinceEpoch;
    // 最长只给过 30 分钟：剩得更多，是系统时间被往回拨了
    return left > 0 && left <= 30 * Roads.MIN;
  }

  // ---------------- 伸手 ----------------

  /// 打开了一个刷的 App。要停一下就返回换路页这一次；null = 不出手（该记的已经记了）。
  /// changed = 刚切过来（不是一直停在上面）
  Reach? reach(String app, DateTime now, {bool changed = true}) {
    if (isAllowed(app, now)) return null;
    final ms = now.millisecondsSinceEpoch;
    if (Roads.calmNow(state, ms) != null) return null;
    if (Roads.calmOver(state, ms) != null && !changed) return null;
    advance(now);
    final s = sig(now), g = Roads.recognise(state, s, ms), floor = Roads.natural(state, s, ms);
    final gate = Roads.gate(state, g.road, ms, floor: [floor]);
    // 观察期里点了「试一次」：这一次照样出来
    final trial = gate == null && changed && state.road(g.road).stage == Roads.OBSERVE && opt('try') == '1';
    if (trial) setOpt('try', '');
    if (gate == null && !trial) {
      // 观察期、停着的路：只记录
      if (changed && ms - _seenAt > 60000) {
        _seenAt = ms;
        edit((s) => Roads.record(s, g.road, Roads.SEEN, app, ms));
      }
      return null;
    }
    edit((s) => s.guesses++);
    return Reach._(this, 'gate', g.road, app, unsure: g.unsure, trial: trial, why: g.why, floor: [g.road, floor]);
  }

  /// 自己来走一条路
  Reach self(String road) => Reach._(this, 'self', Roads.ALL.contains(road) ? road : Roads.BORED, '');

  /// 放行到点：问「刚才值吗」
  Reach worthAsk(String road, String app) => Reach._(this, 'worth', road, app)..settled = true;

  /// 安心刷刚结束、还没问过
  bool calmDue(DateTime now) => Roads.calmOver(state, now.millisecondsSinceEpoch) != null;

  /// 安心刷结束页。看到就算问过了
  Reach calmAsk(String app, DateTime now) {
    final start = edit((s) {
      final c = Roads.calmOver(s, now.millisecondsSinceEpoch);
      c?.asked = true;
      return c?.start;
    });
    return Reach._(this, 'calm', Roads.BORED, app)
      ..settled = true
      ..calmStart = start;
  }

  /// 记一次结果并推进阶段
  Hit record(String road, String result, String app, DateTime now) => edit((s) {
        final ms = now.millisecondsSinceEpoch;
        final x = Roads.record(s, road, result, app, ms);
        Roads.advance(s, ms);
        return x;
      });

  /// 「值不值」记在这条路最后一次旧路上：0 不值 / 1 一般 / 2 值
  void price(String road, int v) => edit((s) => s.road(road).hits.where((h) => h.r == Roads.OLD).lastOrNull?.worth = v);

  /// 每 30 秒叫一次：记你平常的样子（5 分钟存一次）
  void tick(DateTime now) {
    final g = sig(now);
    Roads.learnBase(state, g.minute, g.switches5, g.pickups30);
    if (++_ticks % 10 == 0) edit((s) => Roads.advance(s, now.millisecondsSinceEpoch));
  }

  /// 「我来做事」之后看到的结果：true 在刷，false 真的在做事
  void workDone(String app, DateTime since, bool slipped, DateTime now) {
    edit((s) => Roads.workDone(s, app, _minute(since.toLocal()), slipped));
    if (slipped) allow(app, 0, now);
  }

  // ---------------- 为什么 ----------------

  /// tips = assets/tips.json（列表），roadTips = assets/road_tips.json 的 "tips"。只用证据「强」「中」的，轮流出现
  Why? why(String road, int stage, List tips, List roadTips, {int shift = 0}) {
    const keys = ['observe', 'build', 'firm', 'hold'];
    bool has(Object? a, String v) => a is List && a.contains(v);
    final l = <int>[
      for (final o in roadTips)
        if (o is Map && o['i'] is int && (o['i'] as int) >= 0 && (o['i'] as int) < tips.length && const ['why', 'both'].contains(o['k']) &&
            has(o['r'], road) && has(o['s'], keys[stage.clamp(0, 3)]) && const ['强', '中'].contains((tips[o['i'] as int] as Map)['e']))
          o['i'] as int
    ];
    if (l.isEmpty) return null;
    final key = 'why_${road}_$stage';
    final n = int.tryParse(kv.get(key) ?? '') ?? 0;
    _put(key, '${n + 1}');
    final i = l[(n + shift) % l.length];
    final t = tips[i] as Map;
    return (title: '${t['t'] ?? ''}', why: '${t['w'] ?? ''}', ev: '${t['e'] ?? ''}', index: i);
  }

  // ---------------- 读 1 页 ----------------

  List<(String, String)>? _pages;
  bool _mine = false;
  static const _empty = ('本我', '抬头看看窗外，找一样今天还没注意过的东西。');

  /// 把一本书切成每页 160 字左右，尽量停在句号
  static List<String> split(String raw, [int size = 160]) {
    final t = raw.replaceAll('\r', '').replaceAll(RegExp('[ \\t　]+'), ' ').replaceAll(RegExp(r'\n\s*\n+'), '\n').trim();
    final out = <String>[];
    var i = 0;
    while (i < t.length) {
      var e = i + size < t.length ? i + size : t.length;
      if (e < t.length) {
        for (var k = (e + 40 < t.length ? e + 40 : t.length) - 1; k >= i + size ~/ 2; k--) {
          if ('。！？\n'.contains(t[k])) {
            e = k + 1;
            break;
          }
        }
      }
      final p = t.substring(i, e).trim();
      if (p.isNotEmpty) out.add(p);
      i = e;
    }
    return out;
  }

  /// 自带短文：不同分类轮着来
  static List<(String, String)> _shorts(List reads) {
    final by = <String, List<Map>>{};
    for (final o in reads.whereType<Map>()) {
      by.putIfAbsent('${o['c'] ?? ''}', () => []).add(o);
    }
    final most = by.values.fold(0, (n, g) => g.length > n ? g.length : n);
    return [
      for (var i = 0; i < most; i++)
        for (final g in by.values)
          if (i < g.length && g[i]['p'] is List)
            for (var k = 0; k < (g[i]['p'] as List).length; k++) ('${g[i]['t'] ?? ''}　${k + 1}/${(g[i]['p'] as List).length}', '${(g[i]['p'] as List)[k]}')
    ];
  }

  /// 现在这一页。reads = assets/reads.json（列表）
  ({String title, String text}) page(List reads) {
    if (_pages == null) {
      final book = kv.get('book_text') ?? '';
      _mine = book.length > 50;
      final name = opt('book').isEmpty ? '我的书' : opt('book');
      _pages = _mine ? [for (final p in split(book)) (name, p)] : _shorts(reads);
    }
    final l = _pages!;
    if (l.isEmpty) return (title: _empty.$1, text: _empty.$2);
    final i = _at % l.length;
    return (title: _mine ? '${l[i].$1}　${i + 1}/${l.length}' : l[i].$1, text: l[i].$2);
  }

  String get _atKey => _mine ? 'at_book' : 'at_short';
  int get _at => int.tryParse(opt(_atKey)) ?? 0;
  void nextPage() => setOpt(_atKey, '${_at + 1}');
}

/// 换路页的这一次。mode：gate 伸手被接住 / self 自己来走的 / worth 刷完对账 / calm 安心刷结束
class Reach {
  final RoadStore store;
  final String mode, app, why, guessed;
  String road;

  /// 拿不准：先给三个词让你点
  final bool unsure;
  final bool trial;

  /// 改成别的路时，门不许比这几条松
  final List<String> floor;

  /// 这一页已经有结果了（记过了），离开时不用再记「直接离开」
  bool settled = false;

  /// 新习惯做到最小的了
  bool did = false;
  Hit? hit;

  /// 安心刷结束页问的是哪一段
  int? calmStart;

  Reach._(this.store, this.mode, this.road, this.app, {this.unsure = false, this.trial = false, this.why = '', this.floor = const []}) : guessed = road;

  /// 开头呼吸几秒（躲事呼两口）
  int get breatheSeconds => road == Roads.AVOID ? 6 : 3;

  /// 累的时候什么都不按，这么久以后自动开始
  static const autoStartMs = 5200;

  /// 选的是打开学习软件、却还没选软件：改回读书
  void _needApp() {
    if (store.state.road(road).h().kind == 'app' && store.opt('app').isEmpty) store.edit((s) => Roads.setHabit(s, road, 'read'));
  }

  /// 问的那一屏。null = 不拦了（这条路停着，或刚好到了安心刷），直接关掉
  Gate? gate(DateTime now) {
    _needApp();
    final g = Roads.gate(store.state, road, now.millisecondsSinceEpoch, floor: floor) ?? (trial ? Roads.trial(store.state, road) : null);
    if (g == null) settled = true;
    return g;
  }

  /// 现在要做的新习惯和数量
  ({Habit habit, int amount}) habit(DateTime now) {
    _needApp();
    final s = store.state, r = s.road(road);
    return (habit: r.h(), amount: r.h().ladder[Roads.amountIdx(s, r, now.millisecondsSinceEpoch)]);
  }

  String get worthLine => Roads.worthLine(store.state.road(road));
  bool oftenWorks(DateTime now) => Roads.oftenWorks(store.state, app, RoadStore._minute(now.toLocal()));

  /// 「我猜你…· 改」：记住这种情境
  void correct(String real, DateTime now) {
    if (!Roads.ALL.contains(real)) return;
    store.edit((s) => Roads.correct(s, store.sig(now), guessed, real));
    road = real;
  }

  void _settle(String result, DateTime now) {
    if (settled) return;
    settled = true;
    hit = store.record(road, result, app, now);
  }

  /// 新习惯做到最小的。第一次返回 true（界面可以轻轻响一下）
  bool achieved(DateTime now) {
    if (did) return false;
    did = true;
    _settle(mode == 'self' ? Roads.SELF : Roads.NEW, now);
    return true;
  }

  /// 关掉、返回、没做就走开
  void leave(DateTime now) {
    if (mode == 'gate') _settle(Roads.LEFT, now);
  }

  /// 还是进去：给 10 分钟
  void enter(DateTime now) {
    // 先做完最小的再进去：新路和旧路都算走过
    if (did) settled = false;
    _settle(Roads.OLD, now);
    store.allow(app, Roads.PASS_MIN, now);
  }

  /// 我来做事：给 5 分钟
  void work(DateTime now) {
    settled = true;
    store.allow(app, Roads.WORK_MIN, now);
  }

  /// 去学习软件：放行 30 分钟，返回要打开的软件。用满 2 分钟后由外面 store.record(road, new/self, …)
  String openStudyApp(DateTime now) {
    final p = store.opt('app');
    store.allow(p, 30, now);
    settled = true;
    return p;
  }

  /// 好点了吗：0 更差 / 1 一样 / 2 好一点。返回这周走新路第几次
  int feel(int v, DateTime now) => store.edit((s) {
        hit?.feel = v;
        final w = Roads.week(s.road(road), now.millisecondsSinceEpoch);
        return w[Roads.SELF]! + w[Roads.NEW]!;
      });

  /// 值吗。安心刷的记在那一段上
  void price(int v) {
    if (mode != 'calm') return store.price(road, v);
    store.edit((s) => s.calms.where((c) => c.start == calmStart).firstOrNull?.worth = v);
  }
}
