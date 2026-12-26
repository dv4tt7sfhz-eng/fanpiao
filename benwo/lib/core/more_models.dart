// 第二版新增的数据：习惯、锁机（专注 / 见面 / 定时）、大五人格、每日小挑战、复盘、找人聊天、本地大脑设置。
import 'dates.dart';
import 'models.dart';

String _s(Map m, String k, [String d = '']) => m[k] == null ? d : m[k].toString();
int _i(Map m, String k, [int d = 0]) => m[k] is int ? m[k] as int : int.tryParse('${m[k] ?? ''}') ?? d;
bool _b(Map m, String k, [bool d = false]) => m[k] is bool ? m[k] as bool : d;
List _l(Map m, String k) => m[k] is List ? m[k] as List : const [];
List<int> _days(Map m) {
  final d = _l(m, 'days').map((e) => e is int ? e : int.tryParse('$e') ?? 0).where((e) => e >= 1 && e <= 7).toList();
  return d.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : d;
}

/// 周一=1 … 周日=7
int weekdayOf(String ymdStr) => parseYmd(ymdStr).weekday;

/// 习惯：在什么之后做（提示），最小版本，哪几天做，提醒时间，打卡记录
class Habit {
  String id, name, cue, tiny, time;
  List<int> days;
  int created;
  List<String> done;
  bool archived;
  Habit({String? id, required this.name, this.cue = '', this.tiny = '', this.time = '', List<int>? days, int? created, List<String>? done, this.archived = false})
      : id = id ?? newId(),
        days = days ?? [1, 2, 3, 4, 5, 6, 7],
        created = created ?? DateTime.now().millisecondsSinceEpoch,
        done = done ?? [];
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'cue': cue, 'tiny': tiny, 'time': time, 'days': days, 'created': created, 'done': done, 'archived': archived};
  factory Habit.fromJson(Map m) => Habit(
      id: _s(m, 'id', newId()),
      name: _s(m, 'name', '习惯'),
      cue: _s(m, 'cue'),
      tiny: _s(m, 'tiny'),
      time: _s(m, 'time'),
      days: _days(m),
      created: _i(m, 'created', DateTime.now().millisecondsSinceEpoch),
      done: _l(m, 'done').map((e) => '$e').toList(),
      archived: _b(m, 'archived'));

  bool on(String d) => days.contains(weekdayOf(d));
  bool doneOn(String d) => done.contains(d);
  void toggle(String d) => doneOn(d) ? done.remove(d) : done.add(d);

  /// 连续天数：只算该做的日子；今天还没做不算断
  int streak(String today) {
    var n = 0;
    var d = today;
    if (!doneOn(d)) d = addDays(d, -1);
    for (var i = 0; i < 400; i++) {
      if (on(d)) {
        if (doneOn(d)) {
          n++;
        } else {
          break;
        }
      }
      d = addDays(d, -1);
    }
    return n;
  }

  /// 历史上最长的连续天数
  int best(String today) {
    var bestRun = 0, run = 0;
    var d = ymd(DateTime.fromMillisecondsSinceEpoch(created));
    for (var i = 0; i < 2000 && d.compareTo(today) <= 0; i++) {
      if (on(d)) {
        if (doneOn(d)) {
          run++;
          if (run > bestRun) bestRun = run;
        } else if (d != today) {
          run = 0;
        }
      }
      d = addDays(d, 1);
    }
    return bestRun;
  }

  /// 昨天该做却没做（「不要连断两次」）
  bool missedYesterday(String today) {
    final y = addDays(today, -1);
    final createdDay = ymd(DateTime.fromMillisecondsSinceEpoch(created));
    return y.compareTo(createdDay) >= 0 && on(y) && !doneOn(y);
  }

  /// 最近 n 天里，该做的日子做到了几成
  double rate(String today, int n) {
    var due = 0, ok = 0;
    final createdDay = ymd(DateTime.fromMillisecondsSinceEpoch(created));
    for (var i = 0; i < n; i++) {
      final d = addDays(today, -i);
      if (d.compareTo(createdDay) < 0) break;
      if (!on(d)) continue;
      due++;
      if (doneOn(d)) ok++;
    }
    return due == 0 ? 0 : ok / due;
  }
}

