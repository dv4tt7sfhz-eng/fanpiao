// 界面冒烟测试：在电脑上假装是一台安卓手机（360×780），把每个页面都打开一遍，点几个关键按钮，
// 确认不会报错、不会出现文字挤出屏幕（overflow）。原生部分用假数据代替。
import 'dart:convert';
import 'dart:io';

import 'package:benwo/ai/talk.dart' show addSmall, todoToday;
import 'package:benwo/core/advise.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/apps_picker.dart';
import 'package:benwo/ui/bigfive_page.dart';
import 'package:benwo/ui/brain_page.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/doing.dart';
import 'package:benwo/ui/goal_form.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/home.dart';
import 'package:benwo/ui/orb.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/mine.dart';
import 'package:benwo/ui/now.dart';
import 'package:benwo/ui/road_page.dart';
import 'package:benwo/ui/scroll_apps.dart';
import 'package:benwo/ui/settings.dart';
import 'package:benwo/ui/setup.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/people.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/selftest.dart';
import 'package:benwo/ui/tabs.dart';
import 'package:benwo/ui/urge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ch = MethodChannel('benwo/guard');

String _hour(int daysAgo, int h) {
  final d = DateTime.now().subtract(Duration(days: daysAgo));
  return '${d.year}${pad2(d.month)}${pad2(d.day)}${pad2(h)}';
}

/// 假原生：三条路现在的样子。测试里直接改它
Map<String, dynamic> fakeRoadData = roadsFixture();
/// 界面发过来的 roadsDo 操作，和要回给它的话
final ops = <Map>[];
String roadsReply = '';
String? fakeRoute;

/// 通知使用权给了没有；界面让原生打开过哪些系统页、推过哪些设置
bool fakeListener = false, fakeAccess = true;
final opened = <String>[];
final configs = <Map>[];

/// kind：normal 正常 / observe 观察期 / swap 该换了 / paused 先停了 / empty 原生没有数据
Map<String, dynamic> roadsFixture([String kind = 'normal', Map<String, dynamic>? calm]) {
  if (kind == 'empty') return {};
  final now = DateTime.now().millisecondsSinceEpoch;
  final observe = kind == 'observe';
  Map<String, dynamic> road(String id, String name, String habit, String todo, int stage, List<String> last) => {
        'id': id, 'name': name, 'habit': habit, 'habitName': todo, 'do': todo, 'amount': 1, 'unit': '分钟',
        'stage': observe ? 0 : stage,
        'stageName': kind == 'paused' ? '先停一停' : const ['观察', '建立', '巩固', '守住'][observe ? 0 : stage],
        'paused': kind == 'paused', 'swap': kind == 'swap',
        'next': observe ? '再看 2 天，它才会出现。' : '最近 10 次里有 7 次走新路（现在 4 次），还要满 3 天，门会紧一点。',
        'worthLine': observe ? '' : '上 5 次进去，4 次你说不值。',
        'worth': {'n': 5, 'bad': 4, 'fine': 0},
        'week': {'self': 1, 'new': 3, 'left': 1, 'old': 2, 'seen': 0},
        'weekBefore': {'self': 0, 'new': 1, 'left': 0, 'old': 4, 'seen': 0},
        'last': observe ? <String>[] : last,
        'hits': [
          {'t': now - 3600000, 'r': observe ? 'seen' : 'new', 'p': 'com.ss.android.ugc.aweme', 'w': observe ? -1 : 2, 'f': observe ? -1 : 2, 'label': '抖音'},
          {'t': now - 7200000, 'r': observe ? 'seen' : 'old', 'p': 'com.ss.android.ugc.aweme', 'w': -1, 'f': -1, 'label': '抖音'},
        ],
      };
  return {
    'day': observe ? 2 : 12,
    'line': observe ? '头 3 天只看不拦，先认识你。' : '现在挺平稳，想做什么就去做。',
    'notice': '',
    'roads': [
      road('tired', '累', 'rain', '听 1 分钟雨声', 1, ['old', 'new', 'new', 'left', 'self', 'new', 'self', 'old', 'new', 'self']),
      road('bored', '无聊', 'read', '读 2 页', 2, ['old', 'old', 'new', 'self']),
      road('avoid', '躲事', 'start', '只写 2 分钟', 1, ['left', 'new']),
    ],
    'habits': {
      'tired': [
        {'k': 'rain', 'name': '听雨声', 'tiny': '听 1 分钟雨声', 'kind': 'sound'},
        {'k': 'eyes', 'name': '闭眼休息', 'tiny': '闭眼 1 分钟', 'kind': 'timer'},
        {'k': 'stretch', 'name': '拉伸', 'tiny': '拉伸 1 分钟', 'kind': 'timer'},
      ],
      'bored': [
        {'k': 'read', 'name': '读书', 'tiny': '读 1 页', 'kind': 'read'},
        {'k': 'photo', 'name': '出去拍照片', 'tiny': '去拍 1 张照片', 'kind': 'camera'},
        {'k': 'app', 'name': '打开学习 App', 'tiny': '学 2 分钟', 'kind': 'app'},
      ],
      'avoid': [
        {'k': 'start', 'name': '只写开头', 'tiny': '只写 2 分钟', 'kind': 'timer'},
        {'k': 'step', 'name': '写下第一步', 'tiny': '写下第一步', 'kind': 'step'},
        {'k': 'desk', 'name': '收拾桌面', 'tiny': '收拾桌面 2 分钟', 'kind': 'timer'},
      ],
    },
    'studyApp': '',
    'calm': calm,
    'softToday': false,
    'softLeft': 2,
    'selfWeek': 3,
    'steps': 9,
    'stepsBefore': 14,
    'guesses': 20,
    'wrongs': 2,
    'rhythm': [
      for (var i = 0; i < 12; i++)
        observe ? [0, 0, 0] : [if (i == 11) 9 else (i == 0 ? 3 : 0), if (i == 7) 4 else (i == 6 ? 2 : 0), if (i == 10) 5 else (i == 4 ? 1 : 0)]
    ],
  };
}

