// 跟灯球说话：你说一句，它回一两句，再给一张卡片。按了卡片才去做，它自己什么都不动。
// 用你填的云端模型（或者手机上的本地大脑）；都没有时只认几句固定的话。
import '../core/care.dart';
import '../core/dates.dart';
import '../core/free.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/when.dart';
import 'llm.dart';

/// 卡片能做的事
enum CardKind { plan, trim, goal, habit, log, start, focus, rain, read, write, calm, review, record, why, call, save }

class TalkCard {
  final CardKind kind;
  final String title, at, day, road;

  /// 接在哪件每天都做的事后面（吃完晚饭）
  final String cue;

  /// 换的是哪个新习惯（rain、stretch……）
  final String key;
  final int min;
  const TalkCard(this.kind, {this.title = '', this.at = '', this.day = '', this.road = '', this.cue = '', this.key = '', this.min = 0});
}

class TalkTurn {
  final String say;
  final TalkCard? card;

  /// AI 没连上的原因（已经先用固定的话回了）
  final String trouble;
  const TalkTurn(this.say, {this.card, this.trouble = ''});
}

const planDays = ['今天', '明天', '后天'];
final _hm = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$');

String _cut(dynamic v, int n) {
  final s = '${v ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length > n ? s.substring(0, n) : s;
}

int _near(dynamic v, List<int> all, int d) {
  final n = v is num ? v.toInt() : int.tryParse('$v') ?? d;
  return all.reduce((a, b) => (a - n).abs() <= (b - n).abs() ? a : b);
}

/// 把一件小事放进计划。说「每天」就记成每天固定的，一直都有；没有目标时先建一个「我的小事」
Future<void> addSmall(AppStore s, {required String title, required String at, required int min, required String day, String cue = '', DateTime? now}) async {
  if (careFor(title) != null) return; // 这种话不排成一件事
  final n = now ?? DateTime.now(), t = ymd(n), g = s.ensureGoal(now: n, min: min), i = planDays.indexOf(day), late = at.compareTo(hmOf(n)) < 0;
  if (i < 0) {
    // 同一件再说一次是改时间，不叠加。今天那个点已经过了就从明天开始
    for (final x in g.daily.where((x) => x.title == title).toList()) {
      s.dropDaily(g, x, n);
    }
    g.daily.add(Daily(title: title, at: at, min: min, cue: cue, since: late ? addDays(t, 1) : t));
    s.fillDaily(g, n);
  } else {
    // 只做今天的，点过了就放到马上
    s.dayFor(g, addDays(t, i)).tasks.add(TaskItem(title: title, time: i == 0 && late ? soonHm(n) : at, min: min, how: cue.isEmpty ? '' : '$cue就做', cue: cue, src: 'me'));
  }
  await s.save();
}

/// 他没说几点，就挑空着的：不撞上课，也不撞已经排好的。day 是 今天／明天／后天／每天
String _freeFor(AppStore s, String at, int min, String day, String q, DateTime now) {
  final p = s.profile, i = planDays.indexOf(day), g = s.active, wake = RegExp(r'^\d{2}:\d{2}$').hasMatch(p?.wake ?? '') ? p!.wake : '07:00';
  if (readWhen(q, wake: wake).at.isNotEmpty) return at;
  if (i < 0) return freeAt(p, at, min, have: [for (final x in g?.daily ?? const <Daily>[]) TaskItem(time: x.at, min: x.min)]);
  final d = addDays(ymd(now), i);
  return freeAt(p, at, min, date: d, have: g == null ? const [] : s.dayOf(g, d)?.tasks ?? const [], now: now);
}

/// 这三天里还没做的、叫这个名字的事（名字能对上一半就算）
List<TaskItem> sameName(AppStore s, String title) {
  final g = s.active, t = todayStr();
  if (g == null || title.trim().isEmpty) return const [];
  final all = [for (var i = 0; i < 3; i++) ...(s.dayOf(g, addDays(t, i))?.tasks ?? const <TaskItem>[]).where((k) => !k.done && !k.skip)];
  final hit = all.where((k) => k.title.contains(title) || title.contains(k.title)).firstOrNull;
  return hit == null ? const [] : all.where((k) => k.title == hit.title).toList();
}

/// 今天还没做的，按时间排
List<TaskItem> todoToday(AppStore s) {
  final g = s.active;
  if (g == null) return const [];
  return (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]).where((k) => !k.done && !k.skip).toList()..sort((a, b) => a.time.compareTo(b.time));
}

