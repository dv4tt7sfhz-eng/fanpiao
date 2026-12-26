// 「今天看了什么」：把这一天在屏幕上看的东西按时段摆出来，再写成一小段日记。
// 时段和分钟数是守护自己记的；写日记可以交给云端 AI，发出去的就是 [outline] 那几行字，一个字不多。
import '../core/dates.dart';
import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart' show categoryNames;
import 'llm.dart';

/// 一天里的一段：几点到几点、各类别几分钟、大概看的什么
class DayPart {
  final String name;
  final List<(String, int)> cats; // 类别 → 分钟，多的在前
  final List<String> saw; // 「看线性代数网课」这样的一句，不带 App 名字
  const DayPart(this.name, this.cats, this.saw);

  int get total => cats.fold(0, (a, c) => a + c.$2);
  String get mins => cats.map((c) => '${categoryNames[c.$1]} ${c.$2} 分钟').join('，');
}

const _parts = [('凌晨', 0, 5), ('早上', 5, 11), ('中午', 11, 14), ('下午', 14, 18), ('晚上', 18, 24)];

/// 聊天、付款、密码、成人内容：连自己看的日记里都不写
final _private = RegExp('成人|色情|裸|性感|密码|验证码|付款|支付|转账|银行|余额|聊天|私信');
final _verb = RegExp('[看刷读查写学听玩搜逛买做背练追]');

class Diary {
  /// 本地大脑那句「在抖音刷搞笑视频」里，只留「刷搞笑视频」。认不出来就不要
  static String clean(String doing, [String label = '']) {
    var x = doing.trim().replaceAll(RegExp(r'[\s。，；;,]+$'), '');
    if (x.isEmpty || _private.hasMatch(x)) return '';
    if (label.isNotEmpty) x = x.replaceAll(label, '');
    if (x.startsWith('在')) {
      final i = x.indexOf(_verb, 1);
      if (i < 0) return '';
      x = x.substring(i);
    }
    return x.length < 2 ? '' : String.fromCharCodes(x.runes.take(20));
  }

  static List<DayPart> parts(Map data, String day) {
    final d = day.replaceAll('-', ''), usage = data['usage'] is Map ? data['usage'] as Map : const {};
    final secs = [for (final _ in _parts) <String, int>{}], saw = [for (final _ in _parts) <String, int>{}];
    int at(int h) => _parts.indexWhere((p) => h >= p.$2 && h < p.$3);
    usage.forEach((k, v) {
      final key = '$k';
      if (key.length != 10 || !key.startsWith(d) || v is! Map) return;
      final h = int.tryParse(key.substring(8)) ?? -1, i = at(h);
      if (i < 0) return;
      v.forEach((c, s) {
        if (c != 'adult' && categoryNames.containsKey(c) && s is num) secs[i]['$c'] = (secs[i]['$c'] ?? 0) + s.toInt();
      });
    });
    for (final e in (data['brainLog'] is List ? data['brainLog'] as List : const []).whereType<Map>()) {
      final t = e['t'];
      if (t is! int || e['cat'] == 'adult' || e['cat'] == 'chat' || e['action'] == 'lock') continue;
      final w = DateTime.fromMillisecondsSinceEpoch(t);
      if (ymd(w) != day) continue;
      final x = clean('${e['doing'] ?? ''}', '${e['label'] ?? ''}');
      if (x.isNotEmpty) saw[at(w.hour)][x] = (saw[at(w.hour)][x] ?? 0) + 1;
    }
    return [
      for (var i = 0; i < _parts.length; i++)
        if (secs[i].values.any((s) => s >= 30) || saw[i].isNotEmpty)
          DayPart(
            _parts[i].$1,
            ([for (final e in secs[i].entries) if (e.value >= 30) (e.key, (e.value / 60).round().clamp(1, 1440))]..sort((a, b) => b.$2 - a.$2)).take(4).toList(),
            (saw[i].entries.toList()..sort((a, b) => b.value - a.value)).take(3).map((e) => e.key).toList(),
          )
    ];
  }

  /// iPhone 上没有分时段的内容，只有「刷到的多半是」那一行，今天的才有
  static String topics(Map data, String day) {
    if (day != todayStr()) return '';
    final m = RegExp('刷到的内容多半是：(.+?)。').firstMatch('${data['dayText'] ?? ''}');
    return (m?.group(1) ?? '').split('、').where((x) => x.isNotEmpty && !_private.hasMatch(x)).join('、');
  }

