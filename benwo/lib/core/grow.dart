// 动物升阶：只有算法，不碰界面。读 assets/grow.json。
// 三条底线写死在这里：不影响锁；不记连续几天；一天只算一件。
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

class GrowTask {
  final String id, text, road; // road 空 = 口袋里的，要碰上了才做
  final int min;
  const GrowTask(this.id, this.text, this.road, this.min);
  factory GrowTask.of(Map m) => GrowTask('${m['id']}', '${m['text']}', '${m['road'] ?? ''}', m['min'] is int ? m['min'] as int : 5);
}

class Stage {
  final String practice, title, gate;
  final List<GrowTask> tasks, pocket;
  const Stage(this.practice, this.title, this.gate, this.tasks, this.pocket);
  factory Stage.of(Map m) => Stage('${m['practice']}', '${m['title']}', '${m['gate']}', [for (final t in m['tasks'] as List) GrowTask.of(t as Map)], [for (final t in m['pocket'] as List) GrowTask.of(t as Map)]);
}

class Animal {
  final String id, name, intro, lastTitle, lastDone;

  /// 第五阶要做几天
  final int lastDays;
  final List<Stage> stages;
  final List<String> steps;
  const Animal(this.id, this.name, this.intro, this.stages, this.lastTitle, this.steps, this.lastDone, this.lastDays);
  factory Animal.of(Map m) => Animal('${m['id']}', '${m['animal']}', '${m['intro']}', [for (final s in m['stages'] as List) Stage.of(s as Map)], '${(m['final'] as Map)['title']}',
      [for (final s in (m['final'] as Map)['steps'] as List) '$s'], '${(m['final'] as Map)['done']}', (m['final'] as Map)['days'] is int ? (m['final'] as Map)['days'] as int : 14);
}

/// 一只动物养到哪了。换一只不会丢，回来接着养
class Grown {
  int stage; // 1 到 5，6 是养成了
  final Map<String, int> times; // 任务 id → 做了几次
  String day, today; // 今天算过的那一天；今天这一件的 id
  String was; // 再上一件的 id：点错了撤回时放回去
  Grown({this.stage = 1, Map<String, int>? times, this.day = '', this.today = '', this.was = ''}) : times = times ?? {};
  Map<String, dynamic> toJson() => {'stage': stage, 'times': times, 'day': day, 'today': today, 'was': was};
  factory Grown.of(Map m) => Grown(
      stage: (m['stage'] is int ? m['stage'] as int : 1).clamp(1, 6),
      times: {for (final e in (m['times'] is Map ? m['times'] as Map : const {}).entries) '${e.key}': e.value is int ? e.value as int : 0},
      day: '${m['day'] ?? ''}',
      today: '${m['today'] ?? ''}',
      was: '${m['was'] ?? ''}');
}

class Grow {
  static Future<List<Animal>>? _all;
  static Future<List<Animal>> all() => _all ??= rootBundle.loadString('assets/grow.json').then((t) => [for (final m in jsonDecode(t) as List) Animal.of(m as Map)]);

  /// 四个问题，每个二选一，帮不知道选哪只的人挑一只。只在这台设备上算，答案不存
  static const ask = [
    ('累了一天，怎么缓过来', '自己待着', '找人说说话'),
    ('跟人讲一件事，先讲', '具体发生了什么', '它让我想到什么'),
    ('朋友来诉苦，你先', '帮他想办法', '听他说完'),
    ('周末出门', '先定好去哪', '到时候再看'),
  ];
  static const _pick = ['河狸', '猫', '企鹅', '小熊猫', '猫头鹰', '章鱼', '鹿', '蝴蝶', '牧羊犬', '猎豹', '大象', '鹦鹉', '狼', '狐狸', '大雁', '水獭'];

  /// 每个答案是 0（前一个）或 1（后一个）
  static String suggest(List<int> a) => _pick[a[0] * 8 + a[1] * 4 + a[2] * 2 + a[3]];

  static const need = 4, full = 2;

  static bool isFull(Grown g, GrowTask t) => (g.times[t.id] ?? 0) >= (t.road.isEmpty ? 1 : full);

  /// 几个脚印亮了，最多四个
  static int paws(Animal a, Grown g) {
    if (g.stage > a.stages.length) return need;
    final s = a.stages[g.stage - 1];
    return min(need, [...s.tasks, ...s.pocket].where((t) => isFull(g, t)).length);
  }

