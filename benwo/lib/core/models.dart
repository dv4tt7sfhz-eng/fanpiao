// 数据结构：作息、目标、长期安排（每周）、最近3天的详细任务、AI 设置、守护设置。
import 'dart:math';

String _s(Map m, String k, [String d = '']) => m[k] == null ? d : m[k].toString();
int _i(Map m, String k, [int d = 0]) => m[k] is int ? m[k] as int : int.tryParse('${m[k]}') ?? d;
bool _b(Map m, String k, [bool d = false]) => m[k] is bool ? m[k] as bool : d;
List _l(Map m, String k) => m[k] is List ? m[k] as List : const [];

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random().nextInt(1 << 20).toRadixString(36)}';

class Profile {
  String wake, sleep, busy, focus, notes;
  Profile({this.wake = '07:00', this.sleep = '23:30', this.busy = '', this.focus = '晚上', this.notes = ''});
  Map<String, dynamic> toJson() => {'wake': wake, 'sleep': sleep, 'busy': busy, 'focus': focus, 'notes': notes};
  factory Profile.fromJson(Map m) => Profile(
      wake: _s(m, 'wake', '07:00'),
      sleep: _s(m, 'sleep', '23:30'),
      busy: _s(m, 'busy'),
      focus: _s(m, 'focus', '晚上'),
      notes: _s(m, 'notes'));
  String describe() => '起床 $wake，睡觉 $sleep；固定安排：${busy.isEmpty ? '未填' : busy}；精力最好的时段：$focus；其他：${notes.isEmpty ? '无' : notes}';
}

class TaskItem {
  String id, time, title, how, tip;

  /// 从哪来：plan 计划排的 / me 自己加的 / review 复盘写的 / road 换路页写的
  String src;

  /// 是「每天固定」里的哪一件（空的就不是）；接在哪件事后面（吃完晚饭）
  String from, cue;
  int min;

  /// 心情很低时减半之前是几分钟（0 = 没减过）
  int full;
  bool done, skip;
  int? doneAt;
  TaskItem(
      {String? id, this.time = '--:--', this.title = '任务', this.how = '', this.tip = '', this.min = 20, this.done = false, this.skip = false, this.doneAt, this.src = 'plan', this.from = '', this.cue = '', this.full = 0})
      : id = id ?? newId();

  /// 复盘和换路页里写的是心里话：名字不出这台设备，发给云端的只有件数
  bool get secret => src == 'road' || src == 'review';

  /// 几点做；没定时间的是空的
  String get at => time.startsWith('-') ? '' : time;
  Map<String, dynamic> toJson() => {
        'id': id, 'time': time, 'title': title, 'how': how, 'tip': tip, 'min': min, 'done': done, 'skip': skip, 'doneAt': doneAt,
        'src': src, 'from': from, 'cue': cue, 'full': full,
      };
  factory TaskItem.fromJson(Map m) => TaskItem(
      id: _s(m, 'id', newId()),
      time: _s(m, 'time', '--:--'),
      title: _s(m, 'title', '任务'),
      how: _s(m, 'how'),
      tip: _s(m, 'tip'),
      min: _i(m, 'min', 20),
      done: _b(m, 'done'),
      skip: _b(m, 'skip'),
      doneAt: m['doneAt'] is int ? m['doneAt'] as int : null,
      src: _s(m, 'src', 'plan'),
      from: _s(m, 'from'),
      cue: _s(m, 'cue'),
      full: _i(m, 'full'));
}

/// 每天固定的一件事。看和打勾用的还是按天的 TaskItem，这里只记「每天都要有它」
class Daily {
  String id, title, at, cue, src;

  /// 从哪天开始（今天那个点已经过了，就从明天）
  String since;
  int min;
  Daily({String? id, required this.title, this.at = '19:30', this.min = 10, this.cue = '', this.src = 'me', this.since = ''}) : id = id ?? newId();
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'at': at, 'min': min, 'cue': cue, 'src': src, 'since': since};
  factory Daily.fromJson(Map m) => Daily(
      id: _s(m, 'id', newId()), title: _s(m, 'title', '任务'), at: _s(m, 'at', '19:30'), min: _i(m, 'min', 10), cue: _s(m, 'cue'), src: _s(m, 'src', 'me'), since: _s(m, 'since'));
}

class DayPlan {
  String date;
  List<TaskItem> tasks;

