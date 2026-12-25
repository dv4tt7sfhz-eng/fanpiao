// 信息饮食「体检报告」：统计安卓端记录的用量，交给 AI 写成每周报告；没有 AI 时按规则生成。
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'llm.dart';

/// 成人内容只留在这台设备上：发给云端的数字里先拿掉它，不混在「垃圾」里带出去
Map<String, dynamic> noAdult(Map<String, dynamic> data) => {
      ...data,
      'usage': {
        for (final e in (data['usage'] is Map ? data['usage'] as Map : const {}).entries)
          e.key: e.value is Map ? {for (final x in (e.value as Map).entries) if (x.key != 'adult') x.key: x.value} : e.value
      },
    };

/// iPhone 的「今天，写成一段话」：发出去之前拿掉 App 名字和成人内容，剩下的才是隐私页里写的那几样
String safeDay(String text) => [
      for (final line in text.split('\n'))
        if (!line.startsWith('App：'))
          () {
            final i = line.indexOf('：');
            if (i < 0) return RegExp('成人|色情').hasMatch(line) ? '' : line;
            final l = line.substring(i + 1).replaceAll('。', '').split('、').where((x) => !RegExp('成人|色情').hasMatch(x)).join('、');
            return l.isEmpty ? '' : '${line.substring(0, i + 1)}$l。';
          }()
    ].where((x) => x.isNotEmpty).join('\n');

class DietStat {
  int good = 0, neutral = 0, junk = 0; // 分钟
  final Map<String, int> byCat = {};
  int get total => good + neutral + junk;
}

class Reporter {
  /// usage 的键是 yyyyMMddHH，值是 {类别: 秒}
  static DietStat sum(Map<String, dynamic> data, String fromDay, String toDay) {
    final st = DietStat();
    final from = fromDay.replaceAll('-', ''), to = toDay.replaceAll('-', '');
    final usage = data['usage'] is Map ? data['usage'] as Map : {};
    final secs = <String, int>{};
    usage.forEach((k, v) {
      final day = '$k'.length >= 8 ? '$k'.substring(0, 8) : '';
      if (day.compareTo(from) < 0 || day.compareTo(to) > 0 || v is! Map) return;
      v.forEach((cat, s) => secs['$cat'] = (secs['$cat'] ?? 0) + (s is int ? s : int.tryParse('$s') ?? 0));
    });
    secs.forEach((cat, s) {
      final m = (s / 60).round();
      st.byCat[cat] = m;
      switch (dietOf(cat)) {
        case 'good':
          st.good += m;
        case 'junk':
          st.junk += m;
        default:
          st.neutral += m;
      }
    });
    return st;
  }

  /// iPhone：把今天这段话给 AI 看一眼。返回（一句话，一个小建议，提示）
  static Future<(String, String, String)> today(AppStore s, String text) async {
    (String, String, String) rule(String msg) {
      final r = RegExp(r'(\d+) 分钟');
      final junk = [for (final k in const ['短视频', '信息流', '长视频', '游戏']) RegExp('$k (\\d+) 分钟').firstMatch(text)?.group(1)].fold(0, (a, b) => a + (int.tryParse(b ?? '') ?? 0));
      if (!r.hasMatch(text)) return ('今天看得很少。', '照这样就好。', msg);
      return junk >= 60
          ? ('今天刷了 $junk 分钟。', '下次想伸手时，先呼一口气，只做最小的那一步。', msg)
          : ('今天刷了 $junk 分钟，还算平稳。', '照这样就好。', msg);
    }

    if (!s.llm.ready) return rule('');
    try {
      final j = await Llm.chatJson(s.llm, '你是一个温和、懂脑科学的数字健康教练，帮用户把「不舒服就刷手机」换成小小的新习惯。你只输出 JSON。',
          '这是用户今天在手机上看的东西（手机自己汇总的）：\n${safeDay(text)}\n\n${_taskText(s)}\n\n'
          '请判断：他是在休息、找投入，还是在躲一件事？刷的内容和他的目标有没有关系？语气温和，不批评，不要说固定的时间限制。'
          '只输出 JSON：{"summary":"40字以内，说出你看到的规律","advice":"40字以内，一个明天就能做的小动作"}');
      return ('${j['summary'] ?? ''}', '${j['advice'] ?? ''}', '');
    } catch (e) {
      return rule('AI 没连上，这次按规则说。');
    }
  }

  static List<Map> events(Map<String, dynamic> data, int sinceMs) =>
      (data['events'] is List ? data['events'] as List : []).whereType<Map>().where((e) => (e['t'] is int ? e['t'] as int : 0) >= sinceMs).toList();

  /// 一次每小时分析，把数字说成一句。cats（类别 → 分钟）有就照着说，没有就用 junk、good 两个总数。
  /// iPhone 的「看看今天」没有分钟数，返回空的
  static String hourText(Map a) {
    final c = a['cats'] is Map ? a['cats'] as Map : const {};
    final top = [for (final e in c.entries) if (e.key != 'adult' && categoryNames.containsKey(e.key) && e.value is int && (e.value as int) > 0) e]..sort((x, y) => (y.value as int) - (x.value as int));
    if (top.isNotEmpty) return top.take(2).map((e) => '${categoryNames[e.key]} ${e.value} 分钟').join('，');
    if (a['junk'] is! int || a['good'] is! int) return '';
    final l = [if ((a['junk'] as int) > 0) '刷了 ${a['junk']} 分钟', if ((a['good'] as int) > 0) '学习和阅读 ${a['good']} 分钟'];
    return l.isEmpty ? '没有刷' : l.join('，');
  }