/// 定时锁机：比如每天 23:30~07:00 睡觉
class LockSchedule {
  String id, name, start, end;
  List<int> days;
  List<String> allow;
  bool strict, on;
  LockSchedule({String? id, this.name = '睡觉', this.start = '23:30', this.end = '07:00', List<int>? days, List<String>? allow, this.strict = false, this.on = true})
      : id = id ?? newId(),
        days = days ?? [1, 2, 3, 4, 5, 6, 7],
        allow = allow ?? [];
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'start': start, 'end': end, 'days': days, 'allow': allow, 'strict': strict, 'on': on};
  factory LockSchedule.fromJson(Map m) => LockSchedule(
      id: _s(m, 'id', newId()),
      name: _s(m, 'name', '定时锁机'),
      start: _s(m, 'start', '23:30'),
      end: _s(m, 'end', '07:00'),
      days: _days(m),
      allow: _l(m, 'allow').map((e) => '$e').toList(),
      strict: _b(m, 'strict'),
      on: _b(m, 'on', true));

  static int _hm(String s) {
    final p = s.split(':');
    return p.length == 2 ? (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0) : 0;
  }

  /// 现在是否在锁机时间里；是的话返回结束时间
  DateTime? activeUntil(DateTime now) {
    if (!on) return null;
    final st = _hm(start), en = _hm(end), m = now.hour * 60 + now.minute;
    final dow = now.weekday, prev = dow == 1 ? 7 : dow - 1;
    final today0 = DateTime(now.year, now.month, now.day);
    if (st < en) {
      if (days.contains(dow) && m >= st && m < en) return today0.add(Duration(minutes: en));
    } else if (st > en) {
      if (days.contains(dow) && m >= st) return today0.add(Duration(days: 1, minutes: en));
      if (days.contains(prev) && m < en) return today0.add(Duration(minutes: en));
    }
    return null;
  }

  String daysText() {
    if (days.length == 7) return '每天';
    const n = ['', '一', '二', '三', '四', '五', '六', '日'];
    if (days.length == 5 && !days.contains(6) && !days.contains(7)) return '工作日';
    if (days.length == 2 && days.contains(6) && days.contains(7)) return '周末';
    return '周${(days.toList()..sort()).map((d) => n[d]).join('、')}';
  }
}

/// 正在进行的锁机：专注（focus）或见面（meet）
class LockSession {
  String id, kind, title, taskId, who;
  int start, end;
  List<String> allow;
  bool strict;

  /// 番茄钟循环：每轮专注 work 分钟、休息 rest 分钟，一共 rounds 轮（0 = 不循环）
  int work, rest, rounds;
  LockSession(
      {String? id,
      this.kind = 'focus',
      this.title = '',
      this.taskId = '',
      this.who = '',
      required this.start,
      required this.end,
      List<String>? allow,
      this.strict = false,
      this.work = 0,
      this.rest = 0,
      this.rounds = 0})
      : id = id ?? newId(),
        allow = allow ?? [];

  bool get cycle => work > 0 && rounds > 1;

  /// 番茄钟现在第几轮、是不是在休息、这一段还剩多少毫秒
  ({int round, bool resting, int leftMs}) phase(int now) {
    final w = work * 60000, period = (work + rest) * 60000;
    final off = (now - start).clamp(0, end - start);
    final idx = (off ~/ period).clamp(0, rounds - 1);
    final inP = off - idx * period;
    final resting = inP >= w && idx < rounds - 1;
    return (round: idx + 1, resting: resting, leftMs: resting ? period - inP : (w - inP).clamp(0, w));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'taskId': taskId,
        'who': who,
        'start': start,
        'end': end,
        'allow': allow,
        'strict': strict,
        'work': work,
        'rest': rest,
        'rounds': rounds,
      };
  factory LockSession.fromJson(Map m) => LockSession(
      id: _s(m, 'id', newId()),
      kind: _s(m, 'kind', 'focus'),
      title: _s(m, 'title'),
      taskId: _s(m, 'taskId'),
      who: _s(m, 'who'),
      start: _i(m, 'start'),
      end: _i(m, 'end'),
      allow: _l(m, 'allow').map((e) => '$e').toList(),
      strict: _b(m, 'strict'),
      work: _i(m, 'work', 0),
      rest: _i(m, 'rest', 0),
      rounds: _i(m, 'rounds', 0));
  int get minutes => ((end - start) / 60000).round();

  /// 专注了几分钟（番茄钟不算休息的时间）
  int focusedMs(int at) {
    final e = at.clamp(start, end);
    if (!cycle) return e - start;
    final w = work * 60000, period = (work + rest) * 60000;
    final off = e - start;
    final full = off ~/ period;
    return full * w + (off - full * period).clamp(0, w);
  }
  bool get over => DateTime.now().millisecondsSinceEpoch >= end;
}

/// 专注 / 见面的记录
class FocusLog {
  int t, minutes, planned, feel;
  String kind, title, note, who;
  bool completed;
  FocusLog({required this.t, this.minutes = 0, this.planned = 0, this.feel = 0, this.kind = 'focus', this.title = '', this.note = '', this.who = '', this.completed = true});
  Map<String, dynamic> toJson() =>
      {'t': t, 'minutes': minutes, 'planned': planned, 'feel': feel, 'kind': kind, 'title': title, 'note': note, 'who': who, 'completed': completed};
  factory FocusLog.fromJson(Map m) => FocusLog(
      t: _i(m, 't'),
      minutes: _i(m, 'minutes'),
      planned: _i(m, 'planned'),
      feel: _i(m, 'feel'),
      kind: _s(m, 'kind', 'focus'),
      title: _s(m, 'title'),
      note: _s(m, 'note'),
      who: _s(m, 'who'),
      completed: _b(m, 'completed', true));
}