Object? fakeNative(MethodCall c) {
  final now = DateTime.now().millisecondsSinceEpoch;
  switch (c.method) {
    case 'roads':
      return jsonEncode(fakeRoadData);
    case 'roadsDo':
      ops.add(jsonDecode(c.arguments as String) as Map);
      return roadsReply;
    case 'usagePeaks':
      return jsonEncode({'granted': true, 'peaks': [{'h': 22, 'min': 41}, {'h': 13, 'min': 26}, {'h': 0, 'min': 18}]});
    case 'takeRoute':
      final r = fakeRoute;
      fakeRoute = null;
      return r;
    case 'open':
      opened.add('${c.arguments}');
      return true;
    case 'setConfig':
      configs.add(jsonDecode(c.arguments as String) as Map);
      return true;
    case 'batch':
      return jsonEncode({'today': 3, 'next': '18:00'});
    case 'status':
      return {
        'listener': fakeListener,
        'platform': 'android', 'sdk': 34, 'accessibility': fakeAccess, 'running': true, 'overlay': true, 'battery': false,
        'usage': true, 'notify': false, 'screenshot': true, 'brand': 'Xiaomi', 'model': 'Redmi K80', 'shielded': false,
        'scan': {'risk': 3, 'ms': 2000, 'n1h': 42, 'alert': false, 'pkg': 'com.ss.android.ugc.aweme', 'low': false},
      };
    case 'selfTest':
      return jsonEncode({
        'device': 'Xiaomi Redmi K80，安卓 15（SDK 35），运行内存约 12GB',
        'app': '2.4.0',
        'brandTip': '小米 / 红米：设置 → 应用设置 → 应用管理 → 本我 → 省电策略选「无限制」',
        'items': [
          {'id': 'accessibility', 'name': '无障碍服务「本我守护」', 'ok': true, 'detail': '在运行', 'fix': 'accessibility'},
          {'id': 'battery', 'name': '省电不限制', 'ok': false, 'detail': '可能会被手机在后台杀掉', 'fix': 'battery'},
          {'id': 'brain', 'name': '本地大脑', 'ok': null, 'detail': '没打开'},
        ],
      });
    case 'apps':
      return jsonEncode([
        {'pkg': 'com.ss.android.ugc.aweme', 'label': '抖音', 'cat': 'shortvideo'},
        {'pkg': 'com.tencent.mm', 'label': '微信', 'cat': 'chat'},
        {'pkg': 'com.youdao.dict', 'label': '有道词典', 'cat': 'study'},
        {'pkg': 'com.eg.android.AlipayGphone', 'label': '支付宝', 'cat': 'tool'},
      ]);
    case 'data':
      return jsonEncode({
        'usage': {
          _hour(0, 9): {'study': 1200, 'shortvideo': 1800},
          _hour(1, 21): {'shortvideo': 2400, 'chat': 600, 'reading': 900},
        },
        'apps': {},
        'events': [
          {'t': now - 60000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'road', 'road': 'tired', 'reason': '用了很久'},
          {'t': now - 30000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'pass', 'level': 3, 'reason': '老师发了讲解视频', 'minutes': 10},
          {'t': now - 20000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'limit', 'reason': '短视频今天用了 60 分钟'},
          {'t': now - 10000, 'kind': 'lockEnd', 'title': '背单词', 'reason': '有急事'},
          {'t': now - 5000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'rule', 'rule': 'night', 'act': 'reason', 'reason': '已经过了你定的睡觉时间 23:30。'},
        ],
        'analyses': [
          {'t': now - 3600000, 'summary': '这一小时刷了 30 分钟短视频', 'risk': 70, 'good': 5, 'junk': 30, 'advice': '先做 5 分钟任务'},
        ],
        'brainLog': [
          {'t': now - 90000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'doing': '在抖音刷搞笑短视频', 'cat': 'shortvideo', 'action': 'wait', 'say': '先把背单词做了吧', 'ms': 2300},
          {'t': now - 60000, 'p': 'com.youdao.dict', 'label': '有道词典', 'doing': '在有道词典查单词', 'cat': 'study', 'action': 'none', 'say': '', 'ms': 1800},
        ],
        'endedLocks': {},
      });
    case 'brainStatus':
      return jsonEncode({
        'ram': 12, 'recommended': 'e4b', 'dir': '/storage/emulated/0/Android/data/com.benwo.benwo/files/models',
        'models': [
          {'id': 'e4b', 'name': 'Gemma 4 E4B（最强）', 'desc': '谷歌 2026 年的手机端模型，能看截图，判断最准。', 'size': 3659530240, 'downloaded': true},
          {'id': 'e2b', 'name': 'Gemma 4 E2B（更快）', 'desc': '速度大约快 3 倍。', 'size': 2588147712, 'downloading': true, 'bytes': 1200000000, 'total': 2588147712, 'paused': '等待连上 Wi-Fi'},
        ],
        'sources': {'ms': '魔搭社区（国内，推荐）', 'hfm': 'HF 镜像站（国内）', 'hf': 'Hugging Face（要能上外网）'},
        'enabled': true, 'model': 'e4b', 'ready': true, 'loaded': true, 'loading': false, 'busy': false, 'backend': 'GPU', 'lastMs': 2100,
        'lastError': '', 'gpuBroken': false, 'broken': '',
      });
    case 'usageDaily':
      return jsonEncode({
        'granted': true,
        'days': List.generate(7, (i) {
          final d = addDays(todayStr(), i - 6);
          return {
            'date': d, 'total': 180 + i * 10, 'pickups': 60 + i,
            'top': [
              {'pkg': 'com.ss.android.ugc.aweme', 'label': '抖音极速版超长名字', 'min': 90, 'cat': 'shortvideo'},
              {'pkg': 'com.tencent.mm', 'label': '微信', 'min': 50, 'cat': 'chat'},
            ],
          };
        }),
      });
    case 'brainTest':
      return jsonEncode({'loadMs': 8000, 'backend': 'GPU', 'decision': {'doing': '在抖音刷搞笑视频', 'action': 'wait', 'say': '先把背单词做了', 'ms': 2100}});
    case 'modelDownload':
      return '开始下载';
    default:
      return null;
  }
}

