// 界面冒烟测试：在电脑上假装是一台安卓手机（360×780），把每个页面都打开一遍，点几个关键按钮，
// 确认不会报错、不会出现文字挤出屏幕（overflow）。原生部分用假数据代替。
import 'dart:convert';
import 'dart:io';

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
import 'package:benwo/ui/countdown.dart';
import 'package:benwo/ui/goal_form.dart';
import 'package:benwo/ui/growth.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:benwo/ui/habits.dart';
import 'package:benwo/ui/home.dart';
import 'package:benwo/ui/library.dart';
import 'package:benwo/ui/lock_pages.dart';
import 'package:benwo/ui/me.dart';
import 'package:benwo/ui/people.dart';
import 'package:benwo/ui/plan.dart';
import 'package:benwo/ui/practice.dart';
import 'package:benwo/ui/report.dart';
import 'package:benwo/ui/review.dart';
import 'package:benwo/ui/rules_page.dart';
import 'package:benwo/ui/selftest.dart';
import 'package:benwo/ui/share_card.dart';
import 'package:benwo/ui/today.dart';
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

Object? fakeNative(MethodCall c) {
  final now = DateTime.now().millisecondsSinceEpoch;
  switch (c.method) {
    case 'status':
      return {
        'platform': 'android', 'sdk': 34, 'accessibility': true, 'running': true, 'overlay': true, 'battery': false,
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
          {'id': 'battery', 'name': '不要省电清理', 'ok': false, 'detail': '可能会被手机在后台杀掉', 'fix': 'battery'},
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
          {'t': now - 60000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'open', 'level': 2},
          {'t': now - 30000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'pass', 'level': 3, 'reason': '老师发了讲解视频', 'minutes': 10},
          {'t': now - 20000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'limit', 'reason': '短视频今天用了 60 分钟'},
          {'t': now - 10000, 'kind': 'lockEnd', 'title': '背单词', 'reason': '有急事'},
          {'t': now - 5000, 'p': 'com.ss.android.ugc.aweme', 'label': '抖音', 'kind': 'rule', 'rule': 'night', 'act': 'reason', 'reason': '已经过了你定的睡觉时间 23:30。'},
        ],
        'analyses': [
          {'t': now - 3600000, 'summary': '这一小时刷了 30 分钟短视频', 'risk': 70, 'tighten': 'strict', 'advice': '先做 5 分钟任务'},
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
  final s = AppStore()..loaded = true;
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

Future<void> show(WidgetTester tester, Widget w) async {
  await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: w));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(tester.takeException(), isNull);
}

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
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'android';
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async => fakeNative(c));
  });

  testWidgets('手机尺寸下每个页面都能打开、滚到底', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    final pages = <String, Widget>{
      '主框架': HomeShell(store: s),
      '今天': Scaffold(body: TodayPage(store: s, onRoll: () {})),
      '计划': Scaffold(body: PlanPage(store: s)),
      '守护': Scaffold(body: GuardPage(store: s)),
      '成长': Scaffold(body: GrowthPage(store: s)),
      '报告': Scaffold(body: ReportPage(store: s)),
      '我的': MePage(store: s, page: true),
      '本地大脑': BrainPage(store: s),
      '习惯': HabitsPage(store: s),
      '新习惯': HabitEditPage(store: s),
      '专注': FocusPage(store: s, task: s.goals.first.plan!.days.last.tasks.first),
      '见面': MeetPage(store: s, who: '王同学'),
      '定时锁机': SchedulesPage(store: s),
      '改定时锁机': ScheduleEditPage(store: s, item: s.schedules.first),
      '自控规则': RulesPage(store: s),
      '选App': const AppsPickerPage(title: '选择', selected: ['com.tencent.mm']),
      '大五人格结果': BigFiveResultPage(store: s),
      '找人聊天': PeoplePage(store: s),
      '每天复盘': DayReviewPage(store: s),
      '目标复盘': GoalReviewPage(store: s, goal: s.goals.first),
      '脑科学': const LibraryPage(),
      '新目标': GoalFormPage(store: s, first: true),
      '留白': PracticePage(store: s, mode: 'blank'),
      '冲动冲浪': UrgePage(store: s),
      '守护体检': const SelfTestPage(),
      '专注分享卡': ShareCardPage(store: s),
      '倒数日': CountdownPage(store: s),
      '阅读': PracticePage(store: s, mode: 'read'),
    };
    for (final e in pages.entries) {
      debugPrint('打开：${e.key}');
      await show(tester, e.value);
      await scrollAll(tester);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('脑科学锁机规则：1000 条都挂在规则上，能开关、改数字、看依据', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    expect((await RuleBook.all()).fold<int>(0, (a, r) => a + r.tips.length), 1000);
    await show(tester, RulesPage(store: s));
    await tester.pumpAndSettle();
    expect(find.textContaining('1000 条知识'), findsOneWidget);
    // 选一个毛病：晚上停不下来 → 深夜规则收紧到再刷 10 分钟就锁
    await tester.tap(find.widgetWithText(FilterChip, '晚上停不下来'));
    await tester.pumpAndSettle();
    expect(s.guard.problems, contains('night'));
    expect(s.guard.ruleCfg('night')['lock'], 10);
    await tester.tap(find.widgetWithText(FilterChip, '晚上停不下来'));
    await tester.pumpAndSettle();
    expect(s.guard.ruleCfg('night')['lock'], isNull, reason: '取消后恢复默认');
    Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Box)).first;
    // 关掉「来回切换 App」
    await tester.scrollUntilVisible(find.text('来回切换 App'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: card('来回切换 App'), matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(s.guard.ruleOn('switch'), false);
    // 无限滚动：改成刷 10 分钟就等 10 秒
    await tester.scrollUntilVisible(find.text('无限滚动要停一下'), -300);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: card('无限滚动要停一下'), matching: find.widgetWithText(ChoiceChip, '10')));
    await tester.pumpAndSettle();
    expect(s.guard.ruleCfg('scroll')['wait'], 10);
    expect(find.descendant(of: card('无限滚动要停一下'), matching: find.textContaining('连续刷 10 分钟')), findsOneWidget);
    // 看依据
    await tester.tap(find.descendant(of: card('无限滚动要停一下'), matching: find.textContaining('条脑科学')));
    await tester.pumpAndSettle();
    expect(find.textContaining('这条规则有'), findsOneWidget);
    expect(find.textContaining('#'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('番茄钟：选 4 轮开始，显示第几轮；休息时不锁', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    await show(tester, FocusPage(store: s));
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '4 轮（115 分钟）'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(ChoiceChip, '4 轮（115 分钟）'));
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
    await show(tester, Scaffold(body: GuardPage(store: s)));
    await tester.scrollUntilVisible(find.text('设置保护'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(SwitchListTile, '设置保护'));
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
    await tester.tap(find.widgetWithText(ChoiceChip, '8'));
    await tester.pump();
    await tester.tap(find.text('开始 3 分钟'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('吸气').evaluate().isNotEmpty || find.text('呼气').evaluate().isNotEmpty, true);
    await tester.pump(const Duration(seconds: 40));
    expect(find.textContaining('跟着圆圈呼吸'), findsOneWidget);
    await tester.tap(find.text('冲动已经退了，提前结束'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(ChoiceChip, '4'));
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

  testWidgets('今天页：打卡习惯、完成小挑战、完成任务', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    await show(tester, Scaffold(body: TodayPage(store: s, onRoll: () {})));
    final t = todayStr();
    await tester.scrollUntilVisible(find.text('今天的小挑战'), 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(const ValueKey('habit-check')).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('habit-check')).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.habits.first.doneOn(t), true);
    await tester.scrollUntilVisible(find.text('做到了'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('做到了'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.challengeLogOf(t)?.done, true);
    expect(tester.takeException(), isNull);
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

  testWidgets('新用户看到上手清单，可以关掉', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore()
      ..bigFive = []
      ..habits = []
      ..brain = BrainSettings();
    await show(tester, Scaffold(body: TodayPage(store: s, onRoll: () {})));
    expect(find.text('上手清单'), findsOneWidget);
    expect(find.text('下载本地大脑'), findsOneWidget);
    await tester.tap(find.text('不用了'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.onboardDone, true);
    expect(find.text('上手清单'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iPhone 上也能打开这些页面', (tester) async {
    Guard.testPlatform = 'ios';
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final s = makeStore();
    for (final w in <Widget>[
      Scaffold(body: GuardPage(store: s)),
      Scaffold(body: ReportPage(store: s)),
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
