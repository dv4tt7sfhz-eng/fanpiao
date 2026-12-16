// 信息饮食「体检报告」：统计安卓端记录的用量，交给 AI 写成每周报告；没有 AI 时按规则生成。
import '../core/dates.dart';
import '../core/models.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'llm.dart';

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

  static List<Map> events(Map<String, dynamic> data, int sinceMs) =>
      (data['events'] is List ? data['events'] as List : []).whereType<Map>().where((e) => (e['t'] is int ? e['t'] as int : 0) >= sinceMs).toList();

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

  static Future<(WeeklyReport, String)> weekly(AppStore s, Map<String, dynamic> data) async {
    final t = todayStr();
    final st = sum(data, addDays(t, -6), t);
    final ev = events(data, DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch);
    final intercepts = ev.where((e) => e['kind'] == 'open').length;
    final adult = ev.where((e) => e['kind'] == 'adult').length;
    await RuleBook.all();
    final fired = <String, int>{};
    for (final e in ev) {
      final r = '${e['rule'] ?? ''}';
      if (r.isNotEmpty && r != 'open' && e['kind'] != 'wrong') fired[r] = (fired[r] ?? 0) + 1;
    }
    final wrongN = ev.where((e) => e['kind'] == 'wrong').length;
    final firedText = (fired.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${RuleBook.byId(e.key)?.name ?? e.key} ${e.value} 次').join('、');
    final perDay = List.generate(7, (i) {
      final d = addDays(t, -6 + i);
      final x = sum(data, d, d);
      return '$d：营养${x.good}分钟、中性${x.neutral}分钟、垃圾${x.junk}分钟';
    }).join('\n');
    final cats = st.byCat.entries.where((e) => e.value > 0).map((e) => '${categoryNames[e.key] ?? e.key}${e.value}分钟').join('、');
    final w = s.weekStats();
    final brainLog = (data['brainLog'] is List ? data['brainLog'] as List : []).whereType<Map>().where((e) => (e['t'] is int ? e['t'] as int : 0) >= DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch).toList();
    final brainStops = brainLog.where((e) => e['action'] == 'wait' || e['action'] == 'reason' || e['action'] == 'lock').length;
    final usage = data['screen'] is Map ? data['screen'] as Map : const {};
    final screen = usage['days'] is List
        ? (usage['days'] as List).whereType<Map>().map((d) => '${d['date']}：${d['total']}分钟，拿起手机${d['pickups']}次').join('；')
        : '';
    final moods = s.reviews.take(7).map((r) => r.mood).toList();
    final user = '''请根据用户这一周的「信息饮食」数据写一份体检报告。把手机上看的内容当成吃的东西：学习、阅读是营养；短视频、刷信息流、游戏、长视频、购物是垃圾食品；聊天、工具、新闻是中性。
【近7天每天】
$perDay
【各类别合计】${cats.isEmpty ? '没有数据' : cats}
【拦截】被拦下 $intercepts 次；识别到成人内容 $adult 次；本地大脑判断 ${brainLog.length} 次，其中拦下 $brainStops 次
【脑科学锁机规则】${firedText.isEmpty ? '这周没有触发' : firedText}${wrongN > 0 ? '；用户说「拦错了」$wrongN 次' : ''}
【屏幕使用时间】${screen.isEmpty ? '没有数据' : screen}
【目标情况】${_taskText(s)}
【练习】专注 ${w['focusCount']} 次共 ${w['focusMin']} 分钟（完整做完 ${w['focusDone']} 次）；见面 ${w['meetCount']} 次共 ${w['meetMin']} 分钟；留白 ${w['blankMin']} 分钟；阅读 ${w['readMin']} 分钟；主动联系别人 ${w['talkCount']} 次；冲动冲浪 ${w['urgeCount']} 次${(w['urgeCount'] ?? 0) > 0 ? '（冲动平均降了 ${((w['urgeDrop10'] ?? 0) / 10).toStringAsFixed(1)} 分）' : ''}
【习惯】近7天习惯完成率 ${w['habitRate']}%；每日小挑战完成 ${w['challengeDone']} 次；写了 ${w['reviewDays']} 天复盘${moods.isEmpty ? '' : '；最近的心情（1很差~5很好）：${moods.join('、')}'}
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
          advice: ['把最容易刷的 App 加进守护列表。', '每次被拦下时，选一个去处：留白一分钟或读十分钟。', '睡前一小时把手机放到床够不着的地方。'],
        ),
        '$e。已按规则生成报告。'
      );
    }
  }
}
