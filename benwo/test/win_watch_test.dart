// Windows 版的守护（lib/win/watch.dart）：拿假的原生通道喂前台窗口，看它什么时候盖、什么时候让开。
//
// Win.start() 里那个一秒一次的定时器用 Zone 截下来，测试自己叫 [tick]；时间用 Win.clock 拨。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:benwo/ui/common.dart';
import 'package:benwo/win/cover_pages.dart';
import 'package:benwo/win/host.dart';
import 'package:benwo/win/road_flow.dart';
import 'package:benwo/win/road_store.dart';
import 'package:benwo/win/watch.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const chrome = r'C:\Program Files\Google\Chrome\Application\chrome.exe';
const word = r'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE';

Map<String, Object?> win(int hwnd, String exe, String title, {bool own = false}) => {'hwnd': hwnd, 'exe': exe, 'title': title, 'own': own, 'idle': 0, 'full': false};
Map<String, Object?> web(int hwnd, String title) => win(hwnd, chrome, '$title - Google Chrome');
final wordWin = win(1, word, '作业.docx - Word');
final biliWin = web(100, '猫咪合集笑死我了_哔哩哔哩_bilibili');
final desktop = win(2, r'C:\Windows\explorer.exe', 'Program Manager');

class _NoTimer implements Timer {
  @override
  void cancel() {}
  @override
  bool get isActive => false;
  @override
  int get tick => 0;
}

Map<String, Object?> snap = {};
/// 表往前拨了多少
Duration skew = Duration.zero;
final calls = <MethodCall>[];
/// 读网址的这一会儿发生点什么
void Function()? whileUrl;
/// 读网址读到什么
String urlReply = '';
void Function(Timer)? _tickCb;
late Directory base;

List<MethodCall> named(String m) => calls.where((c) => c.method == m).toList();
List<Hit> hits() => [for (final r in Win.me.roads.state.roads.values) ...r.hits]..sort((a, b) => a.t.compareTo(b.t));

Future<void> settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// 原生那边发来一句话
Future<void> native(String method, [Object? arg]) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(WinHost.ch.name, const StandardMethodCodec().encodeMethodCall(MethodCall(method, arg)), (_) {});
}

/// 前台换成 [w]，让它看一眼
Future<void> front(WidgetTester t, Map<String, Object?> w) async {
  snap = w;
  await native('front');
  await settle(t);
}

/// 去别的窗口待着：连续 2 秒以上才算走开
Future<void> leaveTo(WidgetTester t, Map<String, Object?> w) async {
  await front(t, w);
  skew += const Duration(seconds: 2);
  await tick(t);
}

/// 一秒一次的那个定时器走一下
Future<void> tick(WidgetTester t) async {
  _tickCb!(_NoTimer());
  await settle(t, 2);
}

Future<void> realWait(WidgetTester t, int ms) => t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));

Future<void> config(Map<String, Object?> more) => Win.me.call(
    'setConfig',
    jsonEncode({
      // 睡觉和起床一样 = 从不算「过了睡觉时间」，结果和几点跑测试无关
      'profile': {'sleep': '00:00', 'wake': '00:00'},
      ...more,
    }));

