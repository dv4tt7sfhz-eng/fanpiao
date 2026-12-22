// AI 定计划：长期安排细到每一周，详细任务只排最近 3 天。AI 不可用时用内置模板。
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'llm.dart';

const _system = '你是一个懂学习科学和脑科学的计划教练，帮用户把目标拆成每天能做的小任务。你只输出 JSON。';

const _rules = '''安排规则（来自学习科学和脑科学）：
1. 任务要具体、做没做完一看就知道，比如「背20个新单词并合上书自测一遍」，不要「学英语」这种空话。
2. 学新内容后安排主动回忆或自测；按间隔重复，在学过后的第1、3、7天左右复习。
3. 起步要小，第一周比后面轻松，之后循序渐进。
4. 任务只能放在空闲时间，避开固定安排、吃饭和睡觉时间；最难的任务放在精力最好的时段。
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
    if (weekIndex(d) >= g.days) return DayPlan(d, []);
    return DayPlan(d, [
      TaskItem(time: base, min: a, title: '学一小块新内容：${g.title}', how: '只学一小块，边学边用自己的话解释给自己听。', tip: '加工得越深，记得越牢'),
      TaskItem(time: addMin(base, a + 5), min: b, title: '合上书自测', how: '不看资料，写下或说出刚学的内容，再对照补漏。', tip: '主动回忆比重读有效得多'),
      TaskItem(
          time: addMin(base, a + b + 10),
          min: c,
          title: i == 0 ? '写下明天想弄懂的问题' : '复习前几天的内容',
          how: i == 0 ? '看看明天要学什么，写一个问题。' : '按学过后第1、3、7天的顺序复习。',
          tip: i == 0 ? '带着问题学更容易记住' : '间隔复习能对抗遗忘'),
    ]);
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

String _history(AppStore s, Goal g, String t) {
  final out = <String>[];
  for (var i = 7; i >= 1; i--) {
    final d = addDays(t, -i);
    final day = s.dayOf(g, d);
    if (day == null) continue;
    final k = day.tasks;
    if (k.isEmpty) {
      out.add('$d：休息日');
      continue;
    }
    final done = k.where((x) => x.done).map((x) => x.title).join('、');
    final miss = k.where((x) => !x.done).map((x) => x.title).join('、');
    out.add('$d：完成 ${k.where((x) => x.done).length}/${k.length}；完成了：${done.isEmpty ? '无' : done}；跳过或没做：${miss.isEmpty ? '无' : miss}');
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
  /// 新目标：生成长期安排 + 最近3天任务
  static Future<PlanResult> create(AppStore s, Goal g) async {
    final t = todayStr();
    final user = '''今天是 $t（${weekdayCn(t)}）。
【用户作息】${_profileText(s)}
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
      return PlanResult('计划做好了，今天的任务在「目标和计划」里。', true);
    } catch (e) {
      g.plan = templatePlan(s, g, t);
      return PlanResult('$e。已先用内置模板排好计划，填好 AI 设置后可以在「目标和计划」里重新排。', false);
    }
  }

  /// 按完成情况排接下来3天（必要时修改每周安排）
  static Future<PlanResult> rollNext(AppStore s, Goal g, String extra) async {
    final t = todayStr();
    final p = g.plan ??= templatePlan(s, g, t);
    final today = s.dayOf(g, t);
    final start = today != null && today.tasks.any((x) => x.done) ? addDays(t, 1) : t;
    final w = s.currentWeek(g, t);
    // 每周安排用完了（比如本地大脑只排了 4 周），就请 AI 从本周开始重新写
    final hasW = p.weeks.isNotEmpty && s.weekNo(g, t) <= p.weeks.length;
    final user = '''今天是 $t（${weekdayCn(t)}）。
【用户作息】${_profileText(s)}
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
      p.days = [...p.days.where((d) => d.date.compareTo(start) < 0), ...normDays(j['days'], start, 3)];
      if ('${j['summary'] ?? ''}'.isNotEmpty) p.summary = _str(j['summary'], 160);
      final ph = normPhases(j['phases']), it = normList(j['ifthen']), wk = normWeeks(j['weeks']);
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
      p.days = [...p.days.where((d) => d.date.compareTo(start) < 0), ...templateDays(s, g, start)];
      if (p.weeks.isEmpty) p.weeks = templateWeeks(g);
      return PlanResult('$e。已用内置模板排了接下来3天。', false);
    }
  }

  /// 今天有变化：重排今天还没做的任务
  static Future<PlanResult> adjustToday(AppStore s, Goal g, String change) async {
    final t = todayStr();
    final p = g.plan ??= templatePlan(s, g, t);
    var day = s.dayOf(g, t);
    final k = day?.tasks ?? [];
    final user = '''用户今天的情况有变化，请重新安排今天剩下的任务。
现在是 $t ${nowHm()}。
【用户作息】${_profileText(s)}
【目标】${g.describe()}
【今天已完成】${k.where((x) => x.done).map((x) => x.title).join('、').isEmpty ? '无' : k.where((x) => x.done).map((x) => x.title).join('、')}
【今天原来还没做的任务】${k.where((x) => !x.done).map((x) => '${x.time} ${x.title}（${x.min}分钟）').join('；').isEmpty ? '无' : k.where((x) => !x.done).map((x) => '${x.time} ${x.title}（${x.min}分钟）').join('；')}
【今天的变化】$change
要求：只安排现在之后、睡觉之前的时间；时间不够就保留最重要的、把任务缩小，别硬塞；每个任务写清楚怎么做，tip 用一句话说明脑科学原因。
只输出一个 JSON 对象，不要任何别的文字。格式：{"tasks":[{"time":"HH:MM","min":20,"title":"任务名","how":"具体怎么做","tip":"脑科学原因"}]}''';
    final j = await Llm.chatJson(s.llm, _system, user);
    if (day == null) {
      day = DayPlan(t, []);
      p.days.add(day);
      p.days.sort((a, b) => a.date.compareTo(b.date));
    }
    day.tasks = [...day.tasks.where((x) => x.done), ...normTasks(j['tasks'])]..sort((a, b) => a.time.compareTo(b.time));
    return PlanResult('今天剩下的任务已经调整好了。', true);
  }
}
