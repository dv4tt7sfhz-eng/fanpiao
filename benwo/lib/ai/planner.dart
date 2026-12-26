// AI 定计划：长期安排细到每一周，详细任务只排最近 3 天。AI 不可用时用内置模板。
import '../core/dates.dart';
import '../core/free.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'llm.dart';

const _system = '你是一个懂学习科学和脑科学的计划教练，帮用户把目标拆成每天能做的小任务。你只输出 JSON。';

const _rules = '''安排规则（来自学习科学和脑科学）：
1. 任务要具体、做没做完一看就知道，比如「背20个新单词并合上书自测一遍」，不要「学英语」这种空话。
2. 学新内容后安排主动回忆或自测；按间隔重复，在学过后的第1、3、7天左右复习。
3. 起步要小，第一周比后面轻松，之后循序渐进。
4. 任务只能放在「空着的时间」里（给了的话），整段都要放得下，避开固定安排、吃饭和睡觉时间；最难的任务放在精力最好的时段。
5. 每天总时长不超过用户给的分钟数，每段不超过50分钟。
6. 按「每周练几天」安排，其余日子 tasks 为空数组，作为休息日。
7. tip 用一句简单的话说明这样安排的脑科学原因，不超过30个字。
8. 全部用简单的中文，像对初学者说话。''';

const _weeks = 'weeks 是细到每一周的长期安排：从本周开始，一直写到截止日期（没定截止就写12周）；每周写清楚 focus（这周重点学什么）、target（能数出来的目标，比如背多少个单词、读几篇短文、练几分钟听力）、check（周末用什么小测试检验）；前后几周要循序渐进、互相衔接，每隔几周安排一个复习周；超过26周的部分按月写，when 写成「第7个月」。';

const _format = '''只输出一个 JSON 对象，不要任何别的文字。格式：
{"summary":"一句话说明整体计划","phases":[{"name":"阶段名","when":"第1-4周","focus":"这个阶段主要做什么"}],"weeks":[{"when":"第1周","focus":"这周重点","target":"能数出来的目标","check":"周末怎么检验"}],"ifthen":["如果……我就……"],"minVersion":"状态很差时的最低版本，5分钟内能做完","days":[{"date":"YYYY-MM-DD","tasks":[{"time":"HH:MM","min":20,"title":"任务名","how":"具体怎么做","tip":"脑科学原因"}]}]}''';

String _str(dynamic v, int n) {
  final s = v == null ? '' : '$v'.trim();
  return s.length > n ? s.substring(0, n) : s;
}

List<TaskItem> normTasks(dynamic a) {
  final out = <TaskItem>[];
  if (a is List) {
    for (final k in a.take(6)) {
      if (k is! Map) continue;
      var time = _str(k['time'], 5);
      final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
      time = m == null ? '--:--' : '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
      final min = (int.tryParse('${k['min']}') ?? 20).clamp(5, 240);
      out.add(TaskItem(
          time: time,
          min: min,
          title: _str(k['title'], 60).isEmpty ? '任务' : _str(k['title'], 60),
          how: _str(k['how'], 220),
          tip: _str(k['tip'], 60)));
    }
  }
  out.sort((x, y) => x.time.compareTo(y.time));
  return out;
}

List<DayPlan> normDays(dynamic a, String start, int n) {
  final list = a is List ? a.whereType<Map>().toList() : <Map>[];
  return List.generate(n, (i) {
    final d = addDays(start, i);
    final f = list.where((x) => '${x['date']}' == d).firstOrNull;
    return DayPlan(d, normTasks(f?['tasks']));
  });
}

/// AI 没写到的那一天用模板顶上（写了空数组的才是休息日）
List<DayPlan> _orTemplate(dynamic a, List<DayPlan> tpl) {
  final l = a is List ? a.whereType<Map>().toList() : <Map>[];
  return [
    for (final x in tpl)
      if (l.where((m) => '${m['date']}' == x.date && m['tasks'] is List).firstOrNull case final Map m) DayPlan(x.date, normTasks(m['tasks'])) else x
  ];
}

