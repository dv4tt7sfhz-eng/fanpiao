/// 「一个动作，三条路」的判断程序（Roads.kt 的 Dart 版，纯逻辑，时间都由外面传进来）。
///
/// 睡前刷、无聊刷、躲事刷是同一个旧习惯：不舒服，就拿手机。只是原因不同，所以走三条不同的新路。
/// 三条规则：
/// 1. 走哪条路，听现在的状态（recognise）；
/// 2. 做多少，听最近的你（record：做到就加一点，做不到就减半）；
/// 3. 门有多紧，听这条路走得多稳（advance：只会变紧，不会变松；一周最多收紧一条）。
///
/// Kotlin 里的 Roads.State 在这里叫 RoadState，免得和 Flutter 的 State 撞名。
// Kotlin 的常量名原样保留
// ignore_for_file: constant_identifier_names, non_constant_identifier_names
library;

import 'dart:math';

/// 一个新习惯。kind 决定换路页上怎么做：sound 雨声 / timer 计时 / read 阅读 / camera 拍照 / app 打开你选的 App / step 写一句话
class Habit {
  final String k, kind, name, unit;
  final List<int> ladder;
  final String Function(int) say;
  const Habit(this.k, this.kind, this.name, this.unit, this.ladder, this.say);
}

/// worth：-1 没问过，0 不值，1 一般，2 值；feel：-1 没问过，0 更差，1 一样，2 好一点
class Hit {
  final int t;
  String r;
  final String p;
  int worth, feel;
  Hit(this.t, this.r, [this.p = '', this.worth = -1, this.feel = -1]);
  bool get good => r == Roads.SELF || r == Roads.NEW || r == Roads.LEFT;
  Map<String, dynamic> json() => {'t': t, 'r': r, 'p': p, 'w': worth, 'f': feel};
  static Hit of(Map o) => Hit(_int(o['t']), _str(o['r']), _str(o['p']), _int(o['w'], -1), _int(o['f'], -1));
}

class Road {
  final String id;
  String habit;
  int stage = Roads.OBSERVE;
  int stageAt = 0;

  /// 做多少：在 ladder 里的位置。从最小的开始
  int amount = 0;
  int okRow = 0;
  int oldRow = 0;
  bool paused = false;

  /// 连着 5 次没走新路：该换一个新习惯了
  bool swap = false;

  /// 开始出手的头一周：做到几次、一共几次（-1 = 还没满一周）。单独存，记录再多也不会被挤掉
  int firstGood = -1;
  int firstAll = -1;
  List<Hit> hits = [];

  /// 上一次是「走开」时，记之前的样子：5 分钟里又进去了，就退回来重算
  List<int>? undo;

  Road(this.id) : habit = Roads.HABITS[id]!.first.k;

  Habit h() => Roads.habit(id, habit);
  Map<String, dynamic> json() => {
        'id': id, 'habit': habit, 'stage': stage, 'stageAt': stageAt,
        'amount': amount, 'okRow': okRow, 'oldRow': oldRow, 'paused': paused, 'swap': swap,
        'fg': firstGood, 'fa': firstAll,
        'hits': [for (final x in hits) x.json()],
      };

  static Road of(String id, Map? o) {
    final r = Road(id);
    if (o == null) return r;
    r.habit = Roads.habit(id, _str(o['habit'])).k;
    r.stage = _int(o['stage']).clamp(Roads.OBSERVE, Roads.HOLD);
    r.stageAt = _int(o['stageAt']);
    r.amount = _int(o['amount']).clamp(0, 4);
    r.okRow = _int(o['okRow']);
    r.oldRow = _int(o['oldRow']);
    r.paused = _bool(o['paused']);
    r.swap = _bool(o['swap']);
    r.firstGood = _int(o['fg'], -1);
    r.firstAll = _int(o['fa'], -1);
    for (final x in _maps(o['hits'])) {
      r.hits.add(Hit.of(x));
    }
    return r;
  }
}

class Calm {
  final int start, end;
  bool asked;

  /// 结束时问的「值吗」：-1 没答，0 不值，1 一般，2 值
  int worth;
  Calm(this.start, this.end, [this.asked = false, this.worth = -1]);
}

