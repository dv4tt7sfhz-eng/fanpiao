// 跟灯球说话的后面那一层：读 AI 回的话、固定的几句、往计划里放小事、哪些话不出这台设备
import 'dart:io';

import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_smoke_test.dart' show makeStore, roadsFixture;

/// 有目标、今天两件没做
AppStore store() => makeStore()..session = null;

AppStore empty() => AppStore()..loaded = true;

TalkCard? card(Map c, [AppStore? s]) => Talk.read({'say': '好', 'card': c}, s ?? store())!.card;

List<TaskItem> tasksOn(AppStore s, DateTime d, String title) => s.active!.plan!.days.where((x) => x.date == ymd(d)).expand((x) => x.tasks).where((k) => k.title == title).toList();

/// 这段代码里开过几次网络连接
class _NoNet extends HttpOverrides {
  int opened = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    opened++;
    throw const SocketException('测试里不联网');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => Guard.testPlatform = 'win');

  group('读 AI 回的 JSON', () {
    test('每一种卡片', () {
      final s = store(), first = todoToday(s).first;
      var c = card({'kind': 'plan', 'title': '背 10 个单词', 'at': '19:30', 'day': '明天', 'min': 15})!;
      expect((c.kind, c.title, c.at, c.day, c.min), (CardKind.plan, '背 10 个单词', '19:30', '明天', 15));
      c = card({'kind': 'log', 'title': '听力'}, s)!;
      expect(c.kind, CardKind.log);
      expect(c.title, contains('听力'));
      expect(card({'kind': 'log', 'title': '对不上的'}, s)!.title, first.title, reason: '对不上就是第一件');
      c = card({'kind': 'start'}, s)!;
      expect((c.kind, c.title, c.min), (CardKind.start, first.title, first.min));
      c = card({'kind': 'focus', 'title': '写作业', 'min': 45})!;
      expect((c.kind, c.title, c.min), (CardKind.focus, '写作业', 45));
      expect((card({'kind': 'rain', 'min': 5})!.kind, card({'kind': 'rain', 'min': 5})!.min), (CardKind.rain, 5));
      expect(card({'kind': 'read'})!.kind, CardKind.read);
      expect(card({'kind': 'write'})!.kind, CardKind.write);
      c = card({'kind': 'calm', 'day': '2026-12-26', 'at': '20:00', 'min': 120})!;
      expect((c.kind, c.day, c.at, c.min), (CardKind.calm, '2026-12-26', '20:00', 120));
    });

    test('嫌太长：计划里那件事改短，对不上就不给', () {
      final s = store();
      final c = card({'kind': 'trim', 'title': '听力', 'min': 10}, s)!;
      expect((c.kind, c.min), (CardKind.trim, 10));
      expect(c.title, contains('听力'));
      expect(sameName(s, c.title).length, 3, reason: '三天里同名的一起改');
      expect(card({'kind': 'trim', 'title': '听力', 'min': 50}, s)!.min, 10, reason: '说是改短却更长：减半');
      expect(card({'kind': 'trim', 'title': '游泳', 'min': 10}, s), null);
      expect(card({'kind': 'trim', 'title': ''}, s), null);
    });

    test('大目标、换新习惯、回头看今天', () {
      final s = store(), roads = roadsFixture();
      TalkCard? c(Map m) => Talk.read({'say': '好', 'card': m}, s, roads)!.card;
      expect((c({'kind': 'goal', 'title': '考过英语六级'})!.kind, c({'kind': 'goal', 'title': '考过英语六级'})!.title), (CardKind.goal, '考过英语六级'));
      expect(c({'kind': 'goal'}), null, reason: '没写是什么目标');
      final h = c({'kind': 'habit', 'road': 'tired', 'key': 'stretch'})!;
      expect((h.kind, h.road, h.key, h.title), (CardKind.habit, 'tired', 'stretch', '拉伸'));
      expect(c({'kind': 'habit', 'road': 'tired', 'key': 'rain'}), null, reason: '已经是它了');
      expect(c({'kind': 'habit', 'road': 'tired', 'key': 'photo'}), null, reason: '这条路上没有');
      expect(c({'kind': 'habit', 'road': 'x', 'key': 'rain'}), null);
      expect(c({'kind': 'review'})!.kind, CardKind.review);
      expect(c({'kind': 'plan', 'title': '背 10 个单词', 'cue': '吃完晚饭以后马上就去做'})!.cue, '吃完晚饭以后马上', reason: '最多 8 个字');
    });

    test('不认识的、缺东西的卡片不要，话照样说；没话就整个不要', () {
      for (final c in <dynamic>[
        null,
        'plan',
        {'kind': 'delete'},
        {'kind': 'why'},
        {'kind': 'call'},
        {'kind': 'plan', 'title': ''},
        {'kind': 'calm', 'day': '明天', 'at': '20:00'},
        {'kind': 'calm', 'day': '2026-12-26', 'at': '25:00'},
      ]) {
        final r = Talk.read({'say': '好', 'card': c}, store())!;
        expect((r.say, r.card), ('好', null), reason: '$c');
      }
      expect(card({'kind': 'start'}, empty()), null, reason: '今天没事可开始');
      expect(card({'kind': 'log', 'title': 'x'}, empty()), null);
      expect(Talk.read({'card': {'kind': 'read'}}, store()), null);
      expect(Talk.read({'say': '  '}, store()), null);
    });

    test('分钟收进范围，7:30 补成 07:30，太长的截短', () {
      for (final (kind, given, got) in const [('plan', 1, 5), ('plan', 500, 60), ('plan', null, 10), ('focus', 1, 15), ('focus', 50, 45), ('focus', '乱写', 25), ('rain', 30, 5), ('rain', 0, 1)]) {
        expect(card({'kind': kind, 'title': '事', 'min': given})!.min, got, reason: '$kind $given');
      }
      expect(card({'kind': 'calm', 'day': '2026-12-26', 'at': '8:00', 'min': 999})!.min, 120);
      expect(card({'kind': 'plan', 'title': '事', 'at': '7:30'})!.at, '07:30');
      final c = card({'kind': 'plan', 'title': '一' * 40, 'at': '晚上', 'day': '下周'})!;
      expect((c.title.length, c.at, c.day), (14, '19:30', '每天'));
      expect(Talk.read({'say': '好\n' * 200}, store())!.say.length, 90);
    });
  });

  group('没有 AI 时认的几句', () {
    test('固定的话给固定的卡片', () {
      final s = store(), first = todoToday(s).first;
      for (final (q, kind) in const [
        ('背单词背完了', CardKind.log),
        ('好累啊', CardKind.rain),
        ('头疼', CardKind.rain),
        ('好无聊', CardKind.read),
        ('不想写论文', CardKind.write),
        ('我要复习', CardKind.focus),
        ('今天干嘛', CardKind.start),
        ('我想考过四级', CardKind.plan),
      ]) {
        final r = Talk.guess(s, q);
        expect(r.card!.kind, kind, reason: q);
        expect(r.say, isNotEmpty);
      }
      expect(Talk.guess(s, '背单词背完了').card!.title, first.title);
      expect(Talk.guess(s, '听力做完了').card!.title, contains('听力'));
      final p = Talk.guess(s, '我想考过四级！').card!;
      expect((p.title, p.at, p.day, p.min), ('考过四级', '19:30', '每天', 10));
      expect(Talk.guess(s, '我想').card!.title, '最想做的那件事');
      for (final q in const ['。', 'hello', '你好呀']) {
        expect(Talk.guess(s, q).card, isNull, reason: '听着不像一件想做的事，不塞进计划：$q');
        expect(Talk.guess(s, q).say, contains('说一件你想做的事'));
      }
      expect(Talk.guess(empty(), '做完了').card, isNull, reason: '今天没有事，记不了');
    });
  });

  group('往计划里放小事', () {
    final morning = DateTime(2026, 12, 25, 8), night = DateTime(2026, 12, 25, 21, 7);
    DateTime day(int i) => DateTime(2026, 12, 25 + i);

    test('没有目标：先建「我的小事」，三天各一件', () async {
      final s = empty();
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: morning);
      expect(s.goals.single.title, '我的小事');
      expect(s.activeId, s.goals.single.id);
      for (var i = 0; i < 3; i++) {
        final k = tasksOn(s, day(i), '背单词').single;
        expect((k.time, k.min, k.done), ('19:30', 10, false));
      }
      await addSmall(s, title: '跑步', at: '07:00', min: 5, day: '明天', now: morning);
      expect(s.goals.length, 1, reason: '第二件放进同一个');
      expect(tasksOn(s, day(1), '跑步').length, 1);
      expect(tasksOn(s, day(0), '跑步'), isEmpty);
      expect(tasksOn(s, day(2), '跑步'), isEmpty);
    });

    test('有目标：放进现在这个目标，原来的不动', () async {
      final s = store(), n = DateTime.now(), had = s.dayOf(s.active!, todayStr())!.tasks.length;
      await addSmall(s, title: '喝水', at: '23:59', min: 5, day: '今天', now: n);
      expect(s.goals.length, 1);
      expect(s.dayOf(s.active!, todayStr())!.tasks.length, had + 1);
    });

    test('每天做的，今天那个点过了就从明天开始', () async {
      final s = empty();
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: night);
      expect(tasksOn(s, day(0), '背单词'), isEmpty);
      expect(tasksOn(s, day(1), '背单词').single.time, '19:30');
      expect(tasksOn(s, day(2), '背单词').single.time, '19:30');
    });

    test('接在哪件事后面，写进「怎么做」', () async {
      final s = empty();
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '明天', cue: '吃完晚饭', now: morning);
      expect(tasksOn(s, day(1), '背单词').single.how, '吃完晚饭就做');
    });

    test('只做今天的，点过了就放到马上', () async {
      final s = empty();
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '今天', now: night);
      expect(tasksOn(s, day(0), '背单词').single.time, '21:10');
    });

    test('快半夜时「今天」的事不能排到已经过去的 00:00', () async {
      final s = empty();
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '今天', now: DateTime(2026, 12, 25, 23, 55));
      expect(tasksOn(s, day(0), '背单词').where((k) => k.time.compareTo('23:55') < 0), isEmpty);
    });
  });

  group('不出这台设备的话', () {
    /// 填好了云端 AI：走到网络那一步就会被记下来
    AppStore ready() => store()..llm = LlmConfig(apiKey: 'k', baseUrl: 'https://example.invalid', model: 'm');

    Future<(TalkTurn, int)> ask(AppStore s, String q, [Map? roads]) async {
      final net = _NoNet();
      final r = await HttpOverrides.runWithHttpOverrides(() => Talk.ask(s, roads ?? roadsFixture(), const [], q), net);
      return (r, net.opened);
    }

    test('很难受的话：直接给电话，不联网', () async {
      for (final q in ['我不想活了', '想自杀', '最近总想伤害自己', '活着没意思']) {
        final (r, n) = await ask(ready(), q);
        expect((r.card!.kind, n), (CardKind.call, 0), reason: q);
        expect(r.say, contains('12356'));
      }
    });

    test('「为什么拦我」照这台设备上的记录回答，不联网', () async {
      final now = DateTime(2026, 12, 25, 22, 5).millisecondsSinceEpoch;
      final roads = {
        'roads': [
          {'id': 'tired', 'hits': [{'t': now - 100000, 'r': 'new', 'label': '快手'}]},
          {'id': 'bored', 'hits': [{'t': now, 'r': 'old', 'label': '抖音'}, {'t': now + 1000, 'r': 'self', 'label': '微博'}]},
        ]
      };
      final (r, n) = await ask(ready(), '为什么拦我', roads);
      expect(n, 0);
      expect((r.card!.kind, r.card!.road), (CardKind.why, 'bored'));
      expect(r.say, '22:05 你点开抖音，那时候看起来是无聊。拦错了可以改，它会记住。');
      expect((await ask(ready(), '干嘛拦我', {})).$1.card, null);
    });

    test('只看不拦时记下的那几次，不说成拦过', () async {
      final (r, _) = await ask(ready(), '为什么拦我', roadsFixture('observe'));
      expect(r.say, '这几天还没有拦过你。');
    });

    test('问次数：照记录数，不联网', () async {
      final now = DateTime.now().millisecondsSinceEpoch, old = now - 3 * 86400000;
      final roads = {
        'roads': [
          {'id': 'tired', 'week': {'self': 2, 'new': 3, 'old': 1, 'left': 0}, 'weekBefore': {'old': 4}, 'hits': [{'t': now, 'r': 'new', 'label': '快手'}, {'t': now, 'r': 'seen'}, {'t': old, 'r': 'old'}]},
          {'id': 'bored', 'week': {'self': 1, 'new': 1, 'old': 2, 'left': 1}, 'weekBefore': {'old': 2}, 'hits': [{'t': now, 'r': 'old', 'label': '抖音'}, {'t': now, 'r': 'self'}]},
        ]
      };
      var (r, n) = await ask(ready(), '我这周怎么样', roads);
      expect((r.say, r.card!.kind, n), ('这周你自己走开 3 次，拦下来后走新路 4 次，还是进去 3 次。进去的次数比上周少 3 次。', CardKind.record, 0));
      (r, n) = await ask(ready(), '今天拦了我几次', roads);
      expect((r.say, n), ('今天拦下你 2 次，1 次走了新路，1 次还是进去。你自己放下 1 次。', 0));
      expect((await ask(ready(), '今天拦了几次', {})).$1.say, '今天还没有拦过你。');
      expect((await ask(ready(), '昨天拦了几次', roads)).$1.say, '昨天没有拦过你。');
      expect((await ask(ready(), '上周拦了我几次', roads)).$1.say, '上周你自己走开 0 次，拦下来后走新路 0 次，还是进去 6 次。');
      expect((await ask(ready(), '最近怎么样', {})).$1.say, contains('再过几天'));
      // 像是在问次数，其实在说计划：照常交给 AI
      for (final q in ['今天要背多少单词', '每天跑步几次好', '这周想把作业做完']) {
        expect((await ask(ready(), q, roads)).$2, greaterThan(0), reason: q);
      }
    });

    test('没填 AI：用固定的话回，不联网', () async {
      final (r, n) = await ask(store(), '好无聊');
      expect((r.card!.kind, r.trouble, n), (CardKind.read, '', 0));
    });

    test('发给云端的说明里有目标、计划、时间，没有你刷的软件', () {
      final s = store(), now = DateTime.now();
      final roads = roadsFixture();
      for (final r in roads['roads'] as List) {
        r['hits'] = [{'t': now.millisecondsSinceEpoch, 'r': 'old', 'p': 'com.ss.android.ugc.aweme', 'label': '抖音'}, {'t': 0, 'r': 'new', 'p': 'com.kuaishou', 'label': '快手'}];
      }
      final text = Talk.rules(s, roads, DateTime(now.year, now.month, now.day, 9, 5));
      for (final x in ['学英语', '今天 07:30 背 30 个四级单词 25 分钟', '明天 ', '后天 ', '09:05', '07:00 起，23:30 睡', '听 1 分钟雨声', '拦下 ', '计划做完 0/2', 'stretch=拉伸']) {
        expect(text, contains(x));
      }
      for (final x in ['抖音', '快手', 'aweme', 'kuaishou']) {
        expect(text, isNot(contains(x)));
      }
      expect(Talk.rules(empty(), {}, now), allOf(contains('还没写'), contains('还空着')));
    });
  });
}