/// 把新排的放进去：只换计划排的。自己加的、每天固定的、已经打勾的都留着。only = 只动这几天
/// 时间撞上课、吃饭、睡觉的，挪到最近的空档（AI 有时不听话，模板也不知道你几点有课）
void _put(AppStore s, Goal g, List<DayPlan> fresh, {Iterable<String>? only, DateTime? now}) {
  for (final f in fresh) {
    if (only != null && !only.contains(f.date)) continue;
    final d = s.dayFor(g, f.date);
    d.tasks = [...d.tasks.where((k) => k.src != 'plan' || k.done), ...f.tasks]..sort((a, b) => a.time.compareTo(b.time));
    d.by = f.by;
    s.ease(g, f.date);
    fitDay(s.profile, d, now: now ?? DateTime.now());
  }
  if (only != null) return;
  // 重新排的时候，再往后的旧安排也不算了
  for (final d in g.plan!.days.where((d) => d.date.compareTo(fresh.last.date) > 0)) {
    d.tasks.removeWhere((k) => k.src == 'plan' && !k.done);
    d.by = '';
  }
  g.plan!.days.removeWhere((d) => d.by.isEmpty && d.tasks.isEmpty);
}

List<WeekPlan> normWeeks(dynamic a) => a is List
    ? a
        .whereType<Map>()
        .take(40)
        .map((x) => WeekPlan(when: _str(x['when'], 20), focus: _str(x['focus'], 120), target: _str(x['target'], 160), check: _str(x['check'], 120)))
        .where((w) => w.focus.isNotEmpty || w.target.isNotEmpty)
        .toList()
    : [];

List<Phase> normPhases(dynamic a) => a is List
    ? a.whereType<Map>().take(5).map((x) => Phase(name: _str(x['name'], 40), when: _str(x['when'], 30), focus: _str(x['focus'], 160))).toList()
    : [];

List<String> normList(dynamic a) => a is List ? a.take(4).map((x) => _str(x, 120)).where((s) => s.isNotEmpty).toList() : [];

// ---------- 内置模板（没有 AI 时用） ----------

List<WeekPlan> templateWeeks(Goal g) => List.generate(12, (i) {
      final focus = i < 4
          ? '打基础：固定时间学习，先把习惯养起来'
          : i < 8
              ? '加量：每天的新内容和自测难度慢慢增加'
              : '实战：用学到的东西做真实的小任务，查漏补缺';
      return WeekPlan(
          when: '第${i + 1}周',
          focus: focus,
          target: '练够${g.days}天，每天${g.minutes}分钟；这周学的新内容都至少自测两次',
          check: i % 4 == 3 ? '复习周：把前几周的内容整体自测一遍' : '周末合上书，把这周学的内容默写或说一遍');
    });

List<DayPlan> templateDays(AppStore s, Goal g, String start) {
  const base0 = {'早上': '07:30', '上午': '09:30', '下午': '15:00', '晚上': '19:30'};
  final base = base0[s.profile?.focus] ?? '19:30';
  final m = g.minutes, a = (m * .5).round(), b = (m * .3).round(), c = (m - a - b).clamp(5, 240);
  return List.generate(3, (i) {
    final d = addDays(start, i);
    if (weekIndex(d) >= g.days) return DayPlan(d, [], by: 'tpl');
    return DayPlan(d, [
      TaskItem(time: base, min: a, title: '学一小块新内容：${g.title}', how: '只学一小块，边学边用自己的话解释给自己听。', tip: '加工得越深，记得越牢'),
      TaskItem(time: addMin(base, a + 5), min: b, title: '合上书自测', how: '不看资料，写下或说出刚学的内容，再对照补漏。', tip: '主动回忆比重读有效得多'),
      TaskItem(
          time: addMin(base, a + b + 10),
          min: c,
          title: i == 0 ? '写下明天想弄懂的问题' : '复习前几天的内容',
          how: i == 0 ? '看看明天要学什么，写一个问题。' : '按学过后第1、3、7天的顺序复习。',
          tip: i == 0 ? '带着问题学更容易记住' : '间隔复习能对抗遗忘'),
    ], by: 'tpl');
  });
}