/// 每个测试重新起一次。[observed]：已经过了观察期
Future<void> boot(WidgetTester t, {bool observed = true, Map<String, Object> saved = const {}}) async {
  t.view.physicalSize = const Size(1280, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({'win.autostartAsked': true, ...saved});
  calls.clear();
  whileUrl = null;
  urlReply = '';
  snap = wordWin;
  Win.me.onRoute = null;
  Win.me.onChange = null;
  Win.me.route = '';
  await t.pumpWidget(MaterialApp(navigatorKey: Win.nav, theme: buildTheme(Brightness.dark), home: const Scaffold(body: Text('底下'))));
  final oldFlutter = FlutterError.onError, oldPlatform = PlatformDispatcher.instance.onError;
  _tickCb = null;
  var started = false;
  // 不能直接 await：素材是在真实 Zone 里缓存的，直接等会让后面的假时钟停住
  runZoned(() => Win.me.start().then((_) => started = true),
      zoneSpecification: ZoneSpecification(createPeriodicTimer: (self, parent, zone, d, f) {
    if (_tickCb == null && d == const Duration(seconds: 1)) {
      _tickCb = f;
      return _NoTimer();
    }
    return parent.createPeriodicTimer(zone, d, f);
  }));
  for (var i = 0; i < 100 && !started; i++) {
    await t.pump(const Duration(milliseconds: 10));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
  }
  expect(started, isTrue);
  FlutterError.onError = oldFlutter;
  PlatformDispatcher.instance.onError = oldPlatform;
  await config({});
  if (observed) {
    Win.me.roads.edit((s) {
      s.started = DateTime.now().subtract(const Duration(days: 5)).millisecondsSinceEpoch;
      for (final r in s.roads.values) {
        r.stage = Roads.BUILD;
        r.stageAt = s.started;
      }
    });
  }
  // 上一个测试留下的状态：先回到 Word
  await front(t, wordWin);
  calls.clear();
}

/// 收尾：关掉盖着的页面和还挂着的计时器
Future<void> done(WidgetTester t) async {
  if (Win.me.covering) unawaited(Win.me.uncover(away: true));
  await settle(t);
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void scenario(String name, Future<void> Function(WidgetTester t) body, {bool observed = true, Map<String, Object> saved = const {}}) {
  testWidgets(name, (t) async {
        skew = Duration.zero;
        Win.clock = () => DateTime.now().add(skew);
        await boot(t, observed: observed, saved: saved);
        try {
          await body(t);
        } finally {
          await done(t);
        }
      });
}

String yesterday() {
  final d = DateTime.now().subtract(const Duration(days: 1));
  return '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';
}

String hhmm(DateTime d) => '${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}';

Map<String, Object?> session({required int start, required int end, bool strict = false, int work = 0, int rest = 0, int rounds = 0, List<String> allow = const []}) =>
    {'id': 's1', 'kind': 'focus', 'title': '写作业', 'start': start, 'end': end, 'strict': strict, 'work': work, 'rest': rest, 'rounds': rounds, 'allow': allow};
int nowMs() => DateTime.now().millisecondsSinceEpoch;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    RoadFlowPage.fast = true;
    base = await Directory.systemTemp.createTemp('benwo_win');
    final dir = await Directory('${base.path}/app').create();
    // Win 里用反斜杠拼路径，在这台 Linux 上是文件名的一部分；先放一个假的雨声，免得去合成
    File('${dir.path}\\rain.wav').writeAsBytesSync(List.filled(2000, 0));
    binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(WinHost.ch, (c) async {
      if (c.method == 'snap') return snap;
      calls.add(c);
      if (c.method == 'url') whileUrl?.call();
      return switch (c.method) {
        'url' => urlReply,
        'pick' || 'decode' => '',
        'open' || 'autostart' => true,
        'resolve' => <String, String>{},
        _ => null,
      };
    });
    for (final a in ['assets/tips.json', 'assets/road_tips.json', 'assets/reads.json']) {
      await rootBundle.loadString(a);
    }
  });
  tearDownAll(() async => base.delete(recursive: true));

  // ---------------- 观察期 ----------------

  scenario('观察期里打开 B 站只记一笔 seen，不盖', observed: false, (t) async {
    await front(t, biliWin);
    expect(Win.me.covering, isFalse);
    expect(named('cover'), isEmpty);
    expect(hits().map((h) => '${h.r}/${h.p}'), ['seen/bili']);
  });

  scenario('观察期里点了「试一次」，这一次照样出来', observed: false, (t) async {
    expect(await Win.me.call('roadsDo', jsonEncode({'op': 'try'})), '');
    await front(t, biliWin);
    expect(Win.me.covering, isTrue);
    expect(find.byType(RoadFlowPage), findsOneWidget);
    expect(named('cover'), hasLength(1));
  });

  // ---------------- 换路页 ----------------

  scenario('打开 B 站出现一次，盖的是那个窗口', (t) async {
    await front(t, biliWin);
    await front(t, {...biliWin, 'own': true, 'hwnd': 999});
    await tick(t);
    expect(find.byType(RoadFlowPage), findsOneWidget);
    expect(named('cover'), hasLength(1));
    expect(named('cover').single.arguments, {'hwnd': 100, 'minimize': false});
    expect(named('reveal'), hasLength(1));
  });

  scenario('B 站上看课不盖', (t) async {
    await front(t, web(101, '高等数学 第一讲_哔哩哔哩_bilibili'));
    await tick(t);
    expect(named('cover'), isEmpty);
    expect(hits(), isEmpty);
  });

  scenario('盖着的时候点回那个窗口：拉回前面，页面还在', (t) async {
    await front(t, biliWin);
    calls.clear();
    await front(t, biliWin);
    expect(named('front'), hasLength(1));
    expect(Win.me.covering, isTrue);
    for (var i = 0; i < 20; i++) {
      await tick(t);
    }
    expect(named('front').length, lessThanOrEqualTo(6), reason: '不能一直抢焦点');
  });

  scenario('盖着的时候去了别的窗口：页面关掉，记「直接离开」，不动那个窗口', (t) async {
    await front(t, biliWin);
    calls.clear();
    await leaveTo(t, wordWin);
    expect(Win.me.covering, isFalse);
    expect(find.byType(RoadFlowPage), findsNothing);
    expect(hits().map((h) => h.r), ['left']);
  });

  scenario('盖着的时候去了别的窗口：不能又把刚才那个窗口拉回前面', (t) async {
    await front(t, biliWin);
    calls.clear();
    await leaveTo(t, wordWin);
    expect(named('uncover').single.arguments, {'minimize': 0, 'back': 0, 'stay': true});
  });

  scenario('还是进去：10 分钟里切走再回来都不打扰', (t) async {
    final dy = web(102, '今天的晚霞 - 抖音');
    await front(t, dy);
    await t.tap(find.text('还是进去'));
    await settle(t);
    expect(Win.me.covering, isFalse);
    expect(named('uncover').single.arguments, {'minimize': 0, 'back': 102, 'stay': false});
    final left = int.parse(Win.me.prefs.getString('win.allow_douyin')!) - nowMs();
    expect(left, inInclusiveRange(9 * 60000, 10 * 60000));
    for (var i = 0; i < 3; i++) {
      await front(t, wordWin);
      await front(t, dy);
      await front(t, web(102, '下一条视频 - 抖音'));
    }
    expect(named('cover'), hasLength(1));
    expect(hits().map((h) => h.r), ['old']);
  });

  scenario('换路页关掉以后，不记网址和标题', (t) async {
    await front(t, web(103, '我的私密搜索词_哔哩哔哩_bilibili'));
    await front(t, wordWin);
    await Win.me.call('data', null);
    for (final k in Win.me.prefs.getKeys()) {
      expect('${Win.me.prefs.get(k)}', isNot(contains('私密搜索词')), reason: k);
    }
  });

  // ---------------- 专注、番茄钟、定时锁机、成人内容 ----------------

  scenario('专注中：刷的网站盖锁机页，Word 不管', (t) async {
    await config({'session': session(start: nowMs() - 1000, end: nowMs() + 3600000)});
    await front(t, win(3, word, '论文.docx - Word'));
    expect(named('cover'), isEmpty);
    await front(t, biliWin);
    expect(find.byType(LockCover), findsOneWidget);
    expect(named('cover').single.arguments, {'hwnd': 100, 'minimize': false});
  });

  scenario('番茄钟休息的时候不锁', (t) async {
    await config({'session': session(start: nowMs() - 70000, end: nowMs() + 170000, work: 1, rest: 1, rounds: 2)});
    await front(t, biliWin);
    expect(find.byType(LockCover), findsNothing);
    // 还是走平时的换路页
    expect(find.byType(RoadFlowPage), findsOneWidget);
  });

  scenario('定时锁机：现在在时间段里就锁', (t) async {
    final n = DateTime.now();
    await config({
      'schedules': [
        {'id': 'a', 'name': '睡觉', 'start': hhmm(n.subtract(const Duration(hours: 1))), 'end': hhmm(n.add(const Duration(hours: 1))), 'days': [1, 2, 3, 4, 5, 6, 7], 'on': true}
      ]
    });
    await front(t, biliWin);
    expect(find.byType(LockCover), findsOneWidget);
    expect(find.text('睡觉'), findsOneWidget);
  });

  scenario('成人内容标题：盖住并收起那个窗口', (t) async {
    await front(t, web(104, 'pornhub'));
    expect(find.byType(AdultCover), findsOneWidget);
    expect(named('cover').single.arguments, {'hwnd': 104, 'minimize': true});
  });

  // ---------------- 设置 ----------------

  scenario('「这些不算刷的」里的不盖', (t) async {
    await config({'skipApps': ['bili']});
    await front(t, biliWin);
    expect(named('cover'), isEmpty);
  });

  scenario('自己加进「刷的」里的会盖', (t) async {
    await config({'packages': ['code']});
    await front(t, win(4, r'C:\VS\Code.exe', 'main.dart - Visual Studio Code'));
    expect(find.byType(RoadFlowPage), findsOneWidget);
  });

  // ---------------- 记时间 ----------------

  scenario('用了多久记在对的类别里，三个接口的样子和界面读的一样', saved: {
    'win.usage': jsonEncode({
      '${yesterday()}21': {'video': 600, 'tool': 100}
    }),
  }, (t) async {
    // 不让换路页出来，只看记账
    await config({'skipApps': ['bili']});
    await tick(t);
    await front(t, biliWin);
    for (var i = 0; i < 2; i++) {
      await realWait(t, 1100);
      await tick(t);
    }
    final data = jsonDecode(await Win.me.call('data', null) as String) as Map;
    expect(data.keys, containsAll(['usage', 'apps', 'events', 'endedLocks']));
    final n = DateTime.now();
    final day = '${n.year}${'${n.month}'.padLeft(2, '0')}${'${n.day}'.padLeft(2, '0')}';
    final secs = (data['usage'] as Map).entries.where((e) => '${e.key}'.startsWith(day)).fold<int>(0, (a, e) => a + (((e.value as Map)['video'] ?? 0) as int));
    expect(secs, inInclusiveRange(2, 3));
    expect((data['apps'] as Map)[day]['bili'], inInclusiveRange(2, 3));

    final daily = jsonDecode(await Win.me.call('usageDaily', 7) as String) as Map;
    expect(daily['granted'], true);
    final days = daily['days'] as List;
    expect(days, hasLength(7));
    for (final d in days.cast<Map>()) {
      expect(d['date'], matches(r'^\d{4}-\d\d-\d\d$'));
      expect(d['total'], isA<int>());
      expect(d['pickups'], isA<int>());
      for (final a in (d['top'] as List).cast<Map>()) {
        expect(a['label'], isA<String>());
        expect(a['min'], isA<int>());
        expect(a['cat'], isA<String>());
      }
    }
    expect((days.last as Map)['date'], '${n.year}-${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}');

    final peaks = jsonDecode(await Win.me.call('usagePeaks', null) as String) as Map;
    expect(peaks['granted'], true);
    expect(peaks['peaks'], [
      {'h': 21, 'min': 10}
    ]);
  });

  // ---------------- 审查时查出来、修好的 ----------------

  scenario('成人内容页上点「冲动冲浪」会打开那一页', (t) async {
    // 和 home.dart 一样：收到通知后用 takeRoute 取要去哪
    String? got;
    Win.me.onRoute = (_) async => got = await Win.me.call('takeRoute', null) as String?;
    await front(t, web(105, 'xvideos'));
    await t.tap(find.text('冲动冲浪 3 分钟'));
    await settle(t);
    expect(got, 'urge');
  });

  scenario('选了「打开学习软件」：打开以后不能又把刚才的 B 站拉回前面', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'app', 'pkg': 'zhihu', 'label': '知乎'}));
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'app'}));
    await front(t, biliWin);
    calls.clear();
    await t.tap(find.text('打开知乎'));
    await settle(t);
    expect(named('open'), hasLength(1));
    expect((named('uncover').single.arguments as Map)['back'], 0);
  });

  scenario('锁机页开着时番茄钟进入休息：应该让开', (t) async {
    await config({'session': session(start: nowMs() - 60000 + 1500, end: nowMs() + 180000, work: 1, rest: 1, rounds: 2)});
    await front(t, biliWin);
    expect(find.byType(LockCover), findsOneWidget);
    await realWait(t, 2200);
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(Win.me.covering, isFalse);
  });

  scenario('锁机页开着时切到允许用的 Word：锁机页让开', (t) async {
    await config({'session': session(start: nowMs() - 1000, end: nowMs() + 3600000)});
    await front(t, biliWin);
    await leaveTo(t, wordWin);
    await tick(t);
    expect(Win.me.covering, isFalse);
  });

  scenario('「好点了吗」没按就切到 Word：页面不能一直置顶挡着', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'photo'}));
    await front(t, biliWin);
    await t.tap(find.text('开始'));
    await settle(t);
    await t.tap(find.text('拍好了'));
    await settle(t);
    expect(find.text('好点了吗？'), findsOneWidget);
    await leaveTo(t, wordWin);
    await tick(t);
    expect(Win.me.covering, isFalse);
  });

  scenario('回到桌面以后，时间不能继续记在 B 站上', (t) async {
    await config({'skipApps': ['bili']});
    await tick(t);
    await front(t, biliWin);
    await front(t, desktop);
    for (var i = 0; i < 2; i++) {
      await realWait(t, 1100);
      await tick(t);
    }
    final data = jsonDecode(await Win.me.call('data', null) as String) as Map;
    final apps = (data['apps'] as Map).values.cast<Map>();
    expect(apps.fold<int>(0, (a, m) => a + ((m['bili'] ?? 0) as int)), 0);
  });

  scenario('定时器早一点点到，时间也不能丢一半', (t) async {
    await tick(t);
    Future<int> total() async => ((jsonDecode(await Win.me.call('data', null) as String) as Map)['apps'] as Map).values.cast<Map>().fold<int>(0, (a, m) => a + ((m['office'] ?? 0) as int));
    final before = await total();
    for (var i = 0; i < 4; i++) {
      await realWait(t, 920);
      await tick(t);
    }
    expect(await total() - before, greaterThanOrEqualTo(3));
  });

  scenario('不认识的软件：窗口标题不能存下来', (t) async {
    await front(t, win(5, r'D:\tools\someim.exe', '和小明的悄悄话'));
    await realWait(t, 1100);
    await tick(t);
    await Win.me.call('data', null);
    for (final k in Win.me.prefs.getKeys()) {
      expect('${Win.me.prefs.get(k)}', isNot(contains('悄悄话')), reason: k);
    }
  });

  scenario('严格专注结束以后，托盘里要能退出', (t) async {
    await config({'session': session(start: nowMs() - 1000, end: nowMs() + 1500, strict: true)});
    expect(named('canQuit').last.arguments, {'on': false});
    await realWait(t, 2200);
    for (var i = 0; i < 3; i++) {
      await tick(t);
    }
    expect(named('canQuit').last.arguments, {'on': true});
  });

  scenario('严格番茄钟在休息时改了设置，下一轮专注还是不能退出', (t) async {
    await config({'session': session(start: nowMs() - 120000 + 1500, end: nowMs() + 600000, strict: true, work: 1, rest: 1, rounds: 4)});
    await realWait(t, 2200);
    for (var i = 0; i < 3; i++) {
      await tick(t);
    }
    expect(named('canQuit').last.arguments, {'on': false});
  });

  scenario('严格的定时锁机时段里托盘不能退出', (t) async {
    final n = DateTime.now();
    await config({
      'schedules': [
        {'id': 'a', 'name': '睡觉', 'start': hhmm(n.subtract(const Duration(hours: 1))), 'end': hhmm(n.add(const Duration(hours: 1))), 'days': [1, 2, 3, 4, 5, 6, 7], 'strict': true, 'on': true}
      ]
    });
    expect(named('canQuit').last.arguments, {'on': false});
  });

  scenario('盖着的时候点了托盘「专注一会儿」：关页面时换路页要真的关掉', (t) async {
    Win.me.onRoute = (_) => Win.nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('专注页'))));
    await front(t, biliWin);
    await native('route', 'focusNew');
    await settle(t);
    await leaveTo(t, wordWin);
    expect(Win.me.covering, isFalse);
    expect(find.byType(RoadFlowPage, skipOffstage: false), findsNothing);
  });

  scenario('还是进去 10 分钟到点：换下一条的时候问「值吗」', (t) async {
    final dy = web(102, '今天的晚霞 - 抖音');
    await front(t, dy);
    await t.tap(find.text('还是进去'));
    await settle(t);
    calls.clear();
    skew = const Duration(minutes: 9);
    await front(t, web(102, '第二条 - 抖音'));
    expect(named('cover'), isEmpty);
    skew = const Duration(minutes: 10, seconds: 5);
    await tick(t);
    expect(named('cover'), isEmpty, reason: '这一条还没看完，先等等');
    await front(t, web(102, '第三条 - 抖音'));
    expect(find.text('刚才值吗？'), findsOneWidget);
    await t.tap(find.text('不值'));
    await settle(t);
    expect(named('uncover').single.arguments, {'minimize': 102, 'back': 0, 'stay': false});
  });

  scenario('还是进去以后做了 5 小时别的，回来不问旧账，重新走换路页', (t) async {
    final dy = web(102, '今天的晚霞 - 抖音');
    await front(t, dy);
    await t.tap(find.text('还是进去'));
    await settle(t);
    await front(t, wordWin);
    skew = const Duration(hours: 5);
    await tick(t);
    await front(t, dy);
    expect(find.text('刚才值吗？'), findsNothing);
    expect(find.byType(RoadFlowPage), findsOneWidget);
  });

  scenario('只写 2 分钟：去自己的 Word 里写，用满 2 分钟也记上', (t) async {
    await front(t, biliWin);
    await t.tap(find.textContaining('· 改'));
    await settle(t);
    await t.tap(find.text(Roads.NAMES[Roads.AVOID]!));
    await settle(t);
    await t.tap(find.text('开始'));
    await settle(t);
    await leaveTo(t, wordWin);
    expect(Win.me.covering, isFalse);
    expect(hits(), isEmpty);
    for (var i = 0; i < 121; i++) {
      skew += const Duration(seconds: 1);
      _tickCb!(_NoTimer());
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(hits().map((h) => h.r), ['new']);
  });

  scenario('盖着的时候，时间不算在下面那个软件上', (t) async {
    await tick(t);
    await front(t, biliWin);
    snap = {...biliWin, 'own': true, 'hwnd': 999};
    for (var i = 0; i < 5; i++) {
      skew += const Duration(seconds: 1);
      await tick(t);
    }
    final data = jsonDecode(await Win.me.call('data', null) as String) as Map;
    expect((data['apps'] as Map).values.cast<Map>().fold<int>(0, (a, m) => a + ((m['bili'] ?? 0) as int)), lessThanOrEqualTo(1));
  });

  scenario('自己在本我里开的那页上面又盖了一页：各收各的', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'read'}));
    await Win.me.call('roadsDo', jsonEncode({'op': 'start', 'road': 'bored'}));
    await settle(t);
    final mine = RoadFlowPage.current;
    if (mine == null) return; // 这个版本没有这个入口
    await front(t, biliWin);
    expect(Win.me.covering, isTrue);
    mine.leave();
    await settle(t);
    expect(Win.me.covering, isTrue);
    expect(find.byType(RoadFlowPage), findsOneWidget);
  });

  // ---------------- 电脑版这一轮修的 ----------------

  scenario('读网址时你已经换到 Word：不能把换路页盖到 Word 上', (t) async {
    await config({'packages': ['web']});
    whileUrl = () => snap = wordWin;
    await front(t, web(120, '一个认不出的网站'));
    expect(named('url'), hasLength(1));
    expect(named('cover'), isEmpty);
  });

  scenario('同一个分页从网课点到娱乐：马上出来，不用等到整分钟', (t) async {
    await front(t, web(121, '高等数学 第一讲_哔哩哔哩_bilibili'));
    expect(named('cover'), isEmpty);
    await front(t, web(121, '猫咪合集笑死我了_哔哩哔哩_bilibili'));
    expect(named('cover'), hasLength(1));
  });

  scenario('锁机页开着时按 Alt+F4：收掉', (t) async {
    await config({'session': session(start: nowMs() - 1000, end: nowMs() + 3600000)});
    await front(t, biliWin);
    await native('close');
    await settle(t);
    expect(Win.me.covering, isFalse);
  });

  scenario('只用键盘：Tab 选到按钮，回车按它，不会被当成「开始」', (t) async {
    await front(t, biliWin);
    Future<void> tabTo(String label) async {
      for (var i = 0; i < 20; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
        final c = FocusManager.instance.primaryFocus?.context;
        if (c != null && find.descendant(of: find.byElementPredicate((e) => e == c), matching: find.text(label)).evaluate().isNotEmpty) return;
      }
      fail('Tab 走不到「$label」');
    }

    await tabTo('还是进去');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(Win.me.covering, isFalse);
    expect(hits().map((h) => h.r), ['old']);
  });

  scenario('只用键盘：好点了吗也按得到', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'photo'}));
    await front(t, biliWin);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    for (var i = 0; i < 2 && find.text('好点了吗？').evaluate().isEmpty; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
    }
    expect(find.text('好点了吗？'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(Win.me.covering, isFalse);
    expect(hits().single.feel, greaterThanOrEqualTo(0));
  });

  scenario('只用键盘：第一下 Tab 就是主按钮，一个按钮只占一下', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'photo'}));
    await front(t, biliWin);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    bool on(String label) {
      final c = FocusManager.instance.primaryFocus?.context;
      return c != null && find.descendant(of: find.byElementPredicate((e) => e == c), matching: find.text(label)).evaluate().isNotEmpty;
    }

    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    expect(on('拍好了'), isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    expect(on('先不拍') && !on('拍好了'), isTrue);
  });

  scenario('纸上写了字按 Esc：字要存下来', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'read'}));
    await front(t, biliWin);
    await t.tap(find.textContaining('· 改'));
    await settle(t);
    await t.tap(find.text(Roads.NAMES[Roads.AVOID]!));
    await settle(t);
    await t.tap(find.text('开始'));
    await settle(t);
    await t.enterText(find.byType(TextField), '第一句写在这里');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    for (var i = 0; i < 20; i++) {
      await realWait(t, 20);
      await settle(t, 1);
    }
    expect(Win.me.covering, isFalse);
    final kept = base.listSync(recursive: true).whereType<File>().where((f) => f.path.contains('写的开头'));
    expect(kept.map((f) => f.readAsStringSync()).join(), contains('第一句写在这里'));
  });

  scenario('选的学习软件是网站：用满 2 分钟要记上', (t) async {
    await Win.me.call('roadsDo', jsonEncode({'op': 'app', 'pkg': 'zhihu', 'label': '知乎'}));
    await Win.me.call('roadsDo', jsonEncode({'op': 'habit', 'road': 'bored', 'k': 'app'}));
    await front(t, biliWin);
    await t.tap(find.text('打开知乎'));
    await settle(t);
    expect((named('uncover').single.arguments as Map)['minimize'], 100, reason: '刚才的窗口要收起来，不能挡住刚打开的');
    // 第一眼还是桌面后面的别的窗口
    await tick(t);
    await front(t, web(122, '某个回答 - 知乎'));
    for (var i = 0; i < 121; i++) {
      skew += const Duration(seconds: 1);
      _tickCb!(_NoTimer());
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(hits().map((h) => '${h.r}/${h.p}'), ['new/zhihu']);
  });

  scenario('电脑睡了一觉，「连续用了多久」从头算', (t) async {
    for (var i = 0; i < 50; i++) {
      skew += const Duration(seconds: 5);
      await tick(t);
    }
    expect(Win.me.roads.sig(Win.clock()).screen, greaterThan(0));
    skew += const Duration(hours: 2);
    await tick(t);
    expect(Win.me.roads.sig(Win.clock()).screen, 0);
  });

  scenario('自己放的书单独存文件，不进设置', (t) async {
    final book = '很长的一本书。' * 40;
    await Win.me.call('roadsDo', jsonEncode({'op': 'book', 'title': '书', 'text': book}));
    await settle(t);
    expect(Win.me.prefs.getString('win.book_text'), isNull);
    expect(jsonDecode(await Win.me.call('roadsDo', jsonEncode({'op': 'page'})) as String)['text'], contains('很长的一本书'));
    await Win.me.call('roadsDo', jsonEncode({'op': 'book', 'title': '', 'text': ''}));
  });

  scenario('演示时记日志也不写标题和网址', (t) async {
    Win.me.demo = true;
    addTearDown(() => Win.me.demo = false);
    await front(t, web(123, '我的私密搜索词_哔哩哔哩_bilibili'));
    final logs = base.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('log.txt'));
    final text = logs.map((f) => f.readAsStringSync()).join();
    expect(text, contains('bili'));
    expect(text, isNot(contains('私密搜索词')));
  });

  scenario('1366×768 开 150% 缩放：换路页的「开始」在屏幕里', (t) async {
    t.view.physicalSize = const Size(910, 512);
    await front(t, biliWin);
    final b = t.getRect(find.text('开始'));
    expect(b.bottom, lessThanOrEqualTo(512));
    expect(b.top, greaterThanOrEqualTo(0));
    expect(t.takeException(), isNull);
  });
  // ---------------- 5.1：当天的事、提醒、安心刷、删记录 ----------------

  String ymdOf(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  // 把表拨到明天上午 10 点：和几点跑测试无关，过了半夜也不翻日子
  DateTime tenAm() {
    final n = DateTime.now(), at = DateTime(n.year, n.month, n.day + 1, 10);
    skew = at.difference(n);
    return at;
  }

  Map<String, Object?> task(String id, String title, String at, {bool done = false, String cue = ''}) => {'id': id, 't': title, 'at': at, 'min': 5, 'cue': cue, 'done': done};
  Future<void> plan(DateTime day, List<Map<String, Object?>> tasks, {Map<String, Object?> more = const {}}) => config({
        'goal': {
          'days': [
            {'date': ymdOf(day), 'tasks': tasks}
          ]
        },
        ...more,
      });
  Future<void> ticks(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      skew += const Duration(seconds: 1);
      _tickCb!(_NoTimer());
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  List<String> notes() => [for (final c in named('notify')) '${(c.arguments as Map)['title']}'];

  scenario('换路页写着下一件和为什么出来；做完的不算下一件', (t) async {
    final now = tenAm();
    await plan(now, [task('a', '晨跑', '07:00', done: true), task('b', '背 10 个单词', '19:30')]);
    await front(t, biliWin);
    expect(find.text('下一件：19:30 背 10 个单词'), findsOneWidget);
    expect(find.textContaining('现在出来是因为：'), findsOneWidget);
  });

  scenario('刚专注完的就是那件：不再说「该做它了」', (t) async {
    final now = tenAm(), ms = DateTime.now().add(skew).millisecondsSinceEpoch;
    await config({
      'session': {'id': 's9', 'kind': 'focus', 'taskId': 'a', 'start': ms - 1200000, 'end': ms - 60000},
      'goal': {'days': [{'date': '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}', 'tasks': [task('a', '背单词', '09:55'), task('b', '写作业', '09:56')]}]},
    });
    await ticks(t, 40);
    expect(notes(), ['专注结束了', '该写作业了']);
  });

  scenario('盖着的时候开任务管理器、系统设置：让开', (t) async {
    await front(t, biliWin);
    expect(Win.me.covering, true);
    await leaveTo(t, win(7, r'C:\Windows\System32\Taskmgr.exe', '任务管理器'));
    expect(Win.me.covering, false);
  });

  scenario('新标签页不去读网址', (t) async {
    urlReply = 'https://www.bilibili.com';
    await front(t, web(300, '新标签页'));
    expect(named('url'), isEmpty);
    expect(Win.me.covering, false);
  });

  scenario('到点提醒：每件只发一次，做完的和过了半小时的不发，点了去专注', (t) async {
    final now = tenAm();
    await plan(now, [task('old', '早读', '08:00'), task('ok', '晨跑', '09:50', done: true), task('a', '背单词', '09:55', cue: '喝完水就做'), task('later', '写作业', '11:00')]);
    await ticks(t, 40);
    expect(notes(), ['该背单词了']);
    expect(named('notify').single.arguments, {'title': '该背单词了', 'text': '喝完水就做', 'route': 'focus:a'});
    expect((named('next').last.arguments as Map)['route'], 'focus:old', reason: '托盘点「下一件」也打开那一件');
    skew += const Duration(minutes: 60);
    await ticks(t, 40);
    expect(notes(), ['该背单词了', '该写作业了']);
    // 叫过了没做，挪到晚一点：到新的时间再叫一次
    await plan(now, [task('a', '背单词', '11:01', cue: '喝完水就做')]);
    await ticks(t, 40);
    expect(notes(), ['该背单词了', '该写作业了', '该背单词了']);
  });

  scenario('专注到点、番茄钟换段、救大脑到点都叫一声，只叫一次；本我就在眼前不叫', (t) async {
    int ms() => DateTime.now().add(skew).millisecondsSinceEpoch;
    await front(t, win(9, r'C:\x\notepad.exe', '记事本'));
    await config({'session': {'id': 'p', 'kind': 'focus', 'title': '背单词', 'start': ms() - 25 * 60000 + 5000, 'end': ms() + 30 * 60000, 'work': 25, 'rest': 5, 'rounds': 2}});
    expect(notes(), isEmpty);
    await ticks(t, 12);
    expect(notes(), ['第 1/2 轮完成了']);
    skew += const Duration(minutes: 5);
    await ticks(t, 5);
    expect(notes(), ['第 1/2 轮完成了', '回来专注：第 2/2 轮']);
    skew += const Duration(minutes: 25);
    await ticks(t, 5);
    expect(notes().last, '专注结束了');
    await config({'session': {'id': 'q', 'kind': 'save', 'start': ms() - 180000, 'end': ms() + 2000}});
    await ticks(t, 6);
    expect(notes().last, '好了');
    expect(notes().length, 4);
    expect((named('notify').last.arguments as Map)['route'], 'focus');
  });

  scenario('没有编号的事，点提醒还是去专注', (t) async {
    final now = tenAm();
    await plan(now, [
      {'t': '背单词', 'at': '09:55'}
    ]);
    await ticks(t, 40);
    expect((named('notify').single.arguments as Map)['route'], 'focusNew');
  });

  scenario('守住的门：点「改」换到松的路、停着的路，还是进不去', (t) async {
    // 测试里认成「无聊」
    Win.me.roads.edit((s) {
      s.road(Roads.BORED).stage = Roads.HOLD;
      s.road(Roads.AVOID).paused = true;
    });
    for (final to in [Roads.TIRED, Roads.AVOID]) {
      await front(t, biliWin);
      expect(find.text('还是进去'), findsNothing);
      await t.tap(find.textContaining('· 改'));
      await settle(t);
      await t.tap(find.text(Roads.NAMES[to]!));
      await settle(t);
      expect(Win.me.covering, isTrue, reason: '停着的路不能直接放行');
      expect(find.text('还是进去'), findsNothing);
      expect(find.text('这个时候，刷的软件打不开。'), findsOneWidget);
      // 下一次：学到的时段认成松的那条，门照样紧
      await leaveTo(t, wordWin);
      await front(t, biliWin);
      expect(Win.me.covering, isTrue);
      expect(find.text('还是进去'), findsNothing);
      await leaveTo(t, wordWin);
      Win.me.roads.edit((s) => s.fixes.clear());
    }
  });

  scenario('专注中、睡觉时间不发到点提醒', (t) async {
    final now = tenAm();
    await plan(now, [task('a', '背单词', '09:55')], more: {'session': session(start: now.millisecondsSinceEpoch - 1000, end: now.millisecondsSinceEpoch + 3600000)});
    await ticks(t, 20);
    expect(notes(), isEmpty);
    await plan(now, [task('a', '背单词', '09:55')], more: {
      'session': null,
      'profile': {'sleep': '09:00', 'wake': '12:00'}
    });
    await ticks(t, 20);
    expect(notes(), isEmpty);
  });

  scenario('习惯到点提醒：漏掉一些拍子也发得出', (t) async {
    final now = tenAm();
    await config({
      'remind': {
        'habits': [
          {'id': 'h', 'name': '喝水', 'time': '10:00', 'cue': ''}
        ]
      }
    });
    // 一拍要卡 3 秒（读网址慢），整分钟里只走得到 20 拍
    for (var i = 0; i < 19; i++) {
      skew += const Duration(seconds: 3);
      _tickCb!(_NoTimer());
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(Win.clock().minute, now.minute);
    expect(notes(), ['喝水']);
  });

  scenario('托盘菜单里写着下一件，做完就换下一件，& 写两个', (t) async {
    final now = tenAm();
    await plan(now, [task('a', '读 A&B', '19:30'), task('b', '写作业', '20:00')]);
    expect((named('next').last.arguments as Map)['text'], '19:30 读 A&&B');
    await plan(now, [task('a', '读 A&B', '19:30', done: true), task('b', '写作业', '20:00')]);
    expect((named('next').last.arguments as Map)['text'], '20:00 写作业');
    final n = named('next').length;
    await ticks(t, 30);
    expect(named('next'), hasLength(n), reason: '没变就不用再说');
    skew += const Duration(days: 1);
    await ticks(t, 12);
    expect((named('next').last.arguments as Map)['text'], '', reason: '到了第二天，昨天的事不留着');
  });

  scenario('安心刷结束后问值不值，答案记进记录里', (t) async {
    final ms = DateTime.now().millisecondsSinceEpoch;
    Win.me.roads.edit((s) => s.calms
      ..clear()
      ..add(Calm(ms - 3600000, ms - 60000)));
    await front(t, biliWin);
    expect(find.text('这段值吗？'), findsOneWidget);
    await t.tap(find.text('不值'));
    await settle(t);
    expect(Win.me.covering, isFalse);
    final log = (jsonDecode(await Win.me.call('roads', null) as String) as Map)['calmLog'] as List;
    expect((log.single as Map)['worth'], 0);
    Win.me.roads.edit((s) => s.calms.clear());
  });

  scenario('删除全部记录：用时、事件、拿起次数、日志、第一步都清掉，设置不动', (t) async {
    await config({
      'skipApps': ['zhihu']
    });
    await Win.me.call('roadsDo', jsonEncode({'op': 'first', 'text': '打开文档'}));
    Win.me.demo = true;
    addTearDown(() => Win.me.demo = false);
    await front(t, biliWin);
    Win.me.demo = false;
    await leaveTo(t, wordWin);
    skew += const Duration(minutes: 6);
    await tick(t); // 电脑睡过一次：算一次「回到电脑」
    await ticks(t, 5);
    expect(Win.me.roads.sig(Win.clock()).pickups30, greaterThan(0));
    File? logFile() => base.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('log.txt')).firstOrNull;
    expect(logFile(), isNotNull);
    await Win.me.call('roadsDo', jsonEncode({'op': 'clear'}));
    final data = jsonDecode(await Win.me.call('data', null) as String) as Map;
    expect([data['usage'], data['apps'], data['events'], data['analyses']], [{}, {}, [], []]);
    expect(Win.me.roads.sig(Win.clock()).pickups30, 0);
    expect(Win.me.roads.sig(Win.clock()).switches5, 0);
    expect(Win.me.roads.firstStep, isNull);
    expect(hits(), isEmpty);
    expect(logFile(), isNull);
    expect(Win.me.conf['skipApps'], ['zhihu']);
  });

  // ---------------- 睡眠、改时间、读不到网址、存不进去 ----------------

  scenario('听雨时电脑睡了两小时：醒来不能算听过了', (t) async {
    await front(t, biliWin);
    await t.tap(find.textContaining('· 改'));
    await settle(t);
    await t.tap(find.text(Roads.NAMES[Roads.TIRED]!));
    await settle(t);
    await t.tap(find.text('开始'));
    await settle(t);
    skew += const Duration(hours: 2);
    await settle(t);
    expect(find.text('听够了'), findsOneWidget);
    expect(hits(), isEmpty);
  });

  scenario('浏览器头一次读不到网址：过一会儿再读', (t) async {
    final w = web(130, '一个认不出的标题');
    await front(t, w);
    expect(Win.me.covering, isFalse);
    urlReply = 'https://www.douyin.com/video/1';
    await tick(t);
    expect(Win.me.covering, isTrue);
  });

  scenario('网址一直读不到：读三次就不再问', (t) async {
    await front(t, web(131, '另一个认不出的标题'));
    for (var i = 0; i < 8; i++) {
      await tick(t);
    }
    expect(named('url'), hasLength(3));
  });

  scenario('把时间往回拨：10 分钟的放行不会变长', (t) async {
    await front(t, biliWin);
    await t.tap(find.text('还是进去'));
    await settle(t);
    calls.clear();
    skew -= const Duration(hours: 3);
    await tick(t);
    await front(t, wordWin);
    await front(t, biliWin);
    expect(Win.me.covering, isTrue);
  });

  scenario('「文档」里存不进去：字复制好，告诉一声', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    // 在本该建文件夹的位置放一个文件，就建不出来了
    final dir = Directory('${base.path}/app\\本我');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    final block = File(dir.path)..writeAsStringSync('x');
    addTearDown(block.deleteSync);
    await front(t, biliWin);
    await t.tap(find.textContaining('· 改'));
    await settle(t);
    await t.tap(find.text(Roads.NAMES[Roads.AVOID]!));
    await settle(t);
    await t.tap(find.text('开始'));
    await settle(t);
    await t.enterText(find.byType(TextField), '这一句不能丢');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    for (var i = 0; i < 20; i++) {
      await realWait(t, 20);
      await settle(t, 1);
    }
    expect(copied, '这一句不能丢');
    expect(notes(), contains('刚写的没存进文件'));
  });

}