  /// 计划排过这天没有：plan 排过（空的是休息日）/ tpl 用模板先顶着 / 空 = 还没排，只有自己加的事
  String by;
  DayPlan(this.date, this.tasks, {this.by = 'plan'});
  Map<String, dynamic> toJson() => {'date': date, 'by': by, 'tasks': tasks.map((t) => t.toJson()).toList()};
  factory DayPlan.fromJson(Map m) =>
      DayPlan(_s(m, 'date'), _l(m, 'tasks').whereType<Map>().map(TaskItem.fromJson).toList(), by: _s(m, 'by', 'plan'));
}

class WeekPlan {
  String when, focus, target, check;
  WeekPlan({this.when = '', this.focus = '', this.target = '', this.check = ''});
  Map<String, dynamic> toJson() => {'when': when, 'focus': focus, 'target': target, 'check': check};
  factory WeekPlan.fromJson(Map m) =>
      WeekPlan(when: _s(m, 'when'), focus: _s(m, 'focus'), target: _s(m, 'target'), check: _s(m, 'check'));
}

class Phase {
  String name, when, focus;
  Phase({this.name = '', this.when = '', this.focus = ''});
  Map<String, dynamic> toJson() => {'name': name, 'when': when, 'focus': focus};
  factory Phase.fromJson(Map m) => Phase(name: _s(m, 'name'), when: _s(m, 'when'), focus: _s(m, 'focus'));
}

class Plan {
  String by, start, summary, minVersion;
  List<Phase> phases;
  List<WeekPlan> weeks;
  List<String> ifthen;
  List<DayPlan> days;
  Plan({this.by = 'ai', required this.start, this.summary = '', this.minVersion = '', List<Phase>? phases, List<WeekPlan>? weeks, List<String>? ifthen, List<DayPlan>? days})
      : phases = phases ?? [],
        weeks = weeks ?? [],
        ifthen = ifthen ?? [],
        days = days ?? [];
  Map<String, dynamic> toJson() => {
        'by': by,
        'start': start,
        'summary': summary,
        'minVersion': minVersion,
        'phases': phases.map((e) => e.toJson()).toList(),
        'weeks': weeks.map((e) => e.toJson()).toList(),
        'ifthen': ifthen,
        'days': days.map((e) => e.toJson()).toList(),
      };
  factory Plan.fromJson(Map m) => Plan(
        by: _s(m, 'by', 'ai'),
        start: _s(m, 'start'),
        summary: _s(m, 'summary'),
        minVersion: _s(m, 'minVersion'),
        phases: _l(m, 'phases').whereType<Map>().map(Phase.fromJson).toList(),
        weeks: _l(m, 'weeks').whereType<Map>().map(WeekPlan.fromJson).toList(),
        ifthen: _l(m, 'ifthen').map((e) => '$e').toList(),
        days: _l(m, 'days').whereType<Map>().map(DayPlan.fromJson).toList(),
      );
}

class Goal {
  String id, title, target, deadline, level, why, obs;
  int days, minutes, created;
  Plan? plan;

  /// 每天固定的事。放在目标上，重新排计划时不会丢
  List<Daily> daily;
  Goal({String? id, required this.title, this.target = '', this.deadline = '', this.level = '', this.why = '', this.obs = '', this.days = 5, this.minutes = 30, int? created, this.plan, List<Daily>? daily})
      : id = id ?? newId(),
        created = created ?? DateTime.now().millisecondsSinceEpoch,
        daily = daily ?? [];
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'target': target,
        'deadline': deadline,
        'level': level,
        'why': why,
        'obs': obs,
        'days': days,
        'minutes': minutes,
        'created': created,
        'plan': plan?.toJson(),
        'daily': daily.map((e) => e.toJson()).toList(),
      };
  factory Goal.fromJson(Map m) => Goal(
        id: _s(m, 'id', newId()),
        title: _s(m, 'title', '目标'),
        target: _s(m, 'target'),
        deadline: _s(m, 'deadline'),
        level: _s(m, 'level'),
        why: _s(m, 'why'),
        obs: _s(m, 'obs'),
        days: _i(m, 'days', 5),
        minutes: _i(m, 'minutes', 30),
        created: _i(m, 'created', DateTime.now().millisecondsSinceEpoch),
        plan: m['plan'] is Map ? Plan.fromJson(m['plan'] as Map) : null,
        daily: _l(m, 'daily').whereType<Map>().map(Daily.fromJson).toList(),
      );
  String describe() =>
      '$title；具体想做到：${target.isEmpty ? '没填' : target}；截止日期：${deadline.isEmpty ? '没定' : deadline}；现在的水平：${level.isEmpty ? '没填' : level}；为什么想做：${why.isEmpty ? '没填' : why}；最可能拦住我的事：${obs.isEmpty ? '没填' : obs}；每周练 $days 天；每天最多 $minutes 分钟';
}