Plan templatePlan(AppStore s, Goal g, String t) => Plan(
      by: 'tpl',
      start: t,
      summary: '每天约${g.minutes}分钟：学新内容、合上书自测、按间隔复习。',
      phases: [
        Phase(name: '打基础', when: '第1-4周', focus: '每天少量学习，先养成固定时间学习的习惯。'),
        Phase(name: '加量', when: '第5-8周', focus: '逐步增加每天的内容和自测难度。'),
        Phase(name: '实战', when: '第9-12周', focus: '用学到的东西做真实任务，查漏补缺。'),
      ],
      weeks: templateWeeks(g),
      ifthen: ['如果${g.obs.isEmpty ? '不想开始' : g.obs}，我就先只做5分钟。', '如果某天没做完，我第二天照常继续，不补也不自责。'],
      minVersion: '只做5分钟：复习昨天学过的一小部分。',
      days: templateDays(s, g, t),
    );

// ---------- 提示词 ----------
// 复盘和换路页写的事（secret）是心里话，名字不进提示词，只说有几件

String _own(List<TaskItem> l) => l.isEmpty ? '' : '；另有 ${l.length} 件他自己写的小事，做完 ${l.where((x) => x.done).length} 件';

String _history(AppStore s, Goal g, String t) {
  final out = <String>[];
  for (var i = 7; i >= 1; i--) {
    final d = addDays(t, -i);
    final day = s.dayOf(g, d);
    if (day == null) continue;
    final k = day.tasks.where((x) => !x.secret).toList(), own = _own(day.tasks.where((x) => x.secret).toList());
    if (k.isEmpty) {
      out.add('$d：休息日$own');
      continue;
    }
    final done = k.where((x) => x.done).map((x) => x.title).join('、');
    final miss = k.where((x) => !x.done).map((x) => x.title).join('、');
    out.add('$d：完成 ${k.where((x) => x.done).length}/${k.length}；完成了：${done.isEmpty ? '无' : done}；跳过或没做：${miss.isEmpty ? '无' : miss}$own');
  }
  return out.isEmpty ? '还没有记录' : out.join('\n');
}

String _profileText(AppStore s) => s.profile?.describe() ?? '未填写';

class PlanResult {
  final String message;
  final bool usedAi;
  PlanResult(this.message, this.usedAi);
}

class Planner {
  static void _fitAll(AppStore s, Goal g, DateTime now) {
    for (final d in g.plan!.days) {
      fitDay(s.profile, d, now: now);
    }
  }

  /// 新目标：生成长期安排 + 最近3天任务
  static Future<PlanResult> create(AppStore s, Goal g, {DateTime? now}) async {
    final n = now ?? DateTime.now(), t = ymd(n);
    final user = '''今天是 $t（${weekdayCn(t)}）。
【用户作息】${_profileText(s)}
【这3天空着的时间】${freeText(s.profile, [for (var i = 0; i < 3; i++) addDays(t, i)], now: n)}
【目标】${g.describe()}
$_rules
phases 给3到4个阶段，覆盖到截止日期（没定就按3个月）。$_weeks ifthen 针对「最可能拦住我的事」写2到3条。
days 只安排这3天的详细任务：${datesText(t, 3)}，内容要对应第1周的目标。
$_format''';
    try {
      final j = await Llm.chatJson(s.llm, _system, user);
      g.plan = Plan(
        by: 'ai',
        start: t,
        summary: _str(j['summary'], 160),
        phases: normPhases(j['phases']),
        weeks: normWeeks(j['weeks']),
        ifthen: normList(j['ifthen']),
        minVersion: _str(j['minVersion'], 120),
        days: normDays(j['days'], t, 3),
      );
      if (g.plan!.weeks.isEmpty) g.plan!.weeks = templateWeeks(g);
      _fitAll(s, g, n);
      return PlanResult('计划做好了，今天的任务在「目标和计划」里。', true);
    } catch (e) {
      g.plan = templatePlan(s, g, t);
      _fitAll(s, g, n);
      return PlanResult('$e。已先用内置模板排好计划，填好 AI 设置后可以在「目标和计划」里重新排。', false);
    }
  }