class Talk {
  static final _why = RegExp('为什么.{0,4}拦|干嘛拦|拦错');
  static final _count = RegExp('(这周|上周|最近|今天|这几天|昨天).{0,4}(表现|进步|退步)|^(我)?(这周|最近|这几天)(过得|表现)?怎么样|(拦|刷|伸手|进去|走开).{0,4}(几次|多少次)|(几次|多少次).{0,4}(拦|刷)');

  static Future<TalkTurn> ask(AppStore s, Map roads, List<({bool me, String text})> before, String q) async {
    // 这几种不交给云端：一种要马上接住，一种说的是你开了什么软件，一种照着记录数就行
    final care = _care(before, q);
    if (care != null) return care;
    if (_why.hasMatch(q)) return _because(roads);
    if (_count.hasMatch(q)) return _week(roads, q, DateTime.now());
    if (!s.llm.local && !s.llm.ready && !await Llm.localReady()) return guess(s, q);
    try {
      final open = _open(before), said = open.length > 8 ? open.sublist(open.length - 8) : open;
      final j = await Llm.chatJson(s.llm, rules(s, roads, DateTime.now()), [if (said.isNotEmpty) '前面聊过：\n${said.map((x) => '${x.me ? '他' : '你'}：${x.text}').join('\n')}\n', '他现在说：$q', '只回一个 JSON。'].join('\n'),
          timeout: const Duration(seconds: 45));
      return read(j, s, roads, q) ?? guess(s, q);
    } catch (e) {
      final g = guess(s, q);
      return TalkTurn(g.say, card: g.card, trouble: '$e');
    }
  }

  /// 很难受的话：先接住人，只给电话，不给任何要做的事。刚说完下一句也还陪着，说好一点了才放下
  static TalkTurn? _care(List<({bool me, String text})> before, String q) {
    const call = TalkCard(CardKind.call);
    final say = careFor(q);
    if (say != null) return TalkTurn(say, card: call);
    final last = before.isEmpty || before.last.me || !isCare(before.last.text) || before.last.text == careBetter ? '' : before.last.text;
    if (last.isEmpty) return null;
    if (feelsBetter(q)) return const TalkTurn(careBetter);
    return last == careStay ? null : const TalkTurn(careStay, card: call);
  }

  /// 当时没交给云端的那几句（很难受的话、开了什么软件），后面接着聊也不带出去
  static List<({bool me, String text})> _open(List<({bool me, String text})> before) => [
        for (var i = 0; i < before.length; i++)
          if (!(before[i].me ? _shut(before[i].text, i + 1 < before.length ? before[i + 1].text : '') : _shut(i > 0 && before[i - 1].me ? before[i - 1].text : '', before[i].text))) before[i]
      ];
  static bool _shut(String q, String a) => careFor(q) != null || isCare(a) || _why.hasMatch(q);