class RoadState {
  int started = 0;
  int buildAt = 0;
  int tightenAt = 0;
  bool checked = false;
  String notice = '';
  final Map<String, Road> roads = {for (final id in Roads.ALL) id: Road(id)};
  final List<Calm> calms = [];

  /// 「今天放轻」用在哪几天
  final List<int> softDays = [];

  /// 你改过的原因：情境 → 原因
  final Map<String, String> fixes = {};

  /// 你自己平常的样子：时段 → 平均切换次数、平均亮屏次数、看了几次
  final Map<int, List<double>> base = {};

  /// 「我来做事」没有溜号的次数：App + 时段 → 次数
  final Map<String, int> works = {};
  int guesses = 0;
  int wrongs = 0;

  Road road(String id) => roads[id]!;

  Map<String, dynamic> json() => {
        'v': 1, 'started': started, 'buildAt': buildAt, 'tightenAt': tightenAt,
        'checked': checked, 'notice': notice, 'guesses': guesses, 'wrongs': wrongs,
        'roads': [for (final r in roads.values) r.json()],
        'calms': [for (final c in calms) {'s': c.start, 'e': c.end, 'a': c.asked, 'w': c.worth}],
        'softDays': [...softDays],
        'fixes': {...fixes},
        'works': {...works},
        'base': {for (final e in base.entries) '${e.key}': [...e.value]},
      };

  static RoadState of(Map o) {
    final s = RoadState();
    s.started = _int(o['started']);
    s.buildAt = _int(o['buildAt']);
    s.tightenAt = _int(o['tightenAt']);
    s.checked = _bool(o['checked']);
    s.notice = _str(o['notice']);
    s.guesses = _int(o['guesses']);
    s.wrongs = _int(o['wrongs']);
    for (final r in _maps(o['roads'])) {
      final id = _str(r['id']);
      if (Roads.ALL.contains(id)) s.roads[id] = Road.of(id, r);
    }
    for (final c in _maps(o['calms'])) {
      s.calms.add(Calm(_int(c['s']), _int(c['e']), _bool(c['a']), _int(c['w'], -1)));
    }
    final soft = o['softDays'];
    if (soft is List) s.softDays.addAll(soft.map(_int));
    final fixes = o['fixes'], works = o['works'], base = o['base'];
    if (fixes is Map) fixes.forEach((k, v) => s.fixes['$k'] = _str(v));
    if (works is Map) works.forEach((k, v) => s.works['$k'] = _int(v));
    if (base is Map) {
      base.forEach((k, a) {
        final i = int.tryParse('$k');
        if (i == null || a is! List || a.length != 3) return;
        final v = [for (final x in a) x is num ? x.toDouble() : double.tryParse('$x') ?? double.nan];
        if (i >= 0 && i <= 5 && v.every((x) => x.isFinite)) s.base[i] = v;
      });
    }
    return s;
  }
}

// 读坏数据也不崩：类型不对就当没有
int _int(Object? v, [int d = 0]) {
  final n = v is num ? v : (v is String ? num.tryParse(v) : null);
  return n != null && n.isFinite ? n.toInt() : d;
}

bool _bool(Object? v) => v == true || (v is String && v.toLowerCase() == 'true');
String _str(Object? v) => v == null ? '' : '$v';
Iterable<Map> _maps(Object? v) => v is List ? v.whereType<Map>() : const [];

class Sig {
  /// 一天里的第几分钟
  final int minute;
  final int sleep, wake;

  /// 连续用手机几分钟、连续学习几分钟
  final int screen, study;

  /// 有事过了时间没做，或者明天要交
  final bool pending;
  final int switches5, pickups30;
  const Sig(this.minute,
      {this.sleep = 23 * 60, this.wake = 6 * 60 + 30, this.screen = 0, this.study = 0, this.pending = false, this.switches5 = 0, this.pickups30 = 0});
}

class Guess {
  final String road;

  /// 拿不准：换路页先给三个词让你点
  final bool unsure;
  final String why;
  const Guess(this.road, this.unsure, this.why);
}

/// 现在该不该出手
class Gate {
  final String road;
  final int stage;
  final Habit habit;
  final int amount;

  /// 自动开始：什么都不按就等于走新路
  final bool auto;