class LlmConfig {
  String provider, baseUrl, model, apiKey;
  LlmConfig({this.provider = 'deepseek', this.baseUrl = 'https://api.deepseek.com', this.model = 'deepseek-flash', this.apiKey = ''});
  static const presets = {
    'deepseek': ['DeepSeek', 'https://api.deepseek.com', 'deepseek-flash'],
    'qwen': ['通义千问', 'https://dashscope.aliyuncs.com/compatible-mode/v1', 'qwen-plus'],
    'local': ['本地大脑（离线）', '', ''],
    'custom': ['自定义', '', ''],
  };
  bool get local => provider == 'local';
  bool get ready => !local && apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;
  Map<String, dynamic> toJson() => {'provider': provider, 'baseUrl': baseUrl, 'model': model, 'apiKey': apiKey};
  factory LlmConfig.fromJson(Map m) => LlmConfig(
      provider: _s(m, 'provider', 'deepseek'),
      baseUrl: _s(m, 'baseUrl', 'https://api.deepseek.com'),
      model: _s(m, 'model', 'deepseek-flash'),
      apiKey: _s(m, 'apiKey'));
}

/// 守护（锁机）设置。mode：auto=按 AI 每小时分析自动调松紧，loose/normal/strict=固定。
/// nsfwImage：用截图识别色情画面；sensitivity：灵敏度 low/mid/high。
class GuardConfig {
  /// 除了按类别算的，另外也要算「刷的 App」的
  List<String> packages;

  /// 你说这些不是刷的 App
  List<String> skipApps;
  Map<String, String> labels;
  String mode, sensitivity;
  bool adultBlock, sample, nsfwImage;

  /// 每日额度：类别 → 每天最多几分钟（0 = 不限）
  Map<String, int> limits;

  /// 连续使用：刷 contPlay 分钟就休息 contRest 分钟（0 = 不限）
  int contPlay, contRest;

  /// 屏蔽页面：某个 App 里出现某个词，就退出那个页面 [{pkg, label, word}]
  List<Map<String, String>> pages;

  /// 脑科学锁机规则的开关和数字：{规则: {on: true, wait: 15, ...}}，没写的用默认值
  Map<String, Map<String, dynamic>> rules;

  /// 重点盯防：画面查得最勤的 App（内置的 + 你自己加的）
  bool watchBuiltIn;
  List<String> watch;

  /// 你最想改的毛病（选了以后相关规则自动收紧）
  List<String> problems;

  /// 让规则按这周的情况自动调松紧
  bool autoAdapt;

  /// 设置保护：去系统设置里关掉、卸载本我时先拦下
  bool protectGuard;

  /// 冷静期：改松的设置要等几小时才生效（0 = 马上生效）
  int coolHours;

  /// 通知攒着给：刷的 App 的通知，到这几个时间一起给
  bool batchOn;
  List<String> batchAt;
  static const batchTimes = ['12:30', '18:00', '21:00'];

  GuardConfig(
      {List<String>? packages,
      List<String>? skipApps,
      Map<String, String>? labels,
      this.mode = 'auto',
      this.adultBlock = true,
      this.sample = true,
      this.nsfwImage = true,
      this.sensitivity = 'mid',
      Map<String, int>? limits,
      this.contPlay = 0,
      this.contRest = 10,
      List<Map<String, String>>? pages,
      Map<String, Map<String, dynamic>>? rules,
      this.watchBuiltIn = true,
      List<String>? watch,
      List<String>? problems,
      this.autoAdapt = true,
      this.protectGuard = false,
      this.coolHours = 0,
      this.batchOn = false,
      List<String>? batchAt})
      : batchAt = batchAt ?? [...batchTimes],
        packages = packages ?? [],
        skipApps = skipApps ?? [],
        labels = labels ?? {},
        limits = limits ?? {},
        pages = pages ?? [],
        rules = rules ?? {},
        watch = watch ?? [],
        problems = problems ?? [];