  /// 上一小时：最后那次分析，一个半小时以前的就不算「上一小时」了。没有返回 null
  static ({String text, String advice})? lastHour(Map data, DateTime now) {
    final a = (data['analyses'] is List ? data['analyses'] as List : const []).whereType<Map>().lastOrNull, t = a?['t'];
    if (a == null || t is! int || (now.millisecondsSinceEpoch - t).abs() > 5400000) return null;
    final text = hourText(a);
    return text.isEmpty ? null : (text: text, advice: '${a['advice'] ?? ''}'.trim());
  }

  static String _taskText(AppStore s) {
    final g = s.active;
    if (g == null) return '还没有目标';
    final t = todayStr();
    var done = 0, total = 0;
    for (var i = 1; i <= 7; i++) {
      final d = s.dayOf(g, addDays(t, -i));
      if (d == null) continue;
      total += d.tasks.length;
      done += d.tasks.where((x) => x.done).length;
    }
    final w = s.currentWeek(g, t);
    return '目标：${g.title}；近7天任务完成 $done/$total；本周目标：${w?.target ?? '无'}';
  }

  /// 三条路这周的次数和时段（发给 AI 的就这些，不带具体 App）
  static String _roadText(Map<String, dynamic> roads) {
    final list = roads['roads'] is List ? (roads['roads'] as List).whereType<Map>() : const <Map>[];
    if (list.isEmpty) return '没有数据';
    final out = [
      for (final r in list)
        () {
          final w = r['week'] is Map ? r['week'] as Map : const {};
          return '${r['name']}：自己走 ${w['self'] ?? 0} 次、走新路 ${w['new'] ?? 0} 次、离开 ${w['left'] ?? 0} 次、走旧路 ${w['old'] ?? 0} 次';
        }()
    ];
    final rhythm = roads['rhythm'] is List ? roads['rhythm'] as List : const [];
    final slots = [
      for (var i = 0; i < rhythm.length; i++)
        if (rhythm[i] is List && (rhythm[i] as List).any((x) => x is int && x > 0)) '${i * 2}~${i * 2 + 2}点 ${(rhythm[i] as List).whereType<int>().fold(0, (a, b) => a + b)} 次'
    ];
    return '${out.join('；')}${slots.isEmpty ? '' : '\n最近两周伸手的时段：${slots.join('、')}'}';
  }

  static Future<(WeeklyReport, String)> weekly(AppStore s, Map<String, dynamic> data) async {
    final t = todayStr();
    final st = sum(data, addDays(t, -6), t), out = noAdult(data), sent = sum(out, addDays(t, -6), t);
    final ev = events(data, DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch);
    final adult = ev.where((e) => e['kind'] == 'adult').length;
    final roads = await Guard.roads();
    final perDay = List.generate(7, (i) {
      final d = addDays(t, -6 + i);
      final x = sum(out, d, d);
      return '$d：营养${x.good}分钟、中性${x.neutral}分钟、垃圾${x.junk}分钟';
    }).join('\n');
    final cats = sent.byCat.entries.where((e) => e.value > 0).map((e) => '${categoryNames[e.key] ?? e.key}${e.value}分钟').join('、');
    final w = s.weekStats();
    final user = '''请根据用户这一周的「信息饮食」数据写一份体检报告。把手机上看的内容当成吃的东西：学习、阅读是营养；短视频、刷信息流、游戏、长视频、购物是垃圾食品；聊天、工具、新闻是中性。
【近7天每天】
$perDay
【各类别合计】${cats.isEmpty ? '没有数据' : cats}
【三条路】${_roadText(roads)}
【目标情况】${_taskText(s)}
要求：语气温和，不批评人，用简单的中文；advice 给3条下周最值得做的具体小改变，要和脑科学或心理学原理有关。
只输出 JSON：{"score":0到100的整数,"title":"一句话结论","good":["做得好的地方"],"bad":["需要注意的地方"],"advice":["具体建议"]}''';
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      final j = await Llm.chatJson(s.llm, '你是一个温和、懂脑科学的数字健康教练。你只输出 JSON。', user);
      List<String> l(dynamic v) => v is List ? v.take(4).map((e) => '$e').toList() : [];
      return (
        WeeklyReport(
            t: now,
            score: (int.tryParse('${j['score']}') ?? 60).clamp(0, 100),
            title: '${j['title'] ?? ''}',
            good: l(j['good']),
            bad: l(j['bad']),
            advice: l(j['advice'])),
        '本周体检报告生成好了。'
      );
    } catch (e) {
      final ratio = st.total == 0 ? 0 : (st.good * 100 / (st.good + st.junk + 1)).round();
      return (
        WeeklyReport(
          t: now,
          score: st.total == 0 ? 0 : (40 + ratio * 0.6).round().clamp(0, 100),
          title: st.total == 0 ? '还没有足够的数据，先开启守护服务用几天。' : '这周营养 ${st.good} 分钟，垃圾 ${st.junk} 分钟。',
          good: [
            if (st.good > 0) '这周有 ${st.good} 分钟在学习和阅读。',
            if ((w['focusMin'] ?? 0) > 0) '专注了 ${w['focusCount']} 次，一共 ${w['focusMin']} 分钟。',
            if ((w['meetMin'] ?? 0) > 0) '和人见面 ${w['meetMin']} 分钟。',
          ],
          bad: [if (st.junk > 0) '短视频、游戏这类内容一共 ${st.junk} 分钟。', if (adult > 0) '识别到 $adult 次成人内容。'],
          advice: ['看看「刷的 App」里有没有漏掉的。', '换路页出现时，先做那一个小动作。', '睡前一小时把手机放到床够不着的地方。'],
        ),
        '$e。已按规则生成报告。'
      );
    }
  }
}