  /// 能不能选「还是进去」：0 能 / 1 做完最小的才能 / 2 不能
  final int enter;
  const Gate(this.road, this.stage, this.habit, this.amount, {required this.auto, required this.enter});
}

class Worth {
  final int n, bad, fine;
  const Worth(this.n, this.bad, this.fine);
}

List<T> _takeLast<T>(List<T> l, int n) => l.length <= n ? l : l.sublist(l.length - n);
int _count<T>(Iterable<T> l, bool Function(T) f) => l.where(f).length;

/// 分数最高的那个；一样高时取排在前面的
Road? _maxBy(Iterable<Road> l, double Function(Road) f) {
  Road? best;
  for (final r in l) {
    if (best == null || f(r) > f(best)) best = r;
  }
  return best;
}

abstract final class Roads {
  static const TIRED = 'tired';
  static const BORED = 'bored';
  static const AVOID = 'avoid';
  static const ALL = [TIRED, BORED, AVOID];
  static const NAMES = {TIRED: '累', BORED: '无聊', AVOID: '躲事'};

  static const OBSERVE = 0;
  static const BUILD = 1;
  static const FIRM = 2;
  static const HOLD = 3;
  static const STAGES = ['观察', '建立', '巩固', '守住'];

  /// 每次伸手的结果：自己走的 / 拦下后走了新路 / 直接离开 / 走了旧路；seen = 观察期里只记录
  static const SELF = 'self';
  static const NEW = 'new';
  static const LEFT = 'left';
  static const OLD = 'old';
  static const SEEN = 'seen';

  static const MIN = 60000;
  static const HOUR = 60 * MIN;
  static const DAY = 24 * HOUR;

  static const OBSERVE_DAYS = 3;
  static const STAGE_DAYS = 7;
  static const PASS_MIN = 10;
  static const WORK_MIN = 5;
  static const CALM_AHEAD_MIN = 60;
  static const CALM_MAX_MIN = 120;
  static const SOFT_PER_WEEK = 2;

  static final Map<String, List<Habit>> HABITS = {
    TIRED: [
      Habit('rain', 'sound', '听雨声', '分钟', const [1, 2, 3, 5, 10], (n) => '听 $n 分钟雨声'),
      Habit('eyes', 'timer', '闭眼休息', '分钟', const [1, 2, 3, 5, 10], (n) => '闭眼 $n 分钟'),
      Habit('stretch', 'timer', '拉伸', '分钟', const [1, 2, 3, 5, 10], (n) => '拉伸 $n 分钟'),
    ],
    BORED: [
      Habit('read', 'read', '读书', '页', const [1, 2, 3, 5, 10], (n) => '读 $n 页'),
      Habit('photo', 'camera', '出去拍照片', '张', const [1, 1, 2, 3, 5], (n) => '去拍 $n 张照片'),
      Habit('app', 'app', '打开学习 App', '分钟', const [2, 3, 5, 8, 10], (n) => '学 $n 分钟'),
    ],
    AVOID: [
      Habit('start', 'timer', '只写开头', '分钟', const [2, 4, 6, 10, 15], (n) => '只写 $n 分钟'),
      Habit('step', 'step', '写下第一步', '句', const [1, 1, 1, 1, 1], (n) => '写下第一步'),
      Habit('desk', 'timer', '收拾桌面', '分钟', const [2, 3, 4, 5, 10], (n) => '收拾桌面 $n 分钟'),
    ],
  };

  static Habit habit(String road, String k) => HABITS[road]!.firstWhere((h) => h.k == k, orElse: () => HABITS[road]!.first);

  // ======================= 规则一：走哪条路，听现在的状态 =======================

  static int bucket(int minute) => (minute ~/ 240).clamp(0, 5);
  static String fixKey(Sig s) => '${bucket(s.minute)}_${asleep(s) ? 1 : 0}_${s.pending ? 1 : 0}';
  static bool asleep(Sig s) {
    if (s.sleep == s.wake) return false;
    return s.sleep < s.wake ? s.minute >= s.sleep && s.minute < s.wake : s.minute >= s.sleep || s.minute < s.wake;
  }