  bool ruleOn(String id) => rules[id]?['on'] != false;
  Map<String, dynamic> ruleCfg(String id) => rules[id] ?? const {};
  void setRule(String id, String k, dynamic v) => (rules[id] ??= {})[k] = v;
  Map<String, dynamic> toJson() => {
        'packages': packages,
        'skipApps': skipApps,
        'labels': labels,
        'mode': mode,
        'adultBlock': adultBlock,
        'sample': sample,
        'nsfwImage': nsfwImage,
        'sensitivity': sensitivity,
        'limits': limits,
        'contPlay': contPlay,
        'contRest': contRest,
        'pages': pages,
        'rules': rules,
        'watchBuiltIn': watchBuiltIn,
        'watch': watch,
        'problems': problems,
        'autoAdapt': autoAdapt,
        'protectGuard': protectGuard,
        'coolHours': coolHours,
        'batch': {'on': batchOn, 'at': batchAt},
      };
  factory GuardConfig.fromJson(Map m) => GuardConfig(
      packages: _l(m, 'packages').map((e) => '$e').toList(),
      skipApps: _l(m, 'skipApps').map((e) => '$e').toList(),
      labels: m['labels'] is Map ? (m['labels'] as Map).map((k, v) => MapEntry('$k', '$v')) : {},
      mode: _s(m, 'mode', 'auto'),
      adultBlock: _b(m, 'adultBlock', true),
      sample: _b(m, 'sample', true),
      nsfwImage: _b(m, 'nsfwImage', true),
      sensitivity: _s(m, 'sensitivity', 'mid'),
      limits: m['limits'] is Map ? (m['limits'] as Map).map((k, v) => MapEntry('$k', v is int ? v : int.tryParse('$v') ?? 0)) : {},
      contPlay: _i(m, 'contPlay', 0),
      contRest: _i(m, 'contRest', 10),
      pages: _l(m, 'pages').whereType<Map>().map((e) => e.map((k, v) => MapEntry('$k', '$v'))).toList(),
      rules: m['rules'] is Map
          ? (m['rules'] as Map).map((k, v) => MapEntry('$k', v is Map ? v.map((a, b) => MapEntry('$a', b)) : <String, dynamic>{}))
          : {},
      watchBuiltIn: _b(m, 'watchBuiltIn', true),
      watch: _l(m, 'watch').map((e) => '$e').toList(),
      problems: _l(m, 'problems').map((e) => '$e').toList(),
      autoAdapt: _b(m, 'autoAdapt', true),
      protectGuard: _b(m, 'protectGuard', false),
      coolHours: _i(m, 'coolHours', 0),
      batchOn: m['batch'] is Map && (m['batch'] as Map)['on'] == true,
      batchAt: _times(m['batch']));

  /// 老数据没有这一项、或者时间写坏了，就用默认的三个
  static List<String> _times(dynamic b) {
    final hm = RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$');
    final at = b is Map && b['at'] is List ? (b['at'] as List).map((e) => '$e').where(hm.hasMatch).toList() : <String>[];
    return at.isEmpty ? [...batchTimes] : at;
  }
}

class WeeklyReport {
  int t, score;
  String title;
  List<String> good, bad, advice;
  WeeklyReport({required this.t, this.score = 0, this.title = '', List<String>? good, List<String>? bad, List<String>? advice})
      : good = good ?? [],
        bad = bad ?? [],
        advice = advice ?? [];
  Map<String, dynamic> toJson() => {'t': t, 'score': score, 'title': title, 'good': good, 'bad': bad, 'advice': advice};
  factory WeeklyReport.fromJson(Map m) => WeeklyReport(
      t: _i(m, 't'),
      score: _i(m, 'score'),
      title: _s(m, 'title'),
      good: _l(m, 'good').map((e) => '$e').toList(),
      bad: _l(m, 'bad').map((e) => '$e').toList(),
      advice: _l(m, 'advice').map((e) => '$e').toList());
}

class Note {
  int t;
  String kind, text;
  int minutes;
  Note({required this.t, required this.kind, this.text = '', this.minutes = 0});
  Map<String, dynamic> toJson() => {'t': t, 'kind': kind, 'text': text, 'minutes': minutes};
  factory Note.fromJson(Map m) => Note(t: _i(m, 't'), kind: _s(m, 'kind'), text: _s(m, 'text'), minutes: _i(m, 'minutes'));
}