AppStore makeStore() {
  final s = AppStore()
    ..loaded = true
    ..roadsReady = true;
  final t = todayStr();
  s.profile = Profile(wake: '07:00', sleep: '23:30', busy: '工作日上课', focus: '晚上');
  final g = Goal(title: '学英语', target: '四级考到 500 分', deadline: addDays(t, 120), level: '零基础', why: '想看懂专业资料', obs: '一回宿舍就想刷短视频');
  g.plan = Plan(
    start: addDays(t, -10),
    summary: '先打词汇基础，再练听力和阅读。',
    minVersion: '只背 5 个单词',
    phases: [Phase(name: '打基础', when: '第1~4周', focus: '词汇和语法')],
    weeks: List.generate(12, (i) => WeekPlan(when: '第${i + 1}周', focus: '背单词', target: '背完 ${300 * (i + 1)} 个单词', check: '自测')),
    ifthen: ['如果回宿舍想刷视频，我就先背 10 个单词。'],
    days: [
      for (var i = -3; i <= 2; i++)
        DayPlan(addDays(t, i), [
          TaskItem(time: '07:30', title: '背 30 个四级单词', how: '用百词斩，先看例句', tip: '早上记忆力好', min: 25, done: i < 0),
          TaskItem(time: '21:00', title: '听力 20 分钟，听一篇很长很长的新闻再跟读三遍以上', how: '逐句跟读', tip: '跟读能加强听说连接', min: 20),
        ]),
    ],
  );
  s.goals = [g];
  s.habits = [
    Habit(name: '背单词', cue: '在吃完早饭后', tiny: '背 1 个', time: '07:30', created: DateTime.now().subtract(const Duration(days: 20)).millisecondsSinceEpoch)
      ..done.addAll([addDays(t, -1), addDays(t, -2), addDays(t, -4)]),
    Habit(name: '读书', cue: '在洗完澡后', tiny: '读 1 页'),
  ];
  s.people = [Person(name: '妈妈', phone: '13800000000', note: '家人'), Person(name: '王同学', note: '室友')];
  s.schedules = [LockSchedule(name: '睡觉', start: '23:00', end: '07:00')];
  s.bigFive = [BigFiveResult(t: DateTime.now().subtract(const Duration(days: 70)).millisecondsSinceEpoch, scores: {'O': 62, 'C': 30, 'E': 25, 'A': 70, 'S': 45})];
  s.focusLogs = [FocusLog(t: DateTime.now().subtract(const Duration(hours: 3)).millisecondsSinceEpoch, minutes: 25, planned: 25, title: '背单词')];
  s.reviews = [DayReview(date: addDays(t, -1), did: '背完了单词', stuck: '晚上刷手机', next: '7:30 背单词', mood: 4)];
  s.notes = [Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'blank', minutes: 3), Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'read', minutes: 20, text: '读了一章')];
  s.brain = BrainSettings(enabled: true, model: 'e4b');
  s.guard = GuardConfig(problems: ['scroll'], packages: ['com.ss.android.ugc.aweme'], labels: {'com.ss.android.ugc.aweme': '抖音'}, limits: {'shortvideo': 60}, contPlay: 20, pages: [
    {'pkg': 'com.tencent.mm', 'label': '微信', 'word': '视频号'}
  ]);
  return s;
}

Future<void> settle(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> show(WidgetTester tester, Widget w, {double scale = 1}) async {
  await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: buildTheme(Brightness.light),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: w));
  await settle(tester);
  expect(tester.takeException(), isNull);
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

/// 假数据里今天拦下几次（两条记录各往前一两个小时，半夜跑可能算到昨天）
int _caughtToday() => [for (final r in fakeRoadData['roads'] as List) ...(r['hits'] as List)].where((h) => const {'new', 'left', 'old'}.contains(h['r']) && ymd(DateTime.fromMillisecondsSinceEpoch(h['t'] as int)) == todayStr()).length;

/// 换到「拦截」那一页，三条路都写着这句话
Future<void> eachRoad(WidgetTester tester, String text) async {
  tester.state<OrbPageState>(find.byType(OrbPage)).turnTo(2);
  await settle(tester);
  expect(find.textContaining(text), findsNWidgets(3));
}

/// 滚到能看见，再点
Future<void> tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f.first);
  await settle(tester, 4);
  expect(tester.takeException(), isNull);
}

Widget app(AppStore s) => ListenableBuilder(listenable: s, builder: (_, _) => HomeShell(store: s));