  /// 用满 7 天以后，「多」和「少」跟你自己平常比：高出一半才算多。返回（切换几次算多，亮屏几次算多）
  static (int, int) limits(RoadState st, int minute, int now) {
    final b = st.base[bucket(minute)];
    if (st.started == 0 || now - st.started < 7 * DAY || b == null || b[2] < 40) return (12, 10);
    return ((b[0] * 1.5).round().clamp(6, 24), (b[1] * 1.5).round().clamp(5, 20));
  }

  /// 每 30 秒记一次你平常的样子（越新的越重要）
  static void learnBase(RoadState st, int minute, int switches5, int pickups30) {
    final b = st.base.putIfAbsent(bucket(minute), () => [switches5.toDouble(), pickups30.toDouble(), 0.0]);
    final a = max(0.005, 1.0 / (b[2] + 1));
    b[0] += (switches5 - b[0]) * a;
    b[1] += (pickups30 - b[1]) * a;
    b[2] += 1.0;
  }

  /// 从上往下看，先符合哪个就算哪个：累 → 躲事 → 无聊
  static Guess recognise(RoadState st, Sig s, int now) {
    final fix = st.fixes[fixKey(s)];
    if (fix != null && ALL.contains(fix)) return Guess(fix, false, '你上次在差不多的时候改成了「${NAMES[fix]}」');
    if (asleep(s)) return const Guess(TIRED, false, '已经过了你的睡觉时间');
    if (s.study >= 90) return Guess(TIRED, false, '连续学了 ${s.study} 分钟');
    if (s.screen >= 45) return Guess(TIRED, false, '连续用了 ${s.screen} 分钟手机');
    if (s.pending) {
      final (sw, pk) = limits(st, s.minute, now);
      if (s.switches5 >= sw) return Guess(AVOID, false, '有事没做，5 分钟里切了 ${s.switches5} 次 App');
      if (s.pickups30 >= pk) return Guess(AVOID, false, '有事没做，30 分钟里拿起手机 ${s.pickups30} 次');
      // 有事没做，但人很安静：可能是躲，也可能只是无聊，问一句
      return const Guess(AVOID, true, '有事还没做');
    }
    return const Guess(BORED, false, '没有别的事，却点开了');
  }

  /// 你点了一下，把原因改掉：记住这种情境
  static void correct(RoadState st, Sig s, String guessed, String real) {
    if (!ALL.contains(real)) return;
    if (guessed != real) st.wrongs++;
    st.fixes[fixKey(s)] = real;
  }

  // ======================= 出手 =======================

  static Calm? calmNow(RoadState st, int now) => st.calms.where((c) => now >= c.start && now < c.end).firstOrNull;

  /// 安心刷刚结束、还没问过值不值
  static Calm? calmOver(RoadState st, int now) => st.calms.where((c) => !c.asked && now >= c.end && now - c.end < 30 * MIN).lastOrNull;

  /// 不看学到的时段，本来会认成哪条
  static String natural(RoadState st, Sig s, int now) {
    final kept = {...st.fixes};
    st.fixes.clear();
    final road = recognise(st, s, now).road;
    st.fixes.addAll(kept);
    return road;
  }

  /// 几条路里最紧的阶段；停着的不算
  static int tightest(RoadState st, Iterable<String> roads) =>
      roads.map(st.road).where((r) => !r.paused).fold(OBSERVE, (a, r) => r.stage > a ? r.stage : a);

  /// floor：这一次原本认成的路。改成别的路，门照两边更紧的那个来，停着的路也不能直接放行
  static Gate? gate(RoadState st, String road, int now, {Iterable<String> floor = const []}) {
    if (calmNow(st, now) != null) return null;
    final r = st.road(road), stage = tightest(st, [...floor, road]);
    if (stage == OBSERVE) return null;
    final h = r.h();
    return Gate(road, stage, h, h.ladder[amountIdx(st, r, now)],
        auto: road == TIRED && h.kind != 'app', enter: stage == BUILD ? 0 : (stage == FIRM ? 1 : 2));
  }

  /// 观察期里「试一次」：按建立阶段的样子出来，只做最小的
  static Gate trial(RoadState st, String road) {
    final h = st.road(road).h();
    return Gate(road, BUILD, h, h.ladder.first, auto: road == TIRED && h.kind != 'app', enter: 0);
  }