/// 大五人格测试结果：O 开放 C 尽责 E 外向 A 宜人 S 情绪稳定，0~100
class BigFiveResult {
  int t;
  Map<String, int> scores;
  BigFiveResult({required this.t, required this.scores});
  Map<String, dynamic> toJson() => {'t': t, 'scores': scores};
  factory BigFiveResult.fromJson(Map m) => BigFiveResult(
      t: _i(m, 't'),
      scores: m['scores'] is Map ? (m['scores'] as Map).map((k, v) => MapEntry('$k', v is int ? v : int.tryParse('$v') ?? 0)) : {});
}

/// 每日小挑战的记录
class ChallengeLog {
  String date, id, trait, note;
  bool done, skip;
  ChallengeLog({required this.date, required this.id, required this.trait, this.note = '', this.done = false, this.skip = false});
  Map<String, dynamic> toJson() => {'date': date, 'id': id, 'trait': trait, 'note': note, 'done': done, 'skip': skip};
  factory ChallengeLog.fromJson(Map m) =>
      ChallengeLog(date: _s(m, 'date'), id: _s(m, 'id'), trait: _s(m, 'trait'), note: _s(m, 'note'), done: _b(m, 'done'), skip: _b(m, 'skip'));
}

/// 每天晚上的复盘
/// 「今天看了什么」写成的日记，一天一篇，可以自己改。ask 是「想一想」的那个问题，think 是他自己写的回答，只留在这台设备上
class DayDiary {
  String date, text, ask, think;
  int t;
  bool ai;
  DayDiary({required this.date, this.text = '', this.t = 0, this.ai = false, this.ask = '', this.think = ''});
  Map<String, dynamic> toJson() => {'date': date, 'text': text, 't': t, 'ai': ai, 'ask': ask, 'think': think};
  factory DayDiary.fromJson(Map m) => DayDiary(date: _s(m, 'date'), text: _s(m, 'text'), t: _i(m, 't', 0), ai: m['ai'] == true, ask: _s(m, 'ask'), think: _s(m, 'think'));
}

class DayReview {
  String date, did, stuck, next;
  int mood;
  DayReview({required this.date, this.did = '', this.stuck = '', this.next = '', this.mood = 3});
  Map<String, dynamic> toJson() => {'date': date, 'did': did, 'stuck': stuck, 'next': next, 'mood': mood};
  factory DayReview.fromJson(Map m) =>
      DayReview(date: _s(m, 'date'), did: _s(m, 'did'), stuck: _s(m, 'stuck'), next: _s(m, 'next'), mood: _i(m, 'mood', 3));
}

/// 找人聊天：想多联系的人
class Person {
  String id, name, phone, note;
  Person({String? id, required this.name, this.phone = '', this.note = ''}) : id = id ?? newId();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'note': note};
  factory Person.fromJson(Map m) => Person(id: _s(m, 'id', newId()), name: _s(m, 'name', '朋友'), phone: _s(m, 'phone'), note: _s(m, 'note'));
}

/// 本地大脑（手机上的 Gemma 4）的设置
class BrainSettings {
  bool enabled, vision, canLock, gpu, cellular;
  String model, freq, src;
  BrainSettings({this.enabled = false, this.vision = false, this.canLock = true, this.gpu = true, this.cellular = false, this.model = '', this.freq = 'smart', this.src = 'ms'});
  Map<String, dynamic> toJson() =>
      {'enabled': enabled, 'vision': vision, 'canLock': canLock, 'gpu': gpu, 'cellular': cellular, 'model': model, 'freq': freq, 'src': src};
  factory BrainSettings.fromJson(Map m) => BrainSettings(
      enabled: _b(m, 'enabled'),
      vision: _b(m, 'vision'),
      canLock: _b(m, 'canLock', true),
      gpu: _b(m, 'gpu', true),
      cellular: _b(m, 'cellular'),
      model: _s(m, 'model'),
      freq: _s(m, 'freq', 'smart'),
      src: _s(m, 'src', 'ms'));
}

/// 倒数日：考试、截止日期、出发的日子……倒着数
class Countdown {
  String id, title, date;
  Countdown({String? id, required this.title, required this.date}) : id = id ?? newId();
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'date': date};
  factory Countdown.fromJson(Map m) => Countdown(id: _s(m, 'id', newId()), title: _s(m, 'title', '倒数日'), date: _s(m, 'date'));
}