Future<void> scrollAll(WidgetTester tester) async {
  final lists = find.byType(Scrollable);
  if (lists.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    await tester.drag(lists.first, const Offset(0, -500), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() {
    // 直接读文件：测试里用 rootBundle 读资源，跨测试会卡住
    RuleBook.use(File('assets/rulebook.json').readAsStringSync());
    Tips.use(File('assets/tips.json').readAsStringSync());
    DoTips.use(File('assets/tips.json').readAsStringSync(), File('assets/road_tips.json').readAsStringSync());
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    fakeRoadData = roadsFixture();
    ops.clear();
    roadsReply = '';
    fakeRoute = null;
    fakeListener = false;
    fakeAccess = true;
    opened.clear();
    configs.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  testWidgets('手机尺寸下每个页面都能打开、滚到底', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    final pages = <String, Widget>{
      '主框架': HomeShell(store: s),
      '首页': Scaffold(body: OrbPage(store: s)),
      '守护': WatchPage(store: s),
      '自己': Scaffold(body: MinePage(store: s)),
      '计划': PlanTab(store: s, onTalk: () {}),
      '记录': RecordPage(store: s),
      '读一页': const ReadPage(),
      '做一件小事': RunPage.of('eyes'),
      '听雨': RunPage.of('rain'),
      '只写两分钟': WritePage(store: s),
      '写下第一步': WritePage(store: s, step: true),
      '好点了吗': const AskPage(road: 'tired'),
      '第一次设置': SetupPage(store: s),
      '累这条路': RoadPage(store: s, road: 'tired'),
      '无聊这条路': RoadPage(store: s, road: 'bored'),
      '躲事这条路': RoadPage(store: s, road: 'avoid'),
      '刷的App': ScrollAppsPage(store: s),
      '目标和计划': PlanPage(store: s),
      '守护和权限': GuardPage(store: s),
      '大五和小挑战': GrowthPage(store: s),
      '每周报告': ReportPage(store: s),
      '备份': BackupPage(store: s),
      '隐私': const PrivacyPage(),
      '云端AI': AiSettingsPage(store: s),
      '本地大脑': BrainPage(store: s),
      '习惯': HabitsPage(store: s),
      '新习惯': HabitEditPage(store: s),
      '专注': FocusPage(store: s, task: s.goals.first.plan!.days.last.tasks.first),
      '见面': MeetPage(store: s, who: '王同学'),
      '定时锁机': SchedulesPage(store: s),
      '改定时锁机': ScheduleEditPage(store: s, item: s.schedules.first),
      '选App': const AppsPickerPage(title: '选择', selected: ['com.tencent.mm']),
      '大五人格结果': BigFiveResultPage(store: s),
      '找人聊天': PeoplePage(store: s),
      '每天复盘': DayReviewPage(store: s),
      '目标复盘': GoalReviewPage(store: s, goal: s.goals.first),
      '脑科学': const LibraryPage(),
      '新目标': GoalFormPage(store: s),
      '作息': GoalFormPage(store: s, profileOnly: true),
      '留白': PracticePage(store: s, mode: 'blank'),
      '冲动冲浪': UrgePage(store: s),
      '守护体检': const SelfTestPage(),
      '阅读': PracticePage(store: s, mode: 'read'),
    };
    for (final e in pages.entries) {
      debugPrint('打开：${e.key}');
      await show(tester, e.value);
      await scrollAll(tester);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('第一次打开（什么数据都没有）：五步设置完进首页，不用写目标', (tester) async {
    phone(tester);
    final s = AppStore();
    await s.load();
    fakeRoadData = roadsFixture('observe');
    await show(tester, app(s));
    expect(find.text('手伸过去的那一秒'), findsOneWidget);
    await tap(tester, find.text('开始'));
    expect(find.text('你几点睡，几点起？'), findsOneWidget);
    expect(find.text('23:00'), findsOneWidget);
    expect(find.text('06:30'), findsOneWidget);
    // 返回键回上一步
    await tap(tester, find.byTooltip('返回'));
    expect(find.text('手伸过去的那一秒'), findsOneWidget);
    await tap(tester, find.text('开始'));
    await tap(tester, find.text('下一步'));
    expect((s.profile!.sleep, s.profile!.wake), ('23:00', '06:30'));
    expect(find.text('打开这几个开关'), findsOneWidget);
    await tap(tester, find.text('下一步'));
    expect(find.text('22 点左右，平均 41 分钟'), findsOneWidget);
    await tap(tester, find.text('下一步'));
    expect(find.text('你要的是休息。'), findsOneWidget);
    await tap(tester, find.widgetWithText(Pick, '闭眼休息'));
    // 打开学习 App：选一个
    await tap(tester, find.widgetWithText(Pick, '打开学习 App'));
    await tap(tester, find.text('有道词典'));
    await tap(tester, find.textContaining('好了（'));
    expect(ops.where((o) => o['op'] == 'app').single['pkg'], 'com.youdao.dict');
    expect(find.widgetWithText(Pick, '打开有道词典'), findsOneWidget);
    await tap(tester, find.text('就这样'));
    expect(s.roadsReady, true);
    expect({for (final o in ops.where((o) => o['op'] == 'habit')) o['road']: o['k']}, {'tired': 'eyes', 'bored': 'app', 'avoid': 'start'});
    expect(find.byType(OrbPage), findsOneWidget);
    expect(s.goals, isEmpty);
    await eachRoad(tester, '只看不拦');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('从旧版本升级：旧数据都在，设置只走一次', (tester) async {
    phone(tester);
    final old = makeStore()..roadsReady = false;
    final raw = jsonDecode(old.exportBackup()) as Map;
    final data = (raw['data'] as Map)
      ..remove('roadsReady')
      ..['adaptDay'] = '2026-01-01'
      ..['adaptLog'] = [{'date': '2026-01-01', 'rule': 'scroll'}];
    (data['guard'] as Map).remove('skipApps');
    SharedPreferences.setMockInitialValues({'benwo.data.v1': jsonEncode(data)});
    final s = AppStore();
    await s.load();
    await show(tester, app(s));
    expect(find.byType(SetupPage), findsOneWidget);
    await tap(tester, find.text('开始'));
    // 原来填过的作息还在
    expect(find.text('23:30'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.text('下一步'));
    }
    await tap(tester, find.text('就这样'));
    expect(find.byType(OrbPage), findsOneWidget);
    final back = AppStore();
    await back.load();
    expect(back.roadsReady, true);
    expect(back.goals.single.title, '学英语');
    expect(back.goals.single.plan!.days.length, 6);
    expect(back.habits.length, 2);
    expect(back.schedules.length, 1);
    expect(back.guard.limits['shortvideo'], 60);
    expect(back.guard.skipApps, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('360 宽、字放大 1.3 倍：各种状态的首页、守护、路、计划、记录、自己、设置都放得下', (tester) async {
    phone(tester);
    final s = makeStore();
    final at = DateTime.now().add(const Duration(hours: 3)).millisecondsSinceEpoch;
    final states = {
      'normal': roadsFixture(),
      'observe': roadsFixture('observe'),
      'swap': roadsFixture('swap'),
      'paused': roadsFixture('paused'),
      'planned': roadsFixture('normal', {'start': at, 'end': at + 3600000, 'on': false}),
      'running': roadsFixture('normal', {'start': at - 4 * 3600000, 'end': at, 'on': true}),
      'notice': roadsFixture()..['notice'] = '「累」这条路走得稳了，从今天起门紧一点。' * 2,
      'empty': roadsFixture('empty'),
    };
    for (final e in states.entries) {
      debugPrint('状态：${e.key}');
      fakeRoadData = e.value;
      for (final w in <Widget>[
        Scaffold(body: OrbPage(store: s)),
        WatchPage(store: s),
        RoadPage(store: s, road: 'bored'),
        Scaffold(body: MinePage(store: s)),
        PlanTab(store: s, onTalk: () {}),
        RecordPage(store: s),
      ]) {
        await show(tester, w, scale: 1.3);
        await scrollAll(tester);
      }
      // 首页的每个分页也翻一遍
      await show(tester, Scaffold(body: OrbPage(store: s)), scale: 1.3);
      for (var i = 1; i < orbTabs.length; i++) {
        tester.state<OrbPageState>(find.byType(OrbPage)).turnTo(i);
        await settle(tester, 2);
        expect(tester.takeException(), isNull, reason: orbTabs[i]);
      }
    }
    fakeRoadData = roadsFixture();
    for (final w in <Widget>[const ReadPage(), RunPage.of('rain'), RunPage.of('stretch'), WritePage(store: s), WritePage(store: s, step: true), const AskPage(road: 'bored')]) {
      await show(tester, w, scale: 1.3);
      await scrollAll(tester);
    }
    await show(tester, SetupPage(store: s), scale: 1.3);
    for (var i = 0; i < 4; i++) {
      await scrollAll(tester);
      await tap(tester, find.text(i == 0 ? '开始' : '下一步'));
    }
    await scrollAll(tester);
    expect(find.text('就这样'), findsOneWidget);
    await show(tester, HomeShell(store: s), scale: 1.3);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('首页和「守护」：换一个、知道了、取消安心刷、放轻、守护没开', (tester) async {
    phone(tester);
    final s = makeStore()..session = null;
    final at = DateTime.now().add(const Duration(hours: 3)).millisecondsSinceEpoch;
    fakeRoadData = roadsFixture('swap', {'start': at, 'end': at + 3600000, 'on': false})..['notice'] = '门紧了一点。';
    await show(tester, Scaffold(body: OrbPage(store: s)));
    await tap(tester, find.text('知道了'));
    expect(ops.where((o) => o['op'] == 'seen').length, 1);
    // 「今天」那块板上是最近一件没做的事
    final next = todoToday(s).first;
    expect(find.textContaining(RegExp('^${next.time}，(还有 .+|到时间了|现在就能做)\n${next.title}\$')), findsOneWidget);
    expect(find.text('开着\n今天拦下 ${_caughtToday()} 次'), findsOneWidget);
    await eachRoad(tester, '可以换一个');
    await show(tester, WatchPage(store: s));
    await tap(tester, find.text('取消'));
    expect(ops.last, {'op': 'calmCancel', 'start': at});
    await tap(tester, find.text('今天放轻'));
    await tap(tester, find.text('放轻'));
    expect(ops.last['op'], 'soft');
    expect(find.textContaining('下一件事'), findsNothing, reason: '下一件事在首页和计划里，守护页不放');
    expect(find.text('这周你自己走了 3 次。它出手 9 次，上周 14 次。', skipOffstage: false), findsOneWidget);
    // 第一周、上周没有数据时不说「上周」
    fakeRoadData = roadsFixture()
      ..['day'] = 3
      ..['stepsBefore'] = 0;
    await show(tester, WatchPage(store: s));
    expect(find.text('这周你自己走了 3 次。它出手 9 次。', skipOffstage: false), findsOneWidget);
    // 守护没开：守护页顶上说一声，首页那块板也说
    fakeAccess = false;
    await show(tester, WatchPage(store: s));
    await tap(tester, find.text('去打开'));
    expect(opened.last, 'accessibility');
    await show(tester, Scaffold(body: OrbPage(store: s)));
    expect(find.text('没打开\n点这里去开'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('安心刷：不成功时原因写在弹出框里，成功就关上；从原生跳过来直接打开', (tester) async {
    phone(tester);
    final s = makeStore();
    fakeRoute = 'calm';
    await show(tester, HomeShell(store: s));
    expect(find.text('至少提前 1 小时。一天一段。'), findsOneWidget);
    roadsReply = '至少提前 1 小时。';
    await tap(tester, find.widgetWithText(Pick, '2 小时'));
    await tap(tester, find.text('定下来'));
    expect(find.text('至少提前 1 小时。'), findsOneWidget);
    expect(ops.last['op'], 'calm');
    expect((ops.last['end'] as int) - (ops.last['start'] as int), 2 * 3600000);
    roadsReply = '';
    await tap(tester, find.text('定下来'));
    expect(find.text('定下来'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('一条路：换习惯、选学习 App、重新打开、改记录', (tester) async {
    phone(tester);
    final s = makeStore();
    await show(tester, RoadPage(store: s, road: 'bored'));
    expect(find.text('上 5 次进去，4 次你说不值。', skipOffstage: false), findsOneWidget);
    await tap(tester, find.widgetWithText(Pick, '出去拍照片'));
    expect(ops.last, {'op': 'habit', 'road': 'bored', 'k': 'photo'});
    ops.clear();
    await tap(tester, find.widgetWithText(Pick, '打开学习 App'));
    await tap(tester, find.text('有道词典'));
    await tap(tester, find.textContaining('好了（'));
    expect(ops.map((o) => o['op']), ['app', 'habit']);
    await tap(tester, find.textContaining('走了旧路'));
    await tap(tester, find.widgetWithText(GlassButton, '直接离开'));
    expect((ops.last['op'], ops.last['road'], ops.last['r']), ('fix', 'bored', 'left'));
    expect(ops.last['t'], isA<int>());
    fakeRoadData = roadsFixture('paused');
    await show(tester, RoadPage(store: s, road: 'tired'));
    await tap(tester, find.text('重新打开'));
    expect(ops.last, {'op': 'resume', 'road': 'tired'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('「自己」页：工具箱每一项都能打开、换环境、删除记录；「记录」里说规律', (tester) async {
    phone(tester);
    final s = makeStore();
    await show(tester, Scaffold(body: MinePage(store: s)));
    expect(find.text('自己'), findsOneWidget);
    for (final name in ['专注锁机', '见面模式', '定时锁机', '冲动冲浪', '留白', '阅读', '我的习惯', '大五人格和小挑战', '脑科学 1000 条', '作息', '刷的 App', '守护和权限', '本地大脑', '云端 AI', '备份和恢复', '隐私']) {
      debugPrint('点：$name');
      await show(tester, Scaffold(body: MinePage(store: s)));
      await tap(tester, find.text(name));
      expect(find.byType(MinePage), findsNothing, reason: name);
    }
    // 目标、复盘、周报挪到了「计划」和「记录」
    for (final (name, type, from) in [
      ('目标和长期安排', PlanPage, PlanTab(store: s, onTalk: () {})),
      ('今天的复盘', DayReviewPage, PlanTab(store: s, onTalk: () {})),
      ('每周报告', ReportPage, RecordPage(store: s)),
      ('复盘', DayReviewPage, RecordPage(store: s)),
    ]) {
      debugPrint('点：$name');
      await show(tester, from);
      await tap(tester, find.text(name));
      expect(find.byType(type), findsOneWidget, reason: name);
    }
    await show(tester, Scaffold(body: MinePage(store: s)));
    await tap(tester, find.text('换环境了'));
    expect(find.text('新习惯从最小的重新练，门保持原来那么紧。'), findsOneWidget);
    await tap(tester, find.text('好'));
    expect(ops.last['op'], 'moved');
    await tap(tester, find.text('删除全部记录'));
    await tap(tester, find.text('删除'));
    expect(ops.last['op'], 'clear');
    fakeRoadData = roadsFixture();
    await show(tester, RecordPage(store: s));
    expect(find.text('你最常在 22 点到 24 点伸手，多半因为累。'), findsOneWidget);
    expect(find.text('没等拦，自己就走了'), findsOneWidget);
    fakeRoadData = roadsFixture('observe');
    await show(tester, RecordPage(store: s));
    expect(find.text('再过几天，这里会告诉你什么时候最容易伸手。'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('「记录」：照记录给一条能做的，放进今天；上一小时；报告里数得出被拦下几次', (tester) async {
    phone(tester);
    final s = makeStore();
    await show(tester, RecordPage(store: s));
    expect(find.textContaining('今晚试试：'), findsOneWidget);
    expect(find.text('可靠程度：${s.advised.single.id < 0 ? '' : (await DoTips.all()).firstWhere((x) => x.id == s.advised.single.id).ev}'), findsOneWidget);
    expect(find.text('上一小时：刷了 30 分钟，学习和阅读 5 分钟'), findsOneWidget);
    expect(find.text('先做 5 分钟任务'), findsOneWidget);
    await tap(tester, find.text('放进今天'));
    final k = s.dayOf(s.active!, todayStr())!.tasks.last;
    expect((k.src, find.text('今晚试试：${k.title}。').evaluate().length), ('me', 1));
    await tap(tester, find.text('在今天的计划里了'));
    expect(s.dayOf(s.active!, todayStr())!.tasks.where((x) => x.title == k.title), hasLength(1), reason: '再点不叠加');
    fakeRoadData = roadsFixture('observe');
    await show(tester, RecordPage(store: s..advised = []));
    expect(find.text('放进今天'), findsNothing);
    fakeRoadData = roadsFixture();
    await show(tester, ReportPage(store: s));
    await tester.scrollUntilVisible(find.textContaining('近7天被拦下 1 次'), 250, scrollable: find.byType(Scrollable).first);
    await tester.scrollUntilVisible(find.textContaining(' · 刷了 30 分钟，学习和阅读 5 分钟'), 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('复盘：写了明天第一件事，存完说放进明天了；「计划」里看得到，每天固定的能停掉、能放回去', (tester) async {
    phone(tester);
    final s = makeStore(), tomorrow = addDays(todayStr(), 1);
    await addSmall(s, title: '背 10 个单词', at: '23:59', min: 10, day: '每天', cue: '吃完晚饭');
    await show(tester, Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => DayReviewPage(store: s))), child: const Text('去复盘'))))));
    await tap(tester, find.text('去复盘'));
    await tester.enterText(find.byType(TextField).last, '晚上九点半给妈妈打电话');
    await tap(tester, find.text('保存'));
    expect(find.text('放进明天了：21:30 给妈妈打电话'), findsOneWidget);
    expect(s.dayOf(s.active!, tomorrow)!.tasks.last.src, 'review');
    await show(tester, PlanTab(store: s, onTalk: () {}));
    await tester.scrollUntilVisible(find.text('给妈妈打电话'), 250, scrollable: find.byType(Scrollable).first);
    await tester.scrollUntilVisible(find.text('23:59，10 分钟，吃完晚饭就做'), 250, scrollable: find.byType(Scrollable).first);
    await tap(tester, find.byTooltip('停掉'));
    expect(s.active!.daily, isEmpty);
    expect(find.text('背 10 个单词'), findsNothing);
    await tester.tap(find.text('放回去'));
    await settle(tester);
    expect(s.active!.daily.single.title, '背 10 个单词');
    expect(s.dayOf(s.active!, tomorrow)!.tasks.where((k) => k.from.isNotEmpty), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('几天没打开：打开就续上三天，把换路页写的第一步放进今天，都推给原生', (tester) async {
    phone(tester);
    final s = makeStore()..rolledOn = todayStr();
    s.active!.plan!.days.removeWhere((d) => d.date.compareTo(todayStr()) >= 0);
    fakeRoadData = {...roadsFixture(), 'firstStep': {'text': '打开论文文档', 't': DateTime.now().millisecondsSinceEpoch}};
    await show(tester, app(s));
    await settle(tester);
    final days = (configs.last['goal'] as Map)['days'] as List;
    expect([for (final d in days) d['date']], [for (var i = 0; i < 3; i++) addDays(todayStr(), i)]);
    expect([for (var i = 0; i < 3; i++) s.dayOf(s.active!, addDays(todayStr(), i))!.by], ['tpl', 'tpl', 'tpl']);
    expect([for (final k in days[0]['tasks']) if (k['t'] == '打开论文文档') k['min']], [5]);
    // 回到前台再看一次：不会多出一件
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(s.dayOf(s.active!, todayStr())!.tasks.where((k) => k.src == 'road'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('没有目标时，工具箱里的页面都能打开，目标和计划里给「新建目标」', (tester) async {
    phone(tester);
    final s = makeStore()
      ..goals = []
      ..habits = []
      ..bigFive = [];
    for (final w in <Widget>[PlanPage(store: s), DayReviewPage(store: s), ReportPage(store: s), FocusPage(store: s), GrowthPage(store: s), HabitsPage(store: s), WatchPage(store: s), Scaffold(body: OrbPage(store: s))]) {
      await show(tester, w);
      await scrollAll(tester);
    }
    await show(tester, PlanPage(store: s));
    await tap(tester, find.text('新建目标').first);
    expect(find.byType(GoalFormPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('目标和计划：完成任务；我的习惯：打卡；小挑战：做到了', (tester) async {
    phone(tester);
    final s = makeStore();
    final t = todayStr();
    await show(tester, PlanPage(store: s));
    await tap(tester, find.bySemanticsLabel('完成'));
    expect(s.dayOf(s.goals.first, t)!.tasks.where((k) => k.done).length, 1);
    await show(tester, HabitsPage(store: s));
    await tap(tester, find.byKey(const ValueKey('habit-check')));
    expect(s.habits.first.doneOn(t), true);
    await show(tester, GrowthPage(store: s));
    await tap(tester, find.text('做到了'));
    expect(s.challengeLogOf(t)?.done, true);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('刷的 App：关掉一个；开了冷静期要等，打开回去马上算', (tester) async {
    phone(tester);
    final s = makeStore();
    await s.save();
    await show(tester, ScrollAppsPage(store: s));
    final tile = find.widgetWithText(FlipRow, '抖音');
    bool on() => tester.widget<FlipRow>(tile).value;
    expect(on(), true);
    expect(find.widgetWithText(FlipRow, '微信'), findsNothing);
    await tap(tester, tile);
    expect(on(), false);
    expect(s.guard.skipApps, ['com.ss.android.ugc.aweme']);
    await tap(tester, tile);
    expect(on(), true);
    expect(s.guard.skipApps, isEmpty);
    s.guard.coolHours = 24;
    await s.save();
    await tap(tester, tile);
    expect(on(), false);
    expect(find.textContaining('冷静期：'), findsOneWidget);
    expect(s.guard.skipApps, isEmpty, reason: '还没到点，原生照样拦');
    await tap(tester, tile);
    expect(on(), true);
    expect(s.pendingGuard, isEmpty);
    // 加一个不在这几类里的
    await tap(tester, find.text('加一个 App'));
    await tap(tester, find.text('微信'));
    await tap(tester, find.textContaining('好了（'));
    expect(s.guard.packages, contains('com.tencent.mm'));
    expect(find.widgetWithText(FlipRow, '微信'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('番茄钟：选 4 轮开始，显示第几轮；休息时不锁', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    await show(tester, FocusPage(store: s));
    await tester.ensureVisible(find.widgetWithText(Pick, '4 轮（115 分钟）'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(Pick, '4 轮（115 分钟）'));
    await tester.pump();
    await tester.scrollUntilVisible(find.textContaining('开始专注'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('开始专注'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final x = s.session!;
    expect((x.work, x.rest, x.rounds), (25, 5, 4));
    expect(x.end - x.start, 115 * 60000);
    expect(find.textContaining('番茄钟 第 1/4 轮'), findsOneWidget);
    // 假装过了 27 分钟：第 1 轮的休息时间
    final now = DateTime.now().millisecondsSinceEpoch;
    x
      ..start = now - 27 * 60000
      ..end = x.start + 115 * 60000;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('休息中'), findsOneWidget);
    expect(find.textContaining('手机没有锁'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('冷静期：关掉设置保护要等，能撤回', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    await s.save();
    s.guard.coolHours = 24;
    s.guard.protectGuard = true;
    await s.save();
    await show(tester, GuardPage(store: s));
    await tester.scrollUntilVisible(find.text('设置保护'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.widgetWithText(FlipRow, '设置保护'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FlipRow, '设置保护'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.guard.protectGuard, true, reason: '关掉要等冷静期');
    expect(s.pendingGuard.single.path, 'protectGuard');
    await tester.scrollUntilVisible(find.text('撤回'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('关掉「设置保护」'), findsOneWidget);
    await tester.tap(find.text('撤回'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.pendingGuard, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('通知攒着给：打开开关去给权限，回来显示时间和条数', (tester) async {
    phone(tester);
    final s = makeStore();
    await show(tester, GuardPage(store: s), scale: 1.3);
    await tester.scrollUntilVisible(find.text('通知攒着给'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('刷的 App 的通知，一天给你三次。聊天和电话照常。'), findsOneWidget);
    expect(find.text('还差一个开关'), findsNothing);
    await tap(tester, find.text('通知攒着给'));
    expect(s.guard.batchOn, true);
    expect(opened, ['listener']);
    expect(configs.last['batch'], {'on': true, 'at': ['12:30', '18:00', '21:00']});
    expect(find.text('还差一个开关'), findsOneWidget);
    for (final t in s.guard.batchAt) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.textContaining('今天攒了'), findsNothing);
    // 在系统里打开以后回到本我
    fakeListener = true;
    for (final x in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(x);
    }
    await settle(tester);
    expect(find.text('还差一个开关'), findsNothing);
    expect(find.text('今天攒了 3 条，18:00 给你', skipOffstage: false), findsOneWidget);
    await tap(tester, find.text('18:00'));
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('守护体检：显示有几项要处理，能复制结果', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await show(tester, const SelfTestPage());
    expect(find.text('有 1 项要处理'), findsOneWidget);
    expect(find.text('去打开'), findsOneWidget);
    expect(find.textContaining('Redmi K80'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('冲动冲浪：打分 → 呼吸 → 再打分 → 记下来', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    await show(tester, UrgePage(store: s));
    await tester.tap(find.widgetWithText(Pick, '8'));
    await tester.pump();
    await tester.tap(find.text('开始 3 分钟'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('吸气').evaluate().isNotEmpty || find.text('呼气').evaluate().isNotEmpty, true);
    await tester.pump(const Duration(seconds: 40));
    expect(find.textContaining('跟着光球呼吸'), findsOneWidget);
    await tester.tap(find.text('退下去了，结束'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(Pick, '4'));
    await tester.pump();
    expect(find.textContaining('从 8 降到了 4'), findsOneWidget);
    await tester.tap(find.text('记下来'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.notes.first.kind, 'urge');
    expect(s.notes.first.text, '8→4');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('大五人格：答完 50 题出结果', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore()..bigFive = [];
    await show(tester, BigFiveTestPage(store: s));
    await tester.tap(find.text('开始'));
    await tester.pump();
    for (var i = 0; i < 50; i++) {
      await tester.tap(find.text(i.isEven ? '有点符合' : '说不清').first);
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(s.bigFive.length, 1);
    expect(s.trait.isNotEmpty, true);
    expect(tester.takeException(), isNull);
    expect(find.text('我的大五人格'), findsOneWidget);
  });

  testWidgets('专注：开始 → 进行中 → 时间到记一笔', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    final task = s.goals.first.plan!.days.firstWhere((d) => d.date == todayStr()).tasks.last;
    await show(tester, FocusPage(store: s, task: task));
    await tester.scrollUntilVisible(find.textContaining('开始专注'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('开始专注'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.session, isNotNull);
    expect(find.text('专注中'), findsOneWidget);
    // 假装已经过了 25 分钟，时间到了
    final now = DateTime.now().millisecondsSinceEpoch;
    s.session!
      ..start = now - 25 * 60000
      ..end = now - 1000;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('时间到'), findsOneWidget);
    await tester.ensureVisible(find.text('记下来'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('记下来'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.session, isNull);
    expect(task.done, true);
    expect(s.focusLogs.first.completed, true);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('见面：进行中、提前结束要写理由', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    final now = DateTime.now().millisecondsSinceEpoch;
    s.session = LockSession(kind: 'meet', title: '王同学', start: now, end: now + 3600000, allow: ['com.eg.android.AlipayGphone']);
    await show(tester, SessionPage(store: s));
    expect(find.text('正在和 王同学 见面'), findsOneWidget);
    // 锁机页上的脑科学每 10 分钟换一条，长短不一样，按钮可能被挤到屏幕下面
    await tester.scrollUntilVisible(find.text('提前结束'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('提前结束'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField).last, '朋友临时有事');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('结束'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.session, isNull);
    expect(s.focusLogs.first.kind, 'meet');
    expect(s.focusLogs.first.completed, false);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('iPhone 上也能打开这些页面', (tester) async {
    Guard.testPlatform = 'ios';
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    fakeRoadData = roadsFixture('empty');
    for (final w in <Widget>[
      HomeShell(store: s),
      Scaffold(body: OrbPage(store: s)),
      WatchPage(store: s),
      Scaffold(body: MinePage(store: s)),
      SetupPage(store: s),
      GuardPage(store: s),
      ReportPage(store: s),
      BrainPage(store: s),
      FocusPage(store: s),
      MeetPage(store: s),
      PeoplePage(store: s),
    ]) {
      await show(tester, w);
      await scrollAll(tester);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