  static int amountIdx(RoadState st, Road r, int now) => softToday(st, now) ? 0 : r.amount;

  // ======================= 规则二：做多少，听最近的你 =======================

  /// 记一次结果。5 分钟里反复伸手又走开，只算一次，免得次数虚高；
  /// 5 分钟里先走开、后来还是进去了，就改成走了旧路。
  static Hit record(RoadState st, String road, String result, String pkg, int now) {
    final r = st.road(road);
    final last = r.hits.lastOrNull;
    // 系统时间被往回调过：差是负数，当成新的一次
    if (last != null && now - last.t >= 0 && now - last.t < 5 * MIN && last.r != SEEN && result != SEEN) {
      // 走开了又回来进去：算走了旧路。做完新的再进去：新路和旧路各算一次
      if (last.r == LEFT && result == OLD) {
        last.r = OLD;
        final u = r.undo;
        if (u != null) {
          r.amount = u[0];
          r.okRow = u[1];
          r.oldRow = u[2];
        }
        r.undo = null;
        if (_counts(st, r, now)) _missed(r);
        return last;
      }
      if (last.good && (result == LEFT || result == NEW)) {
        if (last.r == LEFT && result == NEW) last.r = NEW;
        return last;
      }
    }
    // 自己走的，半小时里只算一次
    if (result == SELF) {
      final s = r.hits.where((x) => x.r == SELF).lastOrNull;
      if (s != null && now - s.t >= 0 && now - s.t < 30 * MIN) return s;
    }
    final h = Hit(now, result, pkg);
    r.hits.add(h);
    while (r.hits.length > 240) {
      r.hits.removeAt(0);
    }
    r.undo = [r.amount, r.okRow, r.oldRow];
    if (result != SEEN && _counts(st, r, now)) h.good ? _done(r) : _missed(r);
    return h;
  }

  /// 观察期、停着的路、「今天放轻」的日子：只记录，不改数量
  static bool _counts(RoadState st, Road r, int now) => r.stage != OBSERVE && !r.paused && !softToday(st, now);

  static void _done(Road r) {
    r.okRow++;
    r.oldRow = 0;
    if (r.okRow >= 3) {
      r.okRow = 0;
      if (r.amount < r.h().ladder.length - 1) r.amount++;
    }
  }

  static void _missed(Road r) {
    r.okRow = 0;
    r.oldRow++;
    r.amount ~/= 2;
    if (r.oldRow >= 5) r.swap = true;
  }

  static void setHabit(RoadState st, String road, String k) {
    final r = st.road(road);
    r.habit = habit(road, k).k;
    r.amount = 0;
    r.okRow = 0;
    r.oldRow = 0;
    r.swap = false;
    r.undo = null;
  }

  // ======================= 规则三：门有多紧，听这条路走得多稳 =======================

  static int _good(List<Hit> l) => _count(l, (h) => h.good);
  static List<Hit> _real(Road r) => r.hits.where((h) => h.r != SEEN).toList();

  /// 这条路能不能进下一阶段
  static bool ready(Road r, int now) {
    if (r.paused || r.stage == OBSERVE || r.stage == HOLD || now - r.stageAt < STAGE_DAYS * DAY) return false;
    final here = _real(r).where((h) => h.t >= r.stageAt).toList();
    if (r.stage == BUILD) {
      final l = _takeLast(here, 10);
      return l.length >= 10 && _good(l) >= 7;
    }
    final l = _takeLast(here, 20);
    return l.length >= 20 && _good(l) >= 16 && _count(l, (h) => h.r == SELF) >= 8;
  }

  static double _score(Road r) {
    final l = _takeLast(_real(r).where((h) => h.t >= r.stageAt).toList(), 20);
    return l.isEmpty ? 0.0 : (_good(l) + 0.5 * _count(l, (h) => h.r == SELF)) / l.length;
  }

