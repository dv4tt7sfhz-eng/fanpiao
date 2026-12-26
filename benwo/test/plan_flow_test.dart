// 「目标 → 每日任务 → 拦截 → 复盘 → 明天」这条线：每天固定、自动续上、推给原生的、第一步、复盘改变明天、哪些字不出这台设备
import 'dart:convert';

import 'package:benwo/ai/planner.dart';
import 'package:benwo/ai/report.dart';
import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/core/when.dart';
import 'package:benwo/guard/guard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final d0 = DateTime(2026, 12, 25, 9);

TaskItem plan(String title, {String time = '20:00', int min = 30, bool done = false}) => TaskItem(title: title, time: time, min: min, done: done);

/// 有目标，计划排了 now 起的三天，每天一件
AppStore store(DateTime now, {bool ai = false, String deadline = ''}) {
  final t = ymd(now);
  final g = Goal(title: '学英语', days: 7, deadline: deadline)
    ..plan = Plan(start: t, weeks: [for (var i = 0; i < 12; i++) WeekPlan(when: '第${i + 1}周', focus: '背单词', target: '300 个')], days: [for (var i = 0; i < 3; i++) DayPlan(addDays(t, i), [plan('原来第$i天')])]);
  return AppStore()
    ..loaded = true
    ..profile = Profile()
    ..goals = [g]
    ..activeId = g.id
    ..llm = ai ? LlmConfig(apiKey: 'k', baseUrl: 'https://example.invalid', model: 'm') : LlmConfig();
}

List<TaskItem> on(AppStore s, DateTime d) => s.dayOf(s.active!, ymd(d))?.tasks ?? [];
List<String> names(AppStore s, DateTime d) => [for (final k in on(s, d)) k.title];
DateTime after(int days, [int h = 9]) => DateTime(d0.year, d0.month, d0.day + days, h);

/// 假的云端：记下发出去的，回 reply(要排的日子)。返回 null 就是连不上
Future<(T, List<String>)> cloud<T>(Future<T> Function() f, Map? Function(List<String> days) reply) async {
  final sent = <String>[];
  final r = await http.runWithClient(
      f,
      () => MockClient((q) async {
            final m = jsonDecode(q.body) as Map, text = (m['messages'] as List).map((x) => x['content']).join('\n');
            sent.add(text);
            final line = RegExp('只安排这3天的详细任务：(.*)，内容').firstMatch(text)?.group(1) ?? '';
            final a = reply([for (final x in RegExp(r'\d{4}-\d{2}-\d{2}').allMatches(line)) x.group(0)!]);
            if (a == null) return http.Response('{}', 500);
            return http.Response.bytes(utf8.encode(jsonEncode({'choices': [{'message': {'content': jsonEncode(a)}}]})), 200);
          }));
  return (r, sent);
}

