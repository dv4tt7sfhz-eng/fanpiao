// 「今天看了什么」：按时段摆开、发出去的字里没有 App 名字和不该写的，没有 AI 也能写，删除和备份跟着走。
import 'dart:convert';

import 'package:benwo/ai/diary.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/diary.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const day = '2026-12-26';
int at(int h, [int m = 0, int d = 26]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

final data = {
  'usage': {
    '2026122609': {'study': 1800, 'chat': 240},
    '2026122610': {'study': 1920},
    '2026122620': {'shortvideo': 2400, 'adult': 600, 'tool': 20},
    '2026122520': {'game': 3600},
  },
  'brainLog': [
    {'t': at(9, 5), 'label': '哔哩哔哩', 'doing': '在B站看线性代数网课', 'cat': 'study'},
    {'t': at(9, 40), 'label': '微信', 'doing': '在微信和同学聊天', 'cat': 'chat'},
    {'t': at(10, 5), 'label': '哔哩哔哩', 'doing': '在B站看线性代数网课', 'cat': 'study'},
    {'t': at(10, 9), 'label': '有道词典', 'doing': '在有道词典查单词', 'cat': 'study'},
    {'t': at(20, 5), 'label': '抖音', 'doing': '在抖音刷搞笑视频', 'cat': 'shortvideo'},
    {'t': at(20, 9), 'label': '浏览器', 'doing': '在看色情网站', 'cat': 'adult', 'action': 'lock'},
    {'t': at(20, 30), 'label': '支付宝', 'doing': '在支付宝看银行卡余额', 'cat': 'tool'},
    {'t': at(20, 5, 25), 'label': '游戏', 'doing': '在玩消消乐', 'cat': 'game'},
  ],
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('按时段摆开：分钟合起来，成人内容、聊天、付款都不写', () {
    final p = Diary.parts(data, day);
    expect(p.map((x) => x.name), ['早上', '晚上']);
    expect(p[0].cats, [('study', 62), ('chat', 4)]);
    expect(p[0].saw, ['看线性代数网课', '查单词']);
    expect(p[1].cats, [('shortvideo', 40)]);
    expect(p[1].saw, ['刷搞笑视频']);
    expect(Diary.parts(data, '2026-12-25').single.mins, '游戏 60 分钟');
    expect(Diary.parts({}, day), isEmpty);
    expect(Diary.parts({'usage': 'x', 'brainLog': 3}, day), isEmpty);
  });

  test('那一句话里只留动作，认不出来就不要', () {
    for (final (a, l, b) in [
      ('在抖音刷搞笑视频', '抖音', '刷搞笑视频'),
      ('在微信读书读三体', '微信读书', '读三体'),
      ('在B站看线性代数网课。', '哔哩哔哩', '看线性代数网课'),
      ('背单词', '有道', '背单词'),
      ('在桌面', '桌面', ''),
      ('在微信和妈妈聊天', '微信', ''),
      ('在银行输密码', '银行', ''),
      ('', '', ''),
    ]) {
      expect(Diary.clean(a, l), b, reason: a);
    }
  });

  test('发出去的字：没有 App 名字，做完的事在里面，复盘不在', () {
    final s = AppStore()
      ..focusLogs = [FocusLog(t: at(15), minutes: 25, kind: 'focus')]
      ..reviews = [DayReview(date: day, stuck: '和室友吵架了')];
    final x = Diary.outline(s, data, day);
    expect(x, '早上：学习 62 分钟，聊天 4 分钟。看线性代数网课、查单词\n晚上：短视频 40 分钟。刷搞笑视频\n专注了 25 分钟');
    for (final w in ['抖音', 'B站', '哔哩', '微信', '支付宝', '色情', '成人', '吵架']) {
      expect(x, isNot(contains(w)));
    }
  });

  test('想一想：看得多的是学的就问学的，刷的就问刷的，什么都没有也有一句', () {
    expect(Diary.question(data, day), contains('讲给室友听'));
    expect(Diary.question({'usage': {'2026122620': {'shortvideo': 2400}}}, day), contains('明天还想得起来'));
    expect(Diary.question({}, day), contains('最想记住'));
  });

  test('没有 AI 也写得出来，只说看见的', () async {
    final (x, msg) = await Diary.write(AppStore(), data, day);
    expect(msg, '');
    expect(x.ai, isFalse);
    expect(x.text, '早上主要在学习，62 分钟，看线性代数网课。晚上多半在刷短视频，40 分钟，刷搞笑视频。');
  });

  test('一天一篇，跟着备份走；换设备以后要重新问一次', () async {
    final s = AppStore()..diaryAsked = true;
    await s.saveDiary(DayDiary(date: '2026-12-25', text: '一'));
    await s.saveDiary(DayDiary(date: day, text: '二'));
    await s.saveDiary(DayDiary(date: '2026-12-25', text: '三'));
    expect(s.diaries.map((x) => x.text), ['二', '三']);
    final raw = s.exportBackup();
    expect((jsonDecode(raw)['data'] as Map).containsKey('diaryAsked'), isFalse);
    final b = AppStore()..goals = [];
    expect(await b.importBackup(raw), isNull);
    expect(b.diaryOf(day)?.text, '二');
    expect(b.diaryAsked, isFalse);
  });

  testWidgets('点一下写成日记，改了能存，删了能放回去', (t) async {
    t.view.physicalSize = const Size(1200, 2600);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Guard.testPlatform = 'android';
    addTearDown(() => Guard.testPlatform = null);
    final now = DateTime.now(), d = now.hour < 5 ? addDays(todayStr(), -1) : todayStr();
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('benwo/guard'), (c) async => c.method == 'data'
        ? jsonEncode({
            'usage': {'${d.replaceAll('-', '')}09': {'study': 1800}}
          })
        : null);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('benwo/guard'), null));
    final s = AppStore();
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: DiaryPage(store: s)));
    await t.pumpAndSettle();
    expect(find.text('学习 30 分钟'), findsOneWidget);
    await t.tap(find.text('写成日记'));
    await t.pumpAndSettle();
    expect(s.diaryOf(d)?.text, '早上主要在学习，30 分钟。');
    expect(find.textContaining('讲给室友听'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '矩阵就是一张表');
    await t.enterText(find.byType(TextField).first, '早上背了单词。');
    await t.pumpAndSettle();
    await t.tap(find.text('存好'));
    await t.pumpAndSettle();
    expect(s.diaryOf(d)?.text, '早上背了单词。');
    expect(s.diaryOf(d)?.think, '矩阵就是一张表');
    await t.tap(find.text('重写一篇'));
    await t.pumpAndSettle();
    expect(s.diaryOf(d)?.text, '早上主要在学习，30 分钟。');
    expect(s.diaryOf(d)?.think, '矩阵就是一张表', reason: '重写日记不能把自己答的弄没');
    await t.tap(find.text('放回原来的'));
    await t.pumpAndSettle();
    expect(s.diaryOf(d)?.text, '早上背了单词。');
  });
}