  /// 每天、每次记录后看一次：观察满 3 天就开始出手；一周最多收紧一条；第三周检查一次
  static void advance(RoadState st, int now) {
    if (st.started == 0) st.started = now;
    if (st.buildAt == 0 && now - st.started >= OBSERVE_DAYS * DAY) {
      st.buildAt = now;
      for (final r in st.roads.values) {
        if (r.stage == OBSERVE) {
          r.stage = BUILD;
          r.stageAt = now;
        }
      }
      st.notice = '看了 3 天，从今天开始，你伸手的时候它会出现。';
    }
    if (now - st.tightenAt >= 7 * DAY) {
      final it = _maxBy(st.roads.values.where((r) => ready(r, now)), _score);
      if (it != null) {
        it.stage++;
        it.stageAt = now;
        st.tightenAt = now;
        st.notice = it.stage == FIRM ? '「${NAMES[it.id]}」这条路走稳了。以后先做完最小的，才能选「还是进去」。' : '「${NAMES[it.id]}」这条路守住了。这个时候，刷的 App 打不开。';
      }
    }
    if (st.buildAt > 0 && now - st.buildAt >= 7 * DAY) {
      for (final r in st.roads.values) {
        if (r.firstAll >= 0) continue;
        final a = _real(r).where((h) => h.t >= st.buildAt && h.t < st.buildAt + 7 * DAY).toList();
        r.firstAll = a.length;
        r.firstGood = _good(a);
      }
    }
    // 记录太少（一共不到 10 次）看不出好坏：先不检查，攒够了再看
    if (!st.checked && st.buildAt > 0 && now - st.buildAt >= 21 * DAY && st.roads.values.fold(0, (n, r) => n + _count(_real(r), (h) => h.t >= st.buildAt)) >= 10) {
      st.checked = true;
      if (!st.roads.values.any((r) => r.stage >= FIRM || improved(r, st.buildAt, now))) {
        final keep = _maxBy(st.roads.values.where((r) => _real(r).isNotEmpty), _score) ?? st.road(BORED);
        for (final r in st.roads.values) {
          if (!identical(r, keep)) r.paused = true;
        }
        st.notice = '三条一起换有点多。先只留「${NAMES[keep.id]}」这一条，另外两条只记录。';
      }
    }
  }

  /// 变好 = 最近一周走新路的比例，比开始出手的头一周高出一成。
  /// 最近一周一次都没伸手，而头一周走过旧路：旧习惯自己安静了，也算变好。
  /// 头一周没有记录可比：最近一周有一半以上走新路，就算变好。
  static bool improved(Road r, int from, int now) {
    final b = _real(r).where((h) => h.t >= now - 7 * DAY).toList();
    final a = _real(r).where((h) => h.t >= from && h.t < from + 7 * DAY).toList();
    final all = r.firstAll >= 0 ? r.firstAll : a.length;
    final ok = r.firstAll >= 0 ? r.firstGood : _good(a);
    if (b.isEmpty) return all > ok;
    if (all == 0) return _good(b) * 2 >= b.length;
    return _good(b) / b.length >= ok / all + 0.1 - 1e-9;
  }

  static void resume(RoadState st, String road) => st.road(road).paused = false;

  // ======================= 对账 =======================

  /// 最近 5 次答过「值不值」的
  static Worth worth(Road r) {
    final l = _takeLast(r.hits.where((h) => h.r == OLD && h.worth >= 0).toList(), 5);
    return Worth(l.length, _count(l, (h) => h.worth == 0), _count(l, (h) => h.worth == 2));
  }

  /// 换路页上的那句账。记录太少就不说；常说「值」也照实写
  static String worthLine(Road r) {
    final w = worth(r);
    if (w.n < 2) return '';
    if (w.fine * 2 > w.n) return '上 ${w.n} 次进去，${w.fine} 次你说值${w.bad > 0 ? '，${w.bad} 次不值' : ''}。可以改成安心刷。';
    if (w.bad > 0) return '上 ${w.n} 次进去，${w.bad} 次你说不值${w.fine > 0 ? '，${w.fine} 次值' : ''}。';
    if (w.fine > 0) return '上 ${w.n} 次进去，${w.fine} 次你说值，其余一般。';
    return '上 ${w.n} 次进去，你都说一般。';
  }

  // ======================= 安心刷、今天放轻 =======================

  /// 这一刻所在那天的本地零点
  static int dayStart(int now) {
    final d = DateTime.fromMillisecondsSinceEpoch(now);
    return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
  }