  static bool gateOpen(Animal a, Grown g) => g.stage <= a.stages.length && paws(a, g) >= need;

  /// 换路页要的：和现在的心情对得上的一件。先给没做满的；都满了也照样给，那一刻有用比进度要紧
  static GrowTask? forRoad(Animal a, Grown g, String road, int seed, {int most = 99}) {
    if (g.stage > a.stages.length) return null;
    var l = a.stages[g.stage - 1].tasks.where((t) => t.road == road && t.min <= most).toList();
    if (l.isEmpty) return null;
    final left = l.where((t) => !isFull(g, t)).toList();
    if (left.isNotEmpty) l = left;
    return l[Random(seed).nextInt(l.length)];
  }

  /// 夜里做得来的：5 分钟以内，不找人、不出门、不吃喝、不出汗
  static final _loud = RegExp(r'约|问候|夸|谢|告诉|问(一个人|朋友)|找一?个|发(给|一)|讲给|跟人|说几句|说一声|[今晚给].*回|给人|让一个人|别人[先说]|一个人[^，]*(听|旁边|加)|出门|下楼|走|路边|没去过|吃|菜|饭|汗|跳|深蹲|电影|一部片|一整天|半天|一小时');
  static bool quiet(GrowTask t) => t.min <= 5 && !_loud.hasMatch(t.text);

  /// 升阶页要的「今天这一件」：先补只做过一次的，再给没做过的。昨天那件尽量不连着给，夜里先给安静的。
  /// skip 是按了几次「换一件」：挨个换过去，不会按了没反应
  static GrowTask? forToday(Animal a, Grown g, int seed, {bool night = false, int skip = 0}) {
    if (g.stage > a.stages.length || gateOpen(a, g)) return null;
    final l = a.stages[g.stage - 1].tasks.where((t) => !isFull(g, t)).toList()..shuffle(Random(seed));
    if (l.isEmpty) return null;
    int late(GrowTask t) => (night && !quiet(t) ? 4 : 0) + (t.id == g.today ? 2 : 0) + ((g.times[t.id] ?? 0) > 0 ? 0 : 1);
    return [for (var n = 0; n < 8; n++) ...l.where((t) => late(t) == n)][skip % l.length];
  }

  /// 这一阶还有几件没做满：只剩一件就没得换
  static int left(Animal a, Grown g) => g.stage > a.stages.length ? 0 : a.stages[g.stage - 1].tasks.where((t) => !isFull(g, t)).length;

  /// 做了，或者做了一半，都一样算。一天只算一件；返回这一次算没算
  static bool did(Grown g, GrowTask t, String day) {
    if (t.road.isEmpty) {
      if (isFull(g, t)) return false;
      g.times[t.id] = 1; // 口袋里的碰上就算，不占今天那一件
      return true;
    }
    if (g.day == day) return false;
    _mark(g, t.id, day);
    return true;
  }

  static void _mark(Grown g, String id, String day) {
    g.day = day;
    g.was = g.today;
    g.today = id;
    g.times[id] = (g.times[id] ?? 0) + 1;
  }

  /// 点错了：把今天那一件收回来。口袋里的传它自己
  static void undo(Grown g, String day, [GrowTask? pocket]) {
    if (pocket != null) {
      g.times.remove(pocket.id);
      return;
    }
    if (!canUndo(g, day)) return;
    final n = (g.times[g.today] ?? 0) - 1;
    n > 0 ? g.times[g.today] = n : g.times.remove(g.today);
    g.today = g.was;
    g.day = g.was = '';
  }

  /// 刚升过阶就不能撤了：那一件已经用掉了
  static bool canUndo(Grown g, String day) => g.day == day && g.today.isNotEmpty;

  /// 第五阶：这十四天做了几天。断了也接着数，不清零
  static int lastDone(Grown g) => g.times['last'] ?? 0;
  static bool didLast(Grown g, String day) {
    if (g.stage != 5 || g.day == day) return false;
    _mark(g, 'last', day);
    return true;
  }

  static bool lastOpen(Animal a, Grown g) => g.stage == 5 && lastDone(g) >= a.lastDays;

  /// 过阶任务做到了。门没开就不动
  static bool pass(Animal a, Grown g) {
    if (!gateOpen(a, g) && !lastOpen(a, g)) return false;
    g.stage++;
    g.today = g.was = '';
    return true;
  }
}