Map good(List<String> days) => {
      'days': [for (final d in days) {'date': d, 'tasks': [{'time': '19:00', 'min': 20, 'title': 'AI $d'}]}]
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'win';
  });

  group('存档', () {
    test('旧版本的数据：没有来源的当计划排的，没有每天固定，那几天算排过', () {
      final g = Goal.fromJson({
        'id': 'a', 'title': '学英语',
        'plan': {'by': 'ai', 'start': '2026-12-20', 'days': [{'date': '2026-12-25', 'tasks': [{'id': 'x', 'time': '19:30', 'title': '背单词', 'min': 10, 'done': true}]}]},
      });
      final d = g.plan!.days.single, k = d.tasks.single;
      expect((g.daily.length, d.by, k.src, k.from, k.cue, k.full, k.done), (0, 'plan', 'plan', '', '', 0, true));
    });

    test('新的字段存下去、备份、恢复都一样', () async {
      final s = store(d0);
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', cue: '吃完晚饭', now: d0);
      await s.takeFirstStep({'firstStep': {'text': '打开文档', 't': d0.millisecondsSinceEpoch}}, now: d0);
      s.rolledOn = '2026-12-25';
      final b = AppStore()..loaded = true;
      expect(await b.importBackup(s.exportBackup()), null);
      expect(b.active!.toJson(), s.active!.toJson());
      expect((b.rolledOn, b.stepAt), (s.rolledOn, s.stepAt));
      final x = b.active!.daily.single;
      expect((x.title, x.at, x.min, x.cue, x.src), ('背单词', '19:30', 10, '吃完晚饭', 'me'));
    });

    test('整份旧存档读得进来，再存一次也不丢', () async {
      SharedPreferences.setMockInitialValues({
        'benwo.data.v1': jsonEncode({'goals': [{'id': 'a', 'title': '学英语', 'plan': {'start': '2026-12-20', 'days': [{'date': '2026-12-25', 'tasks': [{'title': '背单词'}]}]}}], 'activeId': 'a'})
      });
      final s = AppStore();
      await s.load();
      expect((names(s, d0).join(), s.rolledOn, s.stepAt, s.advised.length), ('背单词', '', 0, 0));
      await s.save();
      final b = AppStore();
      await b.load();
      expect(b.active!.toJson(), s.active!.toJson());
    });
  });

  group('每天固定', () {
    test('没有目标、没有 AI：说一次，跨月跨年每天都在；没有计划可续，也不编模板', () async {
      final s = AppStore()..loaded = true;
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', cue: '吃完晚饭', now: d0);
      for (var i = 0; i < 40; i++) {
        await Planner.keepUp(s, now: after(i));
        for (var k = 0; k < 3; k++) {
          final x = on(s, after(i + k)).single;
          expect((x.title, x.time, x.min, x.src, x.how, x.cue), ('背单词', '19:30', 10, 'me', '吃完晚饭就做', '吃完晚饭'), reason: '第 $i 天');
        }
      }
      expect(on(s, DateTime(2027, 2, 1)), hasLength(1));
    });

    test('四天没打开再打开：补今天起的三天，打过的勾还在', () async {
      final s = store(d0);
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: d0);
      on(s, after(1)).last.done = true;
      expect(await Planner.keepUp(s, now: after(5)), true);
      expect(on(s, after(1)).last.done, true);
      expect(on(s, after(4)), isEmpty, reason: '过去了的不补');
      for (final i in [5, 6, 7]) {
        expect(names(s, after(i)), contains('背单词'));
      }
      expect(await Planner.keepUp(s, now: after(5, 20)), false, reason: '不缺就什么都不动');
    });

    test('再说一次是改时间；停掉以后今天起不排，做过的留着', () async {
      final s = store(d0), g = s.active!;
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: d0);
      await addSmall(s, title: '背单词', at: '21:00', min: 5, day: '每天', now: d0);
      expect(g.daily, hasLength(1));
      expect([for (final k in on(s, d0).where((k) => k.src == 'me')) (k.time, k.min)], [('21:00', 5)]);
      on(s, d0).last.done = true;
      s.dropDaily(g, g.daily.single, d0);
      await Planner.keepUp(s, now: after(1));
      expect(names(s, d0), contains('背单词'));
      expect(names(s, after(1)), isNot(contains('背单词')));
    });

    test('系统时间往后调再调回来：该有的还是有，不重复', () async {
      final s = store(d0), far = DateTime(2027, 6, 1, 9);
      await Planner.keepUp(s, now: far);
      await addSmall(s, title: '背单词', at: '07:00', min: 10, day: '每天', now: far);
      await Planner.keepUp(s, now: d0);
      expect(names(s, d0).where((x) => x == '背单词'), hasLength(1));
      await Planner.keepUp(s, now: far);
      expect(names(s, DateTime(2027, 6, 2)).where((x) => x == '背单词'), hasLength(1));
    });
  });

  group('自动续上', () {
    test('没有 AI：缺哪天用模板补哪天，已经有的一件不动', () async {
      final s = store(d0), had = on(s, after(1)).single;
      expect(await Planner.keepUp(s, now: d0), false);
      expect(await Planner.keepUp(s, now: after(1)), true);
      expect(identical(on(s, after(1)).single, had), true);
      expect(names(s, after(2)), ['原来第2天']);
      expect(on(s, after(3)), hasLength(3));
      expect(s.dayOf(s.active!, ymd(after(3)))!.by, 'tpl');
      expect(s.rolledOn, '', reason: '没问过 AI');
    });

    test('跨年：12 月 31 日打开，补到 1 月 2 日', () async {
      final s = store(DateTime(2026, 12, 29)), n = DateTime(2026, 12, 31, 23, 50);
      await Planner.keepUp(s, now: n);
      for (final d in [DateTime(2027, 1, 1), DateTime(2027, 1, 2)]) {
        expect(on(s, d), hasLength(3), reason: ymd(d));
      }
    });

    test('休息日是排过的，不会每次都去补', () async {
      final s = store(d0);
      s.active!.days = 5; // 周末休息；12 月 26、27 日是周末
      s.active!.plan!.days = [];
      expect(await Planner.keepUp(s, now: d0), true);
      expect(on(s, after(1)), isEmpty);
      expect(await Planner.keepUp(s, now: d0), false);
    });

    test('自己先往没排过的那天放了事：计划照样补上，自己的留着', () async {
      final s = store(d0);
      await addSmall(s, title: '去图书馆', at: '10:00', min: 60, day: '后天', now: after(1));
      expect(names(s, after(3)), ['去图书馆']);
      await Planner.keepUp(s, now: after(1));
      expect(names(s, after(3)).first, '去图书馆');
      expect(on(s, after(3)), hasLength(4));
    });

    test('过了截止日期就不再排', () async {
      final s = store(d0, deadline: '2026-12-28');
      await Planner.keepUp(s, now: after(2));
      expect(on(s, after(3)), hasLength(3));
      expect(on(s, after(4)), isEmpty);
      expect(await Planner.keepUp(s, now: after(9)), false);
    });

    test('有云端 AI：一天只问一次，只补缺的那天，长期安排不动', () async {
      final s = store(d0, ai: true), weeks = '${[for (final w in s.active!.plan!.weeks) w.target]}';
      final (_, sent) = await cloud(() async {
        for (final h in [7, 8, 9, 21]) {
          await Planner.keepUp(s, now: after(1, h));
        }
      }, (days) => {...good(days), 'summary': '换掉', 'weeks': [{'focus': 'x', 'target': 'y'}]});
      expect(sent, hasLength(1));
      expect(names(s, after(1)), ['原来第1天']);
      expect(names(s, after(3)), ['AI ${ymd(after(3))}']);
      final p = s.active!.plan!;
      expect((p.start, p.summary, '${[for (final w in p.weeks) w.target]}'), (ymd(d0), '', weeks));
      expect(s.rolledOn, ymd(after(1)));
    });

    test('AI 连不上：当天模板先顶着，不再问；第二天问成了，把顶着的换掉', () async {
      final s = store(d0, ai: true);
      final (_, bad) = await cloud(() async {
        await Planner.keepUp(s, now: after(1));
        await Planner.keepUp(s, now: after(1, 20));
      }, (_) => null);
      expect(bad, hasLength(1));
      expect(s.dayOf(s.active!, ymd(after(3)))!.by, 'tpl');
      await cloud(() => Planner.keepUp(s, now: after(2)), good);
      expect(names(s, after(3)), ['AI ${ymd(after(3))}']);
      expect(names(s, after(4)), ['AI ${ymd(after(4))}']);
      expect(names(s, after(2)), ['原来第2天']);
    });

    test('问过一次以后当天还缺：不再问，用模板', () async {
      final s = store(d0, ai: true)..rolledOn = ymd(after(1));
      final (_, sent) = await cloud(() => Planner.keepUp(s, now: after(1)), good);
      expect((sent.length, on(s, after(3)).length), (0, 3));
    });

    test('AI 漏写了一天：那天用模板，写了空的才是休息', () async {
      final s = store(d0, ai: true)..active!.plan!.days = [];
      await cloud(() => Planner.keepUp(s, now: d0), (d) => {'days': [{'date': d[0], 'tasks': []}, {'date': d[1], 'tasks': [{'title': '听力'}]}]});
      expect((names(s, d0).length, names(s, after(1)).join(), on(s, after(2)).length), (0, '听力', 3));
    });

    test('没有云端，手机上的本地大脑能用就用它', () async {
      Guard.testPlatform = 'android';
      const ch = MethodChannel('benwo/guard');
      final m = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
      addTearDown(() => m.setMockMethodCallHandler(ch, null));
      m.setMockMethodCallHandler(ch, (c) async => switch (c.method) {
            'brainStatus' => jsonEncode({'model': 'e4b', 'models': [{'id': 'e4b', 'downloaded': true}]}),
            'brainChat' => jsonEncode(good([ymd(after(3))])),
            _ => null,
          });
      final s = store(d0);
      await Planner.keepUp(s, now: after(1));
      expect(names(s, after(3)), ['AI ${ymd(after(3))}']);
    });

    test('自动问的和手点「排接下来3天」发出去的一字不差', () async {
      final s = store(d0, ai: true);
      s.reviews = [DayReview(date: ymd(d0), did: '心里话一', stuck: '心里话二', next: '心里话三')];
      final (_, auto) = await cloud(() => Planner.keepUp(s, now: after(1)), (_) => null);
      final (_, hand) = await cloud(() => Planner.rollNext(s, s.active!, '', now: after(1)), (_) => null);
      expect(auto, hand);
      expect(auto.single, isNot(contains('心里话')));
    });

    test('手点重新排：自己加的、每天固定的、打过勾的都留着', () async {
      final s = store(d0, ai: true);
      await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: d0);
      await addSmall(s, title: '取快递', at: '12:00', min: 10, day: '明天', now: d0);
      on(s, after(1)).first.done = true;
      await cloud(() => Planner.rollNext(s, s.active!, '', now: d0), good);
      expect(names(s, d0), ['AI ${ymd(d0)}', '背单词']);
      expect(names(s, after(1)), ['取快递', 'AI ${ymd(after(1))}', '背单词', '原来第1天']);
      expect(names(s, after(2)), ['AI ${ymd(after(2))}', '背单词']);
    });

    test('让 AI 调整今天：自己加的留着，不会出来两份', () async {
      final s = store(d0, ai: true);
      await addSmall(s, title: '取快递', at: '12:00', min: 10, day: '今天', now: d0);
      final (_, sent) = await cloud(() => Planner.adjustToday(s, s.active!, '晚上只有 30 分钟', now: d0), (_) => {'tasks': [{'time': '20:30', 'title': '听力', 'min': 30}]});
      expect(names(s, d0), ['取快递', '听力']);
      expect(sent.single, contains('留着不动，时间避开就行】12:00 取快递（10分钟）'));
    });
  });

  group('推给原生的', () {
    test('今天起三天：按时间排，跳过的不带，没定时间的在最后；旧字段还在', () async {
      final s = store(d0), l = on(s, d0);
      l
        ..add(TaskItem(title: '没定时间'))
        ..add(TaskItem(title: '跳过的', time: '08:00', skip: true))
        ..add(TaskItem(title: '早的', time: '08:30', min: 5, done: true));
      await addSmall(s, title: '背 10 个单词', at: '19:30', min: 10, day: '每天', cue: '吃完晚饭', now: d0);
      final m = jsonDecode(jsonEncode(s.goalSummary(now: d0))) as Map, days = m['days'] as List;
      expect([for (final d in days) d['date']], ['2026-12-25', '2026-12-26', '2026-12-27']);
      expect([for (final k in days[0]['tasks']) k['t']], ['早的', '背 10 个单词', '原来第0天', '没定时间']);
      final k = on(s, d0).last;
      expect(days[0]['tasks'][1], {'id': k.id, 't': '背 10 个单词', 'at': '19:30', 'min': 10, 'cue': '吃完晚饭', 'done': false, 'own': true});
      expect((days[0]['tasks'][0]['done'], days[0]['tasks'][3]['at']), (true, ''));
      expect((m['date'], m['todayDone'], m['todayTotal'], m['nextTask'], (m['tasks'] as List).length), ('2026-12-25', 1, 5, '19:30 背 10 个单词', 5));
      expect(m['behind'], false, reason: '没定时间的不算过了点');
      expect(s.goalSummary(now: after(0, 20))['behind'], true);
    });

    test('没有目标是空的；跨年的日子也对', () {
      expect((AppStore()..loaded = true).goalSummary(now: d0), isEmpty);
      final m = store(d0).goalSummary(now: DateTime(2026, 12, 31));
      expect([for (final d in m['days'] as List) d['date']], ['2026-12-31', '2027-01-01', '2027-01-02']);
      expect([for (final d in m['days'] as List) d['tasks']], everyElement(isEmpty));
    });
  });

  group('换路页写的第一步', () {
    Map step(String text, DateTime t) => {'firstStep': {'text': text, 't': t.millisecondsSinceEpoch}};

    test('放进今天，马上做，5 分钟；同一条只放一次', () async {
      final s = store(d0), n = DateTime(2026, 12, 25, 20, 3);
      expect(await s.takeFirstStep(step(' 打开文档 ', n), now: n), true);
      final k = on(s, n).last;
      expect((k.title, k.time, k.min, k.src), ('打开文档', '20:10', 5, 'road'));
      expect(await s.takeFirstStep(step('打开文档', n), now: n), false);
      final b = AppStore()..loaded = true;
      await b.importBackup(s.exportBackup());
      expect(await b.takeFirstStep(step('打开文档', n), now: n), false, reason: '关掉再打开也记得');
      expect(await s.takeFirstStep(step('写标题', n.add(const Duration(minutes: 1))), now: n), true);
      expect(names(s, n), ['原来第0天', '打开文档', '写标题']);
    });

    test('没有、格式不对、太久以前的都不放；没有目标也有地方放', () async {
      final s = AppStore()..loaded = true;
      for (final m in [{}, {'firstStep': '打开文档'}, {'firstStep': {'text': '打开文档'}}, {'firstStep': {'text': ' ', 't': 1}}, {'firstStep': null}, step('以前写的', d0.subtract(const Duration(days: 3)))]) {
        expect(await s.takeFirstStep(m, now: d0), false, reason: '$m');
      }
      expect(s.goals, isEmpty);
      expect(await s.takeFirstStep(step('打开文档', d0), now: d0), true);
      expect((s.active!.title, names(s, d0).join()), ('我的小事', '打开文档'));
    });
  });

  group('复盘改变明天', () {
    Future<TaskItem?> save(AppStore s, String next, {int mood = 3}) => s.saveReview(DayReview(date: ymd(d0), next: next, mood: mood), now: d0);

    test('认得出几点', () {
      const cases = {
        '7:30 背单词': ('07:30', '背单词', 20),
        '19:30去跑步': ('19:30', '去跑步', 20),
        '8 点背单词': ('08:00', '背单词', 20),
        '晚上九点半 看书': ('21:30', '看书', 20),
        '明天早上八点一刻去图书馆': ('08:15', '去图书馆', 20),
        '明早7点跑步': ('07:00', '跑步', 20),
        '下午3点20写论文': ('15:20', '写论文', 20),
        '下午两点，写论文': ('14:00', '写论文', 20),
        '3 点写作业': ('15:00', '写作业', 20),
        '中午十二点吃饭': ('12:00', '吃饭', 20),
        '晚上12点睡觉': ('23:59', '睡觉', 20),
        '背单词 8 点': ('08:00', '背单词', 20),
        '8 点到 9 点半 背单词': ('08:00', '背单词', 90),
        '晚上 8 点到 9 点背单词': ('20:00', '背单词', 60),
        '8点一起吃早饭': ('08:00', '一起吃早饭', 20),
        '8 点 30 个单词': ('08:00', '30 个单词', 20),
        '8点30分钟阅读': ('08:00', '30分钟阅读', 20),
        '二十点十五分关手机': ('20:15', '关手机', 20),
        '去上 8 点的课': ('08:00', '去上 8 点的课', 20),
        '8 点': ('08:00', '8 点', 20),
        '背单词': ('', '背单词', 20),
        '写三点感想': ('', '写三点感想', 20),
        '多学一点英语': ('', '多学一点英语', 20),
        '列 3 点提纲': ('', '列 3 点提纲', 20),
        '99:99 乱写': ('', '99:99 乱写', 20),
        '': ('', '', 20),
      };
      for (final e in cases.entries) {
        final r = readWhen(e.key);
        expect((r.at, r.title, r.min), e.value, reason: e.key);
      }
    });

    test('写了就进明天；再存一次是换掉；清空就拿走', () async {
      final s = store(d0);
      final k = (await save(s, '晚上九点半背单词'))!;
      expect((k.title, k.time, k.min, k.src), ('背单词', '21:30', 20, 'review'));
      await save(s, '先去图书馆');
      final l = on(s, after(1)).where((x) => x.src == 'review').toList();
      expect([for (final x in l) (x.title, x.time)], [('先去图书馆', '08:00')], reason: '没写几点：起床后 1 小时');
      expect(await save(s, ' '), null);
      expect(names(s, after(1)), ['原来第1天']);
      expect(s.reviews, hasLength(1));
    });

    test('没有目标也放得进去；第二天续计划时还在', () async {
      final s = AppStore()..loaded = true;
      await save(s, '8 点去图书馆');
      expect(names(s, after(1)), ['去图书馆']);
      final b = store(d0);
      b.active!.plan!.days.removeLast();
      await b.saveReview(DayReview(date: ymd(after(1)), next: '8 点去图书馆'), now: after(1));
      await Planner.keepUp(b, now: after(1));
      expect(names(b, after(2)), contains('去图书馆'));
      expect(on(b, after(2)), hasLength(4));
    });

    test('心情很低：明天计划排的减半，只减一次，最少 5 分钟；改回来就还原', () async {
      final s = store(d0), l = on(s, after(1))..add(plan('短的', min: 6));
      await addSmall(s, title: '自己加的', at: '10:00', min: 40, day: '明天', now: d0);
      List<int> mins() => [for (final k in l) k.min];
      await save(s, '', mood: 2);
      expect(mins(), [15, 5, 40]);
      expect((l[0].full, l[1].full, l[2].full), (30, 6, 0));
      await save(s, '', mood: 1);
      expect(mins(), [15, 5, 40]);
      expect(on(s, after(2)).single.min, 30, reason: '只减明天');
      await save(s, '', mood: 4);
      expect(mins(), [30, 6, 40]);
    });

    test('写复盘的时候明天还没排：后来补上的也减半', () async {
      final s = store(d0);
      s.active!.plan!.days.removeRange(1, 3);
      await save(s, '', mood: 1);
      await Planner.keepUp(s, now: d0);
      expect([for (final k in on(s, after(1))) k.min], [7, 5, 5]);
      expect([for (final k in on(s, after(2))) k.min], [15, 9, 6]);
    });
  });

  group('名字不出这台设备', () {
    const mine = '跟妈妈道歉', first = '打开那封信';
    Future<AppStore> full() async {
      final s = store(DateTime.now(), ai: true), n = DateTime.now(), y = n.subtract(const Duration(days: 1));
      await s.saveReview(DayReview(date: ymd(n), next: mine));
      await s.takeFirstStep({'firstStep': {'text': first, 't': n.millisecondsSinceEpoch}}, now: n);
      // 昨天也有：最近 7 天的完成情况里会数到
      s.dayFor(s.active!, ymd(y)).tasks.addAll([plan('昨天背单词', done: true), TaskItem(title: mine, src: 'review', done: true), TaskItem(title: first, src: 'road')]);
      return s;
    }

    void clean(String text) {
      expect(text, isNot(contains(mine)));
      expect(text, isNot(contains(first)));
    }

    test('光球的提示词只说有几件', () async {
      final r = Talk.rules(await full(), const {}, DateTime.now());
      clean(r);
      expect(r, contains('另有 2 件他自己写的小事'));
      expect(r, contains('计划做完 0/2'));
    });

    test('排计划、调整今天、每周报告', () async {
      final s = await full(), g = s.active!;
      final (_, sent) = await cloud(() async {
        await Planner.rollNext(s, g, '');
        await Planner.adjustToday(s, g, '晚上有事').catchError((_) => PlanResult('', false));
        await Reporter.weekly(s, {});
        await Reporter.today(s, '短视频 20 分钟');
      }, (_) => null);
      expect(sent, hasLength(4));
      sent.forEach(clean);
      expect(sent.first, contains('完成 1/1；完成了：昨天背单词；跳过或没做：无；另有 2 件他自己写的小事，做完 1 件'));
      expect(names(s, DateTime.now()), contains(first), reason: '重新排也不丢');
    });

    test('光球替你念出来的那句也不带名字；没交给云端的话，后面接着聊也不带出去', () async {
      final s = await full();
      on(s, DateTime.now()).removeWhere((k) => k.src == 'plan');
      final r = Talk.guess(s, '今天干嘛');
      clean(r.say);
      expect(r.card!.title, first);
      final (_, sent) = await cloud(
          () => Talk.ask(s, const {}, const [
                (me: true, text: '我不想活了'),
                (me: false, text: '听到你这么说，我很在意你。'),
                (me: true, text: '为什么拦我'),
                (me: false, text: '22:05 你点开抖音，那时候看起来是累了。'),
                (me: true, text: '我想背单词'),
                (me: false, text: '好，先背 5 个。'),
              ], '还有呢'),
          (_) => {'say': '好'});
      for (final x in ['不想活', '在意你', '为什么拦我', '抖音']) {
        expect(sent.single, isNot(contains(x)));
      }
      expect(sent.single, contains('他：我想背单词\n你：好，先背 5 个。'));
    });
  });

  test('上一小时：有类别照类别说，没有就说总数；太久以前的、没有分钟数的不算', () {
    Map one(Map a, [int ago = 30]) => {'analyses': [{'t': d0.millisecondsSinceEpoch - 999999999, 'junk': 1, 'good': 1}, {'t': d0.millisecondsSinceEpoch - ago * 60000, 'advice': ' 喝口水 ', ...a}]};
    String? text(Map a, [int ago = 30]) => Reporter.lastHour(one(a, ago), d0)?.text;
    expect(Reporter.lastHour(one({'junk': 25, 'good': 10}), d0), (text: '刷了 25 分钟，学习和阅读 10 分钟', advice: '喝口水'));
    expect(text({'junk': 25, 'good': 0, 'cats': {'chat': 3, 'shortvideo': 25, 'adult': 40, 'feed': 0}}), '短视频 25 分钟，聊天 3 分钟');
    expect(text({'junk': 0, 'good': 0}), '没有刷');
    expect(text({'junk': 25, 'good': 0}, 120), null);
    expect(text({'summary': '今天刷了 20 分钟'}), null, reason: 'iPhone 的是「看看今天」，不是上一小时');
    expect(Reporter.lastHour(const {}, d0), null);
  });
}