  /// 定一段安心刷。成功返回空字符串，不行就返回原因
  static String planCalm(RoadState st, int start, int end, int now) {
    // 界面上选的是整分钟，差几十秒不算
    if (start <= now + (CALM_AHEAD_MIN - 1) * MIN) return '至少提前 1 小时定。';
    if (end <= start) return '结束时间要比开始晚。';
    if (end - start > CALM_MAX_MIN * MIN) return '一段最多 2 小时。';
    if (start > now + 7 * DAY) return '最多提前 7 天定。';
    if (st.calms.any((c) => dayStart(c.start) == dayStart(start))) return '那天已经定过一段了，一天一段。';
    if (st.calms.any((c) => (c.start - start).abs() < 12 * HOUR)) return '离另一段太近了，隔开半天再定。';
    st.calms.add(Calm(start, end));
    st.calms.sort((a, b) => a.start.compareTo(b.start));
    while (st.calms.length > 40) {
      st.calms.removeAt(0);
    }
    return '';
  }

  /// 还没开始的可以取消
  static bool cancelCalm(RoadState st, int start, int now) {
    final n = st.calms.length;
    st.calms.removeWhere((c) => c.start == start && now < c.start);
    return st.calms.length < n;
  }

  static bool softToday(RoadState st, int now) => st.softDays.contains(dayStart(now));
  static int softLeft(RoadState st, int now) => max(0, SOFT_PER_WEEK - _count(st.softDays, (d) => d > now - 7 * DAY));
  static bool soften(RoadState st, int now) {
    if (softToday(st, now)) return true;
    if (softLeft(st, now) == 0) return false;
    st.softDays.add(dayStart(now));
    while (st.softDays.length > 20) {
      st.softDays.removeAt(0);
    }
    return true;
  }

  /// 换环境（放假回家、回学校）：新习惯从最小的重新练，门不变松
  static void moved(RoadState st) {
    for (final r in st.roads.values) {
      r.amount = 0;
      r.okRow = 0;
      r.oldRow = 0;
      r.undo = null;
    }
  }

  // ======================= 我来做事 =======================

  static String workKey(String p, int minute) => '$p@${bucket(minute)}';

  /// 这个 App 在这个时段，你常常真的来做事：换路页上把「我来做事」放大
  static bool oftenWorks(RoadState st, String p, int minute) => (st.works[workKey(p, minute)] ?? 0) >= 3;
  static void workDone(RoadState st, String p, int minute, bool slipped) {
    final k = workKey(p, minute);
    st.works[k] = slipped ? 0 : (st.works[k] ?? 0) + 1;
  }

  // ======================= 给界面看的 =======================

  /// 这条路离下一阶段还差什么
  static String nextText(RoadState st, Road r, int now) {
    if (r.paused) return '先停一停，只记录。';
    if (r.stage == OBSERVE) {
      final left = OBSERVE_DAYS - (now - (st.started == 0 ? now : st.started)) ~/ DAY;
      return left > 0 ? '再看 $left 天，它才会出现。' : '马上开始。';
    }
    if (r.stage == HOLD) return '一直守着。';
    final here = _real(r).where((h) => h.t >= r.stageAt).toList();
    final days = STAGE_DAYS - (now - r.stageAt) ~/ DAY;
    final l = _takeLast(here, r.stage == BUILD ? 10 : 20);
    final parts = [
      r.stage == BUILD ? '最近 10 次里有 7 次走新路（现在 ${_good(l)} 次）' : '最近 20 次里有 16 次走新路、8 次自己走（现在 ${_good(l)} 次、${_count(l, (h) => h.r == SELF)} 次）',
      if (days > 0) '还要满 $days 天',
    ];
    return '${parts.join('，')}，门会紧一点。';
  }

  static Map<String, int> week(Road r, int now, [int back = 0]) {
    final to = now - back * 7 * DAY;
    final l = r.hits.where((h) => h.t > to - 7 * DAY && h.t <= to).toList();
    return {for (final k in const [SELF, NEW, LEFT, OLD, SEEN]) k: _count(l, (h) => h.r == k)};
  }

  /// 软件出手的次数（目标是一周比一周少）
  static int steps(RoadState st, int now, [int back = 0]) => st.roads.values.fold(0, (n, r) {
        final w = week(r, now, back);
        return n + w[NEW]! + w[LEFT]! + w[OLD]!;
      });
}