  static bool _keeping = false;

  /// 自动续上：今天起 3 天缺哪天补哪天，每天固定的也补齐。打开、回到前台、常驻时每小时叫一次，不缺就什么都不做。
  /// 能用 AI 就问一次（一天最多一次，发出去的和手点「排接下来3天」一样），问不成当天先用模板顶着。
  /// 有变化返回 true（已经存好，也推给原生了）
  static Future<bool> keepUp(AppStore s, {DateTime? now}) async {
    final g = s.active, n = now ?? DateTime.now(), t = ymd(n);
    if (_keeping || g == null) return false;
    _keeping = true;
    try {
      g.plan ??= Plan(by: 'tpl', start: t);
      final own = s.fillDaily(g, n);
      if (s.gaps(g, t).isEmpty) {
        if (own) await s.save();
        return own;
      }
      if (s.rolledOn != t && (s.llm.ready || await Llm.localReady())) {
        // 先记下今天问过了：中途被关掉也不会再问一次；固定的事也先存好，不用等 AI
        s.rolledOn = t;
        await s.save();
        await rollNext(s, g, '', now: n, auto: true);
      } else {
        _put(s, g, templateDays(s, g, t), only: s.gaps(g, t), now: n);
        if (g.plan!.weeks.isEmpty) g.plan!.weeks = templateWeeks(g);
      }
      await s.save();
      return true;
    } finally {
      _keeping = false;
    }
  }

  /// 按完成情况排接下来3天（必要时修改每周安排）。auto：自动续上时用，只补缺的那几天，长期安排不动
  static Future<PlanResult> rollNext(AppStore s, Goal g, String extra, {DateTime? now, bool auto = false}) async {
    final n = now ?? DateTime.now(), t = ymd(n);
    final p = g.plan ??= templatePlan(s, g, t);
    final today = s.dayOf(g, t);
    final start = !auto && today != null && today.tasks.any((x) => x.done) ? addDays(t, 1) : t;
    final w = s.currentWeek(g, t);
    // 每周安排用完了（比如本地大脑只排了 4 周），就请 AI 从本周开始重新写
    final hasW = p.weeks.isNotEmpty && s.weekNo(g, t) <= p.weeks.length;
    final user = '''今天是 $t（${weekdayCn(t)}）。
【用户作息】${_profileText(s)}
【这3天空着的时间】${freeText(s.profile, [for (var i = 0; i < 3; i++) addDays(start, i)], now: n)}
【目标】${g.describe()}
【原来的整体计划】${p.summary.isEmpty ? '无' : p.summary}；阶段：${p.phases.map((x) => '${x.when} ${x.name}：${x.focus}').join('；')}
【本周的长期目标】${w == null ? '还没有' : '${w.focus}；目标：${w.target}；检验：${w.check}'}
【最近7天的完成情况】
${_history(s, g, t)}
【用户补充】${extra.isEmpty ? '无' : extra}
调整原则：完成率高就稍微加一点难度或数量；经常跳过的任务要变小、换时间或换方式；之前学过的内容要按间隔重复安排复习。
$_rules
days 只安排这3天的详细任务：${datesText(start, 3)}，内容要对应本周的长期目标。phases 和 ifthen 可以沿用原来的，也可以按情况修改。
${hasW ? 'weeks：只有进度明显落后或超前时，才返回从本周开始重新写的完整 weeks（第1项就是本周）；否则不要返回 weeks。' : '这个目标还没有每周的长期安排，请返回完整的 weeks，第1项就是本周。$_weeks'}
$_format''';
    try {
      final j = await Llm.chatJson(s.llm, _system, user);
      final days = _orTemplate(j['days'], templateDays(s, g, start));
      final ph = normPhases(j['phases']), it = normList(j['ifthen']), wk = normWeeks(j['weeks']);
      if (auto) {
        // 前面用模板顶着的那几天，还没动过的也换成 AI 排的；今天的不换，正照着做呢
        bool stub(DayPlan d) => d.by == 'tpl' && d.date.compareTo(t) > 0 && !d.tasks.any((k) => k.src == 'plan' && (k.done || k.skip || k.full > 0));
        _put(s, g, days, only: [...s.gaps(g, t), for (final d in p.days.where(stub)) d.date], now: n);
        if (!hasW) {
          p.weeks = wk.isEmpty ? templateWeeks(g) : wk;
          p.start = t;
        }
        if (p.phases.isEmpty) p.phases = ph;
        return PlanResult('接下来3天续上了。', true);
      }
      _put(s, g, days, now: n);
      if ('${j['summary'] ?? ''}'.isNotEmpty) p.summary = _str(j['summary'], 160);
      if (ph.isNotEmpty) p.phases = ph;
      if (it.isNotEmpty) p.ifthen = it;
      if ('${j['minVersion'] ?? ''}'.isNotEmpty) p.minVersion = _str(j['minVersion'], 120);
      if (wk.isNotEmpty) {
        p.weeks = wk;
        p.start = t;
      }
      p.by = 'ai';
      return PlanResult('已根据你的完成情况，排好了接下来3天。', true);
    } catch (e) {
      _put(s, g, templateDays(s, g, start), only: auto ? s.gaps(g, t) : null, now: n);
      if (p.weeks.isEmpty) p.weeks = templateWeeks(g);
      return PlanResult('$e。已用内置模板排了接下来3天。', false);
    }
  }