  /// 这一天做成的事。复盘里写的字不放进来：那是只给自己看的
  /// out = true：要发出去的，复盘和「第一步」里写的事只说有几件，名字不出这台设备
  static List<String> done(AppStore s, String day, {bool out = false}) {
    bool on(int t) => ymd(DateTime.fromMillisecondsSinceEpoch(t)) == day;
    final focus = s.focusLogs.where((f) => f.kind == 'focus' && on(f.t)).fold(0, (a, f) => a + f.minutes);
    final g = s.active, tasks = g == null ? const <TaskItem>[] : (s.dayOf(g, day)?.tasks ?? const <TaskItem>[]);
    final did = [for (final k in tasks) if (k.done && !(out && k.secret) && !_private.hasMatch(k.title)) k.title];
    final own = out ? tasks.where((k) => k.done && k.secret).length : 0;
    final habits = [for (final h in s.habits) if (!h.archived && h.doneOn(day) && !_private.hasMatch(h.name)) h.name];
    return [
      if (focus > 0) '专注了 $focus 分钟',
      if (did.isNotEmpty) '做完了：${did.take(5).join('、')}',
      if (own > 0) '还做完了 $own 件自己记的事',
      if (habits.isNotEmpty) '打了卡：${habits.take(5).join('、')}',
    ];
  }

  /// 发给 AI 的全部内容，页面上也照这个给他看
  static String outline(AppStore s, Map data, String day) => [
        for (final p in parts(data, day)) '${p.name}：${[if (p.cats.isNotEmpty) p.mins, if (p.saw.isNotEmpty) p.saw.join('、')].join('。')}',
        if (topics(data, day) case final t when t.isNotEmpty) '刷到的多半是：$t',
        ...done(s, day, out: true),
      ].join('\n');

  /// 没有 AI 的时候自己写：只说看见的，不猜心情
  static String plain(AppStore s, Map data, String day) {
    final l = parts(data, day), out = <String>[];
    for (final p in l) {
      if (p.cats.isEmpty) {
        out.add('${p.name}${p.saw.first}。');
        continue;
      }
      final c = p.cats.first;
      out.add('${p.name}${_say(c.$1)}，${c.$2} 分钟${p.saw.isEmpty ? '' : '，${p.saw.first}'}。');
    }
    final t = topics(data, day);
    if (t.isNotEmpty) out.add('刷到的多半是$t。');
    out.addAll(done(s, day).map((x) => '$x。'));
    return out.join();
  }

  /// 「想一想」：看完就散了，留一个问题自己答。先问看过的那样东西，没有就按看得最多的那一类问
  static String question(Map data, String day) {
    final l = parts(data, day), sum = <String, int>{};
    for (final p in l) {
      for (final (c, m) in p.cats) {
        sum[c] = (sum[c] ?? 0) + m;
      }
    }
    const learn = {'study', 'reading', 'news'}, scroll = {'shortvideo', 'feed', 'video'};
    final top = (sum.entries.where((e) => learn.contains(e.key) || scroll.contains(e.key)).toList()..sort((a, b) => b.value - a.value)).firstOrNull?.key ?? '';
    if (learn.contains(top)) return '今天看的里面，挑一点讲给室友听，你会怎么说？';
    if (scroll.contains(top)) return '今天刷到的里面，哪一条明天还想得起来？';
    return '今天最想记住的一件事是什么？';
  }

  static String _say(String c) => switch (c) {
        'study' => '主要在学习',
        'reading' => '主要在读东西',
        'shortvideo' => '多半在刷短视频',
        'video' => '多半在看长视频',
        'feed' => '多半在刷信息流',
        'game' => '多半在玩游戏',
        'shopping' => '多半在逛购物',
        'news' => '多半在看新闻',
        'chat' => '多半在聊天',
        'tool' => '主要在用工具软件',
        _ => '主要在用别的软件',
      };

  /// 写一篇。返回（日记，提示）；提示空的就是一切正常
  static Future<(DayDiary, String)> write(AppStore s, Map data, String day) async {
    final text = outline(s, data, day), now = DateTime.now().millisecondsSinceEpoch;
    final ask = question(data, day);
    DayDiary rule() => DayDiary(date: day, text: plain(s, data, day), t: now, ask: ask);
    if (!s.llm.ready && !s.llm.local && !await Llm.localReady()) return (rule(), '');
    try {
      final j = await Llm.chatJson(
          s.llm,
          '你帮用户写一小段日记，用「我」来写，像他自己晚上随手记的。你只输出 JSON。',
          '这是我今天在屏幕上看的东西和做的事，设备自己记的：\n$text\n\n'
          '写成一段日记，80 到 150 个字。要求：\n'
          '1. 只写上面有的事，不编没有的细节、人和心情。\n'
          '2. 按时间顺着写，数字挑一两个就够，不要全列。\n'
          '3. 不批评，不喊口号，不给建议。刷得多就平平常常地说刷了一会儿。\n'
          '4. 简单的中文，短句子。\n'
          '再给我留一个「想一想」的问题：25 个字以内，关于今天看的某一样东西，让我用自己的话答一句。不说教，不问为什么刷手机。\n'
          '只输出 JSON：{"diary":"日记正文","ask":"问题"}');
      final x = '${j['diary'] ?? ''}'.trim();
      if (x.runes.length < 10) return (rule(), 'AI 没写出来，先照记录写了一篇。');
      final q = '${j['ask'] ?? ''}'.trim();
      return (DayDiary(date: day, text: String.fromCharCodes(x.runes.take(600)), t: now, ai: true, ask: q.runes.length < 5 || q.runes.length > 60 ? ask : q), '');
    } catch (e) {
      return (rule(), '$e。先照记录写了一篇。');
    }
  }
}
