// Windows 版：认软件和网站、整屏换路页的流程、雨声文件。
import 'dart:io';
import 'dart:typed_data';

import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/win/heal.dart';
import 'package:benwo/win/rain.dart';
import 'package:benwo/win/road_flow.dart';
import 'package:benwo/win/road_store.dart';
import 'package:benwo/win/sense.dart';
import 'package:benwo/win/watch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class Mem implements KV {
  final m = <String, String>{};
  @override
  String? get(String k) => m[k];
  @override
  Future<void> set(String k, String v) async => m[k] = v;
}

const chrome = r'C:\Program Files\Google\Chrome\Application\chrome.exe', edge = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';

void main() {
  group('认出在看什么', () {
    String at(String exe, String title, [String url = '']) {
      final s = judge(exe, title, url: url);
      return '${s.app}/${s.cat}';
    }

    test('浏览器：只看标题就能认的', () {
      expect(at(chrome, '哔哩哔哩 (゜-゜)つロ 干杯~-bilibili - Google Chrome'), 'bili/video');
      expect(at(chrome, '猫咪合集笑死我了_哔哩哔哩_bilibili - Google Chrome'), 'bili/video');
      expect(at(edge, '抖音-记录美好生活 - 个人 - Microsoft\u200b Edge'), 'douyin/shortvideo');
      expect(at(edge, '今天的晚霞 - 抖音 和另外 5 个页面 - 个人 - Microsoft\u200b Edge'), 'douyin/shortvideo');
      expect(at(edge, '猫咪合集笑死我了_哔哩哔哩_bilibili and 1 more page - Profile 1 - Microsoft\u200b Edge'), 'bili/video');
      expect(at(edge, '猫咪合集笑死我了_哔哩哔哩_bilibili - 陈同学 - Microsoft\u200b Edge'), 'bili/video');
      expect(at(chrome, 'Lo-fi beats - YouTube - Google Chrome - 陈同学'), 'youtube/video');
      expect(at(chrome, 'Lo-fi beats - YouTube - Google Chrome'), 'youtube/video');
      expect(at(chrome, '微博 – 随时随地发现新鲜事 - Google Chrome'), 'weibo/feed');
      expect(at(chrome, '宿舍好物 - 小红书 - Google Chrome'), 'xhs/feed');
      expect(at(chrome, '(3) 主页 / X - Google Chrome'), 'x/feed');
    });

    test('看课不拦', () {
      expect(at(chrome, '【高数上】第3讲 极限的定义_哔哩哔哩_bilibili - Google Chrome'), 'bili/study');
      expect(at(chrome, '英语四级听力技巧 零基础入门 - YouTube - Google Chrome'), 'youtube/study');
      expect(at(chrome, '搞笑英语课堂名场面_哔哩哔哩_bilibili - Google Chrome'), 'bili/video');
    });

    test('文档和搜索页开头带网站名不算；网课名字里只有「代数」也算看课', () {
      expect(at(chrome, '快手分析报告 - 腾讯文档 - Google Chrome'), 'web/other');
      expect(at(chrome, '小红书运营方案.docx - 金山文档 - Google Chrome'), 'web/other');
      expect(at(chrome, '微博是什么 - 百度搜索 - Google Chrome'), 'web/other');
      expect(at(chrome, '宋浩 线性代数 行列式_哔哩哔哩_bilibili - Google Chrome'), 'bili/study');
      expect(at(r'D:\Steam\steamapps\common\wallpaper_engine\ui32.exe', '壁纸'), 'exe:ui32.exe/other');
    });

    test('标题中间提到不算，搜索页不算', () {
      final s = judge(chrome, '怎么卸载抖音 - Google 搜索 - Google Chrome');
      expect((s.app, s.cat, s.ask), ('web', 'other', true));
      expect(at(chrome, '某篇文章 - Google Chrome', 'https://www.zhihu.com/question/1'), 'zhihu/feed');
      expect(at(chrome, '学校教务系统 - Google Chrome', 'jwxt.fjnu.edu.cn/login'), 'web/other');
      expect(at(chrome, '我的网盘', 'https://notbilibili.com/x'), 'web/other');
    });

    test('程序：认识的、游戏平台里的、自己加的、系统窗口', () {
      expect(at(r'D:\LeagueClient\LeagueClientUx.exe', 'League of Legends'), 'lol/game');
      expect(at(r'D:\Steam\steamapps\common\Stardew Valley\Stardew Valley.exe', 'Stardew Valley'), 'exe:stardew valley.exe/game');
      expect(at(r'C:\Windows\explorer.exe', '文件资源管理器'), '/other');
      expect(at(r'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE', '月报.docx - Word'), 'office/tool');
      final s = judge(r'C:\x\foo.exe', 'Foo', extra: {'foo.exe': '小游戏'});
      expect((s.app, s.label), ('exe:foo.exe', '小游戏'));
    });

    test('成人内容：浏览器里认出来', () {
      expect(judge(edge, 'xxx - Pornhub.com - Microsoft Edge').cat, 'adult');
      expect(judge(chrome, '扫黄打非：警方查处色情网站 - 新闻 - Google Chrome').cat, isNot('adult'));
    });
  });

  test('雨声：是能循环的 wav，头尾接得上、不爆音', () {
    final b = noiseWav('rain', seconds: 4, rate: 22050);
    final d = ByteData.sublistView(b);
    expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF');
    expect(b.length, 44 + 4 * 22050 * 4);
    var peak = 0, sum = 0.0;
    for (var i = 44; i < b.length; i += 2) {
      final v = d.getInt16(i, Endian.little).abs();
      if (v > peak) peak = v;
      sum += v;
    }
    expect(peak, lessThan(32700));
    expect(sum / (b.length / 2), greaterThan(300));
    expect((d.getInt16(44, Endian.little) - d.getInt16(b.length - 4, Endian.little)).abs(), lessThan(9000));
  });

  group('首页自己做的几件事', () {
    final t0 = DateTime(2026, 12, 7, 12);
    late Mem kv;
    late RoadStore st;
    setUp(() {
      kv = Mem();
      st = RoadStore(kv, reads: () => [
            {'c': 'a', 't': '短文', 'p': ['第一页', '第二页']}
          ]);
    });
    List<Hit> hits() => st.state.road(Roads.BORED).hits;
    String feel(int v, DateTime now) => st.apply({'op': 'feel', 'road': Roads.BORED, 'v': v}, now);

    test('did：记成自己走的，半小时里只算一次', () {
      expect(st.apply({'op': 'did', 'road': 'x'}, t0), '没有这条路。');
      expect(st.apply({'op': 'did', 'road': Roads.BORED}, t0), '');
      st.apply({'op': 'did', 'road': Roads.BORED}, t0.add(const Duration(minutes: 10)));
      expect(hits().map((h) => (h.r, h.p, h.t)), [(Roads.SELF, '', t0.millisecondsSinceEpoch)]);
    });

    test('feel：只记在 2 小时内走新路的那一次上', () {
      expect(feel(2, t0), '');
      st.apply({'op': 'did', 'road': Roads.BORED}, t0);
      feel(3, t0);
      feel(-1, t0);
      st.apply({'op': 'feel', 'road': Roads.BORED}, t0);
      expect(hits().single.feel, -1);
      feel(2, t0.add(const Duration(hours: 2)));
      expect(hits().single.feel, 2);
      feel(0, t0.add(const Duration(hours: 2, seconds: 1)));
      expect(hits().single.feel, 2);
      st.record(Roads.BORED, Roads.OLD, 'douyin', t0.add(const Duration(hours: 3)));
      feel(1, t0.add(const Duration(hours: 3)));
      expect(hits().map((h) => h.feel), [2, -1]);
    });

    test('page、turn：短文翻页；放了自己的书就翻自己的书', () {
      String page() => st.apply({'op': 'page'}, t0);
      expect(page(), '{"title":"短文　1/2","text":"第一页"}');
      expect(st.apply({'op': 'turn'}, t0), '');
      expect(page(), '{"title":"短文　2/2","text":"第二页"}');
      st.apply({'op': 'book', 'title': '书', 'text': '天很蓝。' * 100}, t0);
      st.apply({'op': 'turn'}, t0); // 还没看过就翻，也要翻自己的书
      expect(page(), startsWith('{"title":"书　2/'));
      expect(st.opt('at_short'), '1');
    });

    test('first：去掉空格，太短的不存', () {
      expect(st.apply({'op': 'first', 'text': '  打开文档  '}, t0), '');
      st.apply({'op': 'first', 'text': ' 写 '}, t0);
      expect(st.opt('firstStep'), '打开文档');
    });
  });

  group('整屏换路页', () {
    late RoadStore st;
    late DateTime now;
    setUp(() {
      Guard.testPlatform = 'win';
      RoadFlowPage.fast = true;
      st = RoadStore(Mem());
      now = DateTime.now();
      // 已经过了观察期，三条路都在「建立」
      st.edit((s) {
        s.started = now.subtract(const Duration(days: 5)).millisecondsSinceEpoch;
        for (final r in s.roads.values) {
          r.stage = 1;
        }
      });
      Win.me.reads = [
        {'c': 'a', 't': '短文', 'p': ['第一页的字', '第二页的字', '第三页的字']}
      ];
    });
    tearDown(() {
      Guard.testPlatform = null;
      RoadFlowPage.fast = false;
    });

    Future<void> open(WidgetTester t, Reach r, [Size size = const Size(1280, 800)]) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: const Text('底下')));
      final n = t.state<NavigatorState>(find.byType(Navigator));
      n.push(MaterialPageRoute<void>(builder: (_) => RoadFlowPage(reach: r, label: '哔哩哔哩')));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    testWidgets('无聊：呼气 → 开始 → 读一页 → 好点了吗 → 关掉', (t) async {
      final r = st.reach('bili', now)!;
      r.correct('bored', now);
      await open(t, r);
      if (find.text('现在是哪一种？').evaluate().isNotEmpty) {
        await t.tap(find.text('无聊'));
        await t.pump(const Duration(seconds: 1));
      }
      expect(find.text('开始'), findsOneWidget);
      expect(find.text('我来做事'), findsOneWidget);
      await t.tap(find.text('开始'));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('第一页的字'), findsOneWidget);
      await t.tap(find.text('下一页'));
      await t.pump(const Duration(seconds: 1));
      expect(r.did, isTrue);
      expect(find.text('第二页的字'), findsOneWidget);
      await t.tap(find.text('就读到这里'));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('好点了吗？'), findsOneWidget);
      await t.tap(find.text('好一点'));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('底下'), findsOneWidget);
      expect(st.state.road('bored').hits.last.r, 'new');
      expect(st.state.road('bored').hits.last.feel, 2);
      expect(t.takeException(), isNull);
    });

    testWidgets('直接离开记「离开」；还是进去记「旧路」', (t) async {
      var r = st.reach('bili', now)!;
      r.correct('bored', now);
      await open(t, r, const Size(1024, 700));
      if (find.text('现在是哪一种？').evaluate().isNotEmpty) await t.tap(find.text('无聊'));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('离开这里'));
      await t.pump(const Duration(seconds: 1));
      expect(st.state.road('bored').hits.last.r, 'left');
      r = st.reach('douyin', now.add(const Duration(minutes: 9)))!;
      r.correct('bored', now);
      await open(t, r);
      if (find.text('现在是哪一种？').evaluate().isNotEmpty) await t.tap(find.text('无聊'));
      await t.pump(const Duration(seconds: 1));
      await t.ensureVisible(find.text('还是进去'));
      await t.tap(find.text('还是进去'));
      await t.pump(const Duration(seconds: 1));
      expect(st.state.road('bored').hits.last.r, 'old');
      expect(st.isAllowed('douyin', DateTime.now()), isTrue);
    });

    testWidgets('躲事：灯下的纸能写字；小窗口也放得下', (t) async {
      final r = st.self('avoid');
      await open(t, r, const Size(460, 720));
      await t.pump(const Duration(seconds: 1));
      await t.enterText(find.byType(TextField), '今天先写第一句');
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('今天先写第一句'), findsOneWidget);
      expect(find.text('停在这里'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  });

  test('认得更准：饭店里番茄、笔记本电脑、创作后台、网易', () {
    Seen w(String t, [String u = '']) => judge(r'C:\\chrome.exe', '$t - Google Chrome', url: u);
    expect(w('这家饭店里番茄炒蛋绝了_哔哩哔哩_bilibili').cat, 'video');
    expect(w('TCP协议详解_哔哩哔哩_bilibili').cat, 'study');
    expect(w('学霸的一天 学习 vlog_哔哩哔哩_bilibili').cat, 'video');
    expect(w('新番里番推荐').cat, 'adult');
    expect(w('笔记本电脑开箱_哔哩哔哩_bilibili').cat, 'video');
    expect(w('考研笔记怎么记_哔哩哔哩_bilibili').cat, 'study');
    expect(w('学渣抄作业名场面 - 抖音', 'https://www.douyin.com/video/1').cat, 'shortvideo');
    expect(w('内容管理', 'https://creator.douyin.com/creator-micro/content').cat, 'tool');
    expect(w('投稿', 'https://member.bilibili.com/platform/upload').cat, 'tool');
    expect(w('收件箱', 'https://mail.163.com/js6/main.jsp').cat, 'other');
    expect(w('国内新闻', 'https://www.163.com/news/article/x.html').cat, 'news');
    expect(w('高数第一讲', 'https://open.163.com/newview/movie/x').cat, 'study');
  });

  test('设置文件写坏了，用备份顶上', () {
    final d = Directory.systemTemp.createTempSync('heal'), f = File('${d.path}/shared_preferences.json');
    addTearDown(() => d.deleteSync(recursive: true));
    expect(healIn(d.path), 'new');
    f.writeAsStringSync('{"flutter.a":1}');
    expect(healIn(d.path), 'kept');
    f.writeAsStringSync('{"flutter.a":');
    expect(healIn(d.path, onlyKeep: true), 'skip');
    expect(healIn(d.path), 'healed');
    expect(f.readAsStringSync(), '{"flutter.a":1}');
    expect(File('${d.path}/shared_preferences.bad').existsSync(), true);
  });
}