  /// 今天有变化：重排今天还没做的任务
  static Future<PlanResult> adjustToday(AppStore s, Goal g, String change, {DateTime? now}) async {
    final n = now ?? DateTime.now(), t = ymd(n);
    g.plan ??= templatePlan(s, g, t);
    final all = s.dayOf(g, t)?.tasks ?? <TaskItem>[], k = all.where((x) => !x.secret).toList(), own = _own(all.where((x) => x.secret).toList());
    String todo(bool Function(TaskItem) f) {
      final l = k.where((x) => !x.done && f(x)).map((x) => '${x.time} ${x.title}（${x.min}分钟）').join('；');
      return l.isEmpty ? '无' : l;
    }

    final user = '''用户今天的情况有变化，请重新安排今天剩下的任务。
现在是 $t ${hmOf(n)}。
【用户作息】${_profileText(s)}
【目标】${g.describe()}
【今天已完成】${k.where((x) => x.done).map((x) => x.title).join('、').isEmpty ? '无' : k.where((x) => x.done).map((x) => x.title).join('、')}
【今天原来还没做的任务】${todo((x) => x.src == 'plan')}
【他自己加的，留着不动，时间避开就行】${todo((x) => x.src != 'plan')}$own
【今天的变化】$change
要求：只安排现在之后、睡觉之前的时间；时间不够就保留最重要的、把任务缩小，别硬塞；每个任务写清楚怎么做，tip 用一句话说明脑科学原因。
只输出一个 JSON 对象，不要任何别的文字。格式：{"tasks":[{"time":"HH:MM","min":20,"title":"任务名","how":"具体怎么做","tip":"脑科学原因"}]}''';
    final j = await Llm.chatJson(s.llm, _system, user);
    // 他刚说了今天有多少时间，按他说的来，不再因为昨天心情低减半
    final d = s.dayFor(g, t)..by = 'plan';
    d.tasks = [...d.tasks.where((x) => x.done || x.src != 'plan'), ...normTasks(j['tasks'])]..sort((a, b) => a.time.compareTo(b.time));
    fitDay(s.profile, d, now: n, fixed: false);
    return PlanResult('今天剩下的任务已经调整好了。', true);
  }
}