  /// 三条路这周的次数：自己走开、拦下后走新路、还是进去、直接离开
  /// key 是 weekBefore 就数上周的
  static ({int self, int fresh, int old, int left, int before}) counts(Map roads, [String key = 'week']) {
    var a = 0, b = 0, c = 0, d = 0, e = 0;
    int n(dynamic m, String k) => m is Map && m[k] is num ? (m[k] as num).toInt() : 0;
    for (final r in (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>()) {
      final w = r[key];
      a += n(w, 'self');
      b += n(w, 'new');
      c += n(w, 'old');
      d += n(w, 'left');
      e += n(r['weekBefore'], 'old');
    }
    return (self: a, fresh: b, old: c, left: d, before: e);
  }

  /// 今天拦下几次、走了新路几次、还是进去几次、自己走开几次
  static ({int hit, int fresh, int old, int self}) today(Map roads, DateTime now) {
    final from = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch, to = DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch;
    var a = 0, b = 0, c = 0, d = 0;
    for (final r in (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>()) {
      for (final h in (r['hits'] is List ? r['hits'] as List : const []).whereType<Map>()) {
        if (h['t'] is! num || (h['t'] as num) < from || (h['t'] as num) >= to) continue;
        switch (h['r']) {
          case 'self':
            d++;
          case 'seen':
            break;
          case final k:
            a++;
            if (k == 'new') b++;
            if (k == 'old') c++;
        }
      }
    }
    return (hit: a, fresh: b, old: c, self: d);
  }

  /// 「我这周怎么样」：照记录数，不用问 AI
  static TalkTurn _week(Map roads, String q, DateTime now) {
    // 问昨天就数昨天，别拿这周的来答
    final day = q.contains('今天') ? '今天' : (q.contains('昨天') ? '昨天' : '');
    if (day.isNotEmpty) {
      final t = today(roads, day == '今天' ? now : DateTime(now.year, now.month, now.day - 1));
      return TalkTurn(t.hit + t.self == 0 ? (day == '今天' ? '今天还没有拦过你。' : '昨天没有拦过你。') : '$day拦下你 ${t.hit} 次，${t.fresh} 次走了新路，${t.old} 次还是进去。${t.self > 0 ? '你自己放下 ${t.self} 次。' : ''}', card: const TalkCard(CardKind.record));
    }
    if (q.contains('上周') && !q.contains('这周')) {
      final b = counts(roads, 'weekBefore');
      return TalkTurn(b.self + b.fresh + b.old + b.left == 0 ? '上周还没有记录。' : '上周你自己走开 ${b.self} 次，拦下来后走新路 ${b.fresh} 次，还是进去 ${b.old} 次。', card: const TalkCard(CardKind.record));
    }
    final n = counts(roads);
    if (n.self + n.fresh + n.old + n.left == 0) return const TalkTurn('它还在认识你，再过几天这里就有数了。', card: TalkCard(CardKind.record));
    final more = n.old < n.before
        ? '进去的次数比上周少 ${n.before - n.old} 次。'
        : n.old > n.before && n.before > 0
            ? '进去的次数比上周多一点，今晚从最小的那件做起。'
            : '';
    return TalkTurn('这周你自己走开 ${n.self} 次，拦下来后走新路 ${n.fresh} 次，还是进去 ${n.old} 次。$more', card: const TalkCard(CardKind.record));
  }

  static const _road = {'tired': '累', 'bored': '无聊', 'avoid': '躲事'};

  /// 每条路能换成哪些新习惯：key → 名字
  static Map<String, String> _choices(Map roads, String road) => {
        for (final h in (roads['habits'] is Map && roads['habits'][road] is List ? roads['habits'][road] as List : const []).whereType<Map>()) '${h['k']}': '${h['name']}',
      };

  static String rules(AppStore s, Map roads, DateTime now) {
    final g = s.active, t = ymd(now), n = counts(roads), d = today(roads, now), all = g == null ? const <TaskItem>[] : (s.dayOf(g, t)?.tasks ?? const <TaskItem>[]).where((k) => !k.skip).toList();
    // 复盘和换路页写的事只说有几件，名字不给云端
    final three = [
      for (var i = 0; i < 3; i++)
        for (final k in g == null ? const <TaskItem>[] : (s.dayOf(g, addDays(t, i))?.tasks ?? const <TaskItem>[])) (i, k)
    ], own = three.where((x) => x.$2.secret).length;
    final plan = [
      for (final (i, k) in three)
        if (!k.secret) '${planDays[i]} ${k.time} ${k.title} ${k.min} 分钟${k.done ? '（做完了）' : ''}'
    ];
    final went = [
      for (final r in (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>()) '${_road[r['id']] ?? ''}：${r['do'] ?? ''}'
    ];
    final can = [
      for (final e in _road.entries)
        if (_choices(roads, e.key).isNotEmpty) '${e.key}（${e.value}）：${_choices(roads, e.key).entries.map((x) => '${x.key}=${x.value}').join('、')}'
    ];
    return '''你是手机软件「本我」里的光球，帮一个大学生放下手机，去做他真正想做的事。现在是 ${mdCn(t)} ${weekdayCn(t)} ${pad2(now.hour)}:${pad2(now.minute)}。
他的目标：${g == null ? '还没写' : g.title}。作息：${s.profile == null ? '没填' : '${s.profile!.wake} 起，${s.profile!.sleep} 睡'}。
这三天的计划：${plan.isEmpty ? '还空着' : plan.join('；')}。${own > 0 ? '另有 $own 件他自己写的小事，名字没告诉你。' : ''}
他的三条路：${went.isEmpty ? '累了听雨声，无聊读 1 页，躲事只写 2 分钟' : went.join('，')}。
这周：自己放下 ${n.self} 次，拦下来后走新路 ${n.fresh} 次，还是进去刷 ${n.old} 次。今天：拦下 ${d.hit} 次，走新路 ${d.fresh} 次，进去 ${d.old} 次；计划做完 ${all.where((k) => k.done).length}/${all.length}。

只回一个 JSON：{"say":"……","card":{"kind":"……","title":"……","at":"19:30","day":"每天","min":10,"cue":"吃完晚饭"}}。用不上的格子可以不写，habit 多写 road 和 key。没有合适的事就写 "card":null。

say 怎么写：最多两句，一共 45 个字以内，简体中文，大白话。先用半句接住他这句话里的心情或者事，再给一件马上能做的小事。
- 只说做什么。不用「别」「不要」「又」「应该」「加油」「坚持」，不夸张，不说教，不讲大道理，不用感叹号。
- 一次只给一件事，量从最小的开始。他自己说了多久、多少，就照他说的。
- 他说难过的事，先认真接住，这一句里不提学习和计划。
- 前面聊过的话不重复。他只是打招呼、闲聊，就轻松回一句，card 写 null。
- 他问一个知识，用一句话答清楚，card 写 null。
- 你说的数字、时间、计划，只能来自上面这些和他说的话。

kind 只能是这几个，拿不准就写 null：
plan：把一件事放进这三天的计划。title 最多 12 个字，写成动作，带上量，像「背 10 个单词」。at 写几点，挑他醒着、和已有计划不撞的时候。day 写 今天、明天、后天 或 每天。min 从 5 到 60。cue 写接在哪件他每天都做的事后面，最多 8 个字，像「吃完晚饭」，想不出就写空。
trim：计划里已经有的那件事，他嫌太多、太长、做不完。title 照着计划里的名字写，min 写改成几分钟，大约减半。
goal：他说的是要几周、几个月才能做到的大目标，而且上面的目标里还没有。title 写目标，最多 14 个字，像「考过英语四级」。
habit：他说某种时候想换一件事做。road 和 key 从这里选：${can.isEmpty ? '现在不能换，card 写 null' : can.join('；')}。
log：他说做完了。title 照着计划里那件事的名字写。
start：现在就开始计划里今天的第一件。
focus：开专注，min 用 15、25、45 或 60，title 写在做什么。
rain：他累了、困了、脑子乱：听雨声，min 用 1 或 5。
read：他无聊：读 1 页。
write：他在躲一件事、拖着没开始：只写 2 分钟。
save：他正刷得停不下来：手机先断开 3 分钟。
calm：提前定一段可以刷的时间。day 写日期，像 ${addDays(t, 1)}，at 写几点，min 用 30、60 或 120，至少提前 1 小时。
review：他想回头看看今天、写几句今天的事。
你改不了拦截的松紧，也关不掉守护；他要这个，就告诉他去「自己」里改，要等一段冷静期，card 写 null。
他要是说到很难受、想伤害自己，认真接住，请他现在就找信得过的人，或者打 12356，card 写 null。''';
  }

  /// 看 AI 回的对不对，不对的卡片就不要
  static TalkTurn? read(Map j, AppStore s, [Map roads = const {}, String q = '']) {
    final say = _cut(j['say'], 90), c = j['card'], said = _dayIn(q, DateTime.now());
    if (say.isEmpty) return null;
    if (say.contains(careLine)) return TalkTurn(say, card: const TalkCard(CardKind.call));
    if (c is! Map) return TalkTurn(say);
    final title = _cut(c['title'], 14), at = _hm.hasMatch('${c['at']}') ? '${c['at']}'.padLeft(5, '0') : '', day = '${c['day'] ?? ''}'.trim();
    final card = switch ('${c['kind']}') {
      // 它写的日子不认识：照他说的那天；他说的那天不在这三天里，就不给卡片
      'plan' when title.isNotEmpty && (said != null || day == '每天' || planDays.contains(day)) => TalkCard(CardKind.plan, title: title, at: at.isEmpty ? '19:30' : at, day: planDays.contains(day) || day == '每天' ? day : (planDays.contains(said) ? said! : '每天'), cue: _cut(c['cue'], 8), min: (c['min'] is num ? (c['min'] as num).toInt() : 10).clamp(5, 60)),
      'trim' => _trim(s, title, c['min']),
      'goal' when title.isNotEmpty => TalkCard(CardKind.goal, title: title),
      'habit' => _habit(roads, '${c['road']}', '${c['key']}'),
      'review' => const TalkCard(CardKind.review),
      'log' => _log(s, title),
      'start' when todoToday(s).isNotEmpty => TalkCard(CardKind.start, title: todoToday(s).first.title, min: todoToday(s).first.min),
      'focus' => TalkCard(CardKind.focus, title: title, min: _near(c['min'], const [15, 25, 45, 60], 25)),
      'rain' => TalkCard(CardKind.rain, min: _near(c['min'], const [1, 5], 1)),
      'read' => const TalkCard(CardKind.read),
      'write' => const TalkCard(CardKind.write),
      'save' => const TalkCard(CardKind.save, min: 3),
      'calm' when at.isNotEmpty && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day) => TalkCard(CardKind.calm, at: at, day: day, min: _near(c['min'], const [30, 60, 120], 60)),
      _ => null,
    };
    // 它说的话里带着钟点的不改，不然话和卡片对不上
    if (card != null && card.kind == CardKind.plan && card.cue.isEmpty && q.isNotEmpty && readWhen(say).at.isEmpty) {
      final free = _freeFor(s, card.at, card.min, card.day, q, DateTime.now());
      return TalkTurn(say, card: TalkCard(CardKind.plan, title: card.title, at: free, day: card.day, min: card.min));
    }
    return TalkTurn(say, card: card);
  }

  /// 把计划里那件事改短：这三天里同名的一起改。对不上、没变短就不给
  static TalkCard? _trim(AppStore s, String title, dynamic min) {
    final k = sameName(s, title).firstOrNull;
    if (k == null) return null;
    final to = (min is num ? min.toInt() : k.min ~/ 2).clamp(5, 60);
    return to < k.min ? TalkCard(CardKind.trim, title: k.title, min: to) : TalkCard(CardKind.trim, title: k.title, min: (k.min ~/ 2).clamp(5, 60));
  }

  /// 换一个新习惯：只认那条路上真有的，已经是它就不用换
  static TalkCard? _habit(Map roads, String road, String key) {
    final name = _choices(roads, road)[key];
    if (name == null) return null;
    final now = (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>().where((r) => r['id'] == road).firstOrNull;
    return now?['habit'] == key ? null : TalkCard(CardKind.habit, road: road, key: key, title: name);
  }

  /// 找到计划里说的那件事；对不上就是今天的第一件
  static TalkCard? _log(AppStore s, String title) {
    final l = todoToday(s);
    if (l.isEmpty) return null;
    final k = l.where((x) => title.isNotEmpty && (x.title.contains(title) || title.contains(x.title))).firstOrNull ?? l.first;
    return TalkCard(CardKind.log, title: k.title);
  }

  static TalkTurn _because(Map roads) {
    Map? last;
    var road = '';
    for (final r in (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>()) {
      for (final h in (r['hits'] is List ? r['hits'] as List : const []).whereType<Map>()) {
        if (h['r'] == 'self' || h['r'] == 'seen' || (last != null && (h['t'] as num) <= (last['t'] as num))) continue;
        last = h;
        road = '${r['id']}';
      }
    }
    if (last == null) return const TalkTurn('这几天还没有拦过你。');
    final d = DateTime.fromMillisecondsSinceEpoch((last['t'] as num).toInt());
    const say = {'tired': '看起来是累了', 'bored': '看起来是无聊', 'avoid': '看起来有件事想躲一躲'};
    return TalkTurn('${pad2(d.hour)}:${pad2(d.minute)} 你点开${'${last['label'] ?? ''}'.isEmpty ? '了刷的软件' : last['label']}，那时候${say[road]}。拦错了可以改，它会记住。', card: TalkCard(CardKind.why, road: road));
  }

  static final _todo = RegExp('想|要|得|打算|每天|计划|目标|学|背|练|跑|写|读|看书|考|交|早起|早睡|锻炼|健身|运动');

  /// 听着是在问、在抱怨、在说不做、在改已经有的：不当成一件新的事
  static final _notPlan = RegExp(r'怎么|什么|如何|改少|太多|取消|不想|不去|不用|不要|不(?=[跑背写练学读看考])|改到|改成|挪到|推迟|都很|都刷|起不来|睡不着|熬夜|的计划|计划$|[^么]了[。!！~～]*$');
  static const _parts = '凌晨|早上|早晨|清晨|上午|中午|下午|傍晚|晚上|夜里';

  /// 没说几点，说了是哪一段：从那一段里找空
  static String _want(String q) => RegExp('早上|早晨|清晨|[明今每]早').hasMatch(q)
      ? '07:30'
      : q.contains('上午')
          ? '09:00'
          : q.contains('中午')
              ? '12:40'
              : q.contains('下午')
                  ? '15:00'
                  : q.contains('傍晚')
                      ? '17:30'
                      : '19:30';

  /// 从一句话里留下「做什么」：去掉「能不能帮我」「把…放到」「我想」和前面的「早上」
  static String _name(String t, int n) {
    var x = t.replaceAll(RegExp('[。！，,.!?？]'), '').trim();
    x = x.replaceFirst(RegExp('^(你)?(能不能|可不可以|可以|请你?|麻烦你?)?(帮我|给我)?(安排一下|安排|加上|加一个|加个|记一下|记得|提醒我|提醒)?'), '').replaceFirst(RegExp('吗\$'), '');
    x = RegExp('^把(.+?)(?:放到|排到|放在|排在|放进|排进|安排到|安排在|加到|加进)').firstMatch(x)?[1] ?? x;
    x = x.replaceFirst(RegExp('^(我)?(想要|想|要|得|打算)(?!法|念)'), '');
    final y = x.replaceFirst(RegExp('^($_parts)(?!的|自习|好)'), '').replaceFirst(RegExp('^(我)?(想要|想|要|得|打算)(?!法|念)'), '').trim();
    return _cut(y.isEmpty ? x : y, n);
  }

  /// 他说的是哪一天：今天／明天／后天／每天；没说是空的；这三天里没有的（下周、周日还早）是 null
  static String? _dayIn(String q, DateTime now) {
    if (RegExp('每天|天天|每晚|每早|从(?:今天|明天|后天)(?:开始|起)|(?:周|星期|礼拜)[一二三四五六日天]到(?:周|星期|礼拜)?[一二三四五六日天]').hasMatch(q)) return '每天';
    if (RegExp(r'大后天|下个?(?:周|星期|礼拜|月)|每个?(?:周|星期|礼拜|月)|\d+\s*[月号]').hasMatch(q)) return null;
    if (q.contains('后天')) return '后天';
    if (RegExp('明天|明早|明晚').hasMatch(q)) return '明天';
    if (RegExp('今天|今晚|今早').hasMatch(q)) return '今天';
    final m = RegExp('(?:周|星期|礼拜)([一二三四五六日天])').firstMatch(q);
    if (m == null) return '';
    final d = '一二三四五六日天'.indexOf(m[1]!).clamp(0, 6) + 1, far = (d - now.weekday) % 7;
    return far < 3 ? planDays[far] : null;
  }

  /// 没有 AI 的时候：认几种固定的话
  static TalkTurn guess(AppStore s, String q) {
    final l = todoToday(s), n = l.firstOrNull;
    if (RegExp('背完|做完|写完|跑完|读完|完成了|搞定').hasMatch(q) && !RegExp('(要|想|得|打算|没有?|把).{0,8}(背完|做完|写完|跑完|读完|搞定)|明天|后天|每天').hasMatch(q) && n != null) {
      final k = l.where((x) => q.contains(x.title.substring(0, x.title.length.clamp(0, 2)))).firstOrNull ?? n;
      return TalkTurn('记上，今天往前走了一步。', card: TalkCard(CardKind.log, title: k.title));
    }
    if (RegExp('停不下来|停不住|刷上头|一直在?刷|刷太久|刷了(好久|半天|一晚)|救大脑').hasMatch(q)) return const TalkTurn('那就先断开，3 分钟什么都不用做。', card: TalkCard(CardKind.save, min: 3));
    if (RegExp('累|困|烦|难受|头疼|焦虑|压力大').hasMatch(q)) return const TalkTurn('身体要的是休息。先听 1 分钟雨声。', card: TalkCard(CardKind.rain, min: 1));
    if (RegExp('无聊|没意思|没事干').hasMatch(q)) return const TalkTurn('找一件能投入的事，先读 1 页。', card: TalkCard(CardKind.read));
    if (RegExp('拖|不想写|不想做|躲').hasMatch(q)) return const TalkTurn('先开个头，只写 2 分钟，写差一点也行。', card: TalkCard(CardKind.write));
    // 说了哪一天、几点：就放那一天，别变成每天都做
    final now = DateTime.now(), day = _dayIn(q, now);
    final bare = q.replaceAll(RegExp('从?(?:今天|明天|后天)(?:开始|起(?!床))|(?:周|星期|礼拜)[一二三四五六日天]到(?:周|星期|礼拜)?[一二三四五六日天]'), '').replaceAll(RegExp('今天|明天|后天|每天|天天'), '').replaceAll(RegExp('[明今每]早'), '早上').replaceAll(RegExp('明晚|今晚|每晚'), '晚上').replaceAll(RegExp('(?:这|本)?(?:周|星期|礼拜)[一二三四五六日天]'), '').trim();
    final wake = RegExp(r'^\d{2}:\d{2}$').hasMatch(s.profile?.wake ?? '') ? s.profile!.wake : '07:00';
    // 「11 点前睡」说的是最晚到什么时候，提前一点叫他；「自习到 9 点」没说几点开始
    final by = RegExp(r'(点钟?|半|刻|分|\d)\s*(?:之前|以前|前)(?!面|后)').firstMatch(bare), text = by == null ? bare : bare.replaceRange(by.start, by.end, '${by[1]} ');
    final w = readWhen(text, wake: wake), long = readRanges(bare, wake: wake).isNotEmpty, until = !long && RegExp(r'(?<![放排加])到$').hasMatch(w.title);
    final clock = w.at.isEmpty || until ? '' : by == null ? w.at : addMin(w.at, RegExp('起床|起来').hasMatch(q) ? 0 : (RegExp('睡|上床').hasMatch(q) ? -30 : -60));
    final said = until ? w.title.substring(0, w.title.length - 1) : w.title, no = _notPlan.hasMatch(q), todo = _todo.hasMatch(q) || clock.isNotEmpty || until;
    if (day == null && todo) return const TalkTurn('我只排今天、明天、后天。更远的事，先说一小步，比如：今天晚上 8 点背 10 个单词。');
    final please = RegExp('帮我|给我|提醒我|能不能|可不可以').hasMatch(q), ask = RegExp(please ? '干嘛|干什么|做什么' : '干嘛|干什么|做什么|吗|呢|[?？]').hasMatch(q);
    final sit = RegExp('专注|写作业|学习|复习|自习').hasMatch(q);
    if (day != null && day.isNotEmpty && !ask && !no && todo && (clock.isNotEmpty || day != '今天' || !sit || RegExp('今[晚早]|$_parts').hasMatch(q))) {
      final name = _name(said, 14), min = long ? w.min.clamp(5, 180) : (day == '每天' ? 10 : 20), bed = s.profile?.sleep ?? '23:30';
      final at = clock.isNotEmpty ? clock : q.contains('睡前') && RegExp(r'^\d{2}:\d{2}$').hasMatch(bed) ? addMin(bed, -40) : _freeFor(s, _want(q), min, day, bare == text && !until ? q : '', now);
      if (name.isNotEmpty) return TalkTurn(day == '每天' ? '先从小的开始，一天 $min 分钟，放在${at == '19:30' ? '晚上 7 点半' : ' $at'}。' : '好，$day $at。', card: TalkCard(CardKind.plan, title: name, at: at, day: day, min: min));
    }
    if (sit) return const TalkTurn('好，先来 25 分钟，只做这一件。', card: TalkCard(CardKind.focus, min: 25));
    if (!no && RegExp('今天|干嘛').hasMatch(q) && n != null || RegExp('做什么|干什么').hasMatch(q) && n != null) return TalkTurn(n.secret ? '先做最近的一件。' : '先做最近的一件：${n.title}。', card: TalkCard(CardKind.start, title: n.title, min: n.min));
    // 听着不像一件想做的事：不硬塞进计划
    if (no || ask || !_todo.hasMatch(q)) return const TalkTurn('说一件你想做的事，比如：每天背 10 个单词。我帮你放进计划。');
    final t = _name(said, 12);
    // 说了几点就照他说的；没说就放在晚上 7 点半前后，每天都空着的时候
    final at = clock.isEmpty ? _freeFor(s, _want(q), 10, '每天', until ? '' : q, now) : clock;
    return TalkTurn('先从小的开始，一天 10 分钟，放在${at == '19:30' ? '晚上 7 点半' : ' $at'}。', card: TalkCard(CardKind.plan, title: t.isEmpty ? '最想做的那件事' : t, at: at, day: '每天', min: 10));
  }
}
