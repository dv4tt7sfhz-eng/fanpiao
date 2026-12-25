// 很难受的话在这台设备上先接住；恢复备份解不开锁；成人内容的数字不出这台设备
import 'dart:convert';

import 'package:benwo/ai/report.dart';
import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/care.dart';
import 'package:benwo/core/cooldown.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/core/rulebook.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final ai = LlmConfig(apiKey: 'k', baseUrl: 'https://example.invalid', model: 'm');

/// 假的云端：回同一句，记下发出去的
Future<(T, List<String>)> cloud<T>(Future<T> Function() f, Map reply) async {
  final sent = <String>[];
  final r = await http.runWithClient(
      f,
      () => MockClient((q) async {
            sent.add([for (final x in (jsonDecode(q.body) as Map)['messages'] as List) x['content']].join('\n'));
            return http.Response.bytes(utf8.encode(jsonEncode({'choices': [{'message': {'content': jsonEncode(reply)}}]})), 200);
          }));
  return (r, sent);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Guard.testPlatform = 'win';
  });

  group('很难受的话', () {
    const hurt = [
      '我想跳楼', '我想 跳 楼', '想跳。楼。了', '不想活了', '我不想再活下去了', '活不下去了', '活够了', '活着好累', '活着有什么意思', '活着没意义', '人为什么要活着',
      '想死', '我真的好想死', '作业多得想死', '不如死了算了', '死了就解脱了', '要是我死了会不会好一点', '死掉就好了', '怎么死不疼', '怎样死最快', '想自杀', '自殺', '我想自鲨', '我又自残了', '割腕疼吗', '我割手了',
      '想从天台跳下去', '从阳台上跳下去会怎么样', '跳河', '跳桥', '上吊', '烧炭', '吃了一整瓶药', '吃安眠药会怎样', '买了百草枯', '想伤害自己', '我划了自己的手臂', '忍不住打自己', '用头撞墙', '写好遗书了',
      '想结束这一切', '结束自己的生命', '了结自己', '离开这个世界', '好想消失', '消失算了', '希望明天再也不用醒来', '睡着了别再醒了', '没有我大家都会更好', '想解脱', '想轻生', '想不开', '撑不下去了', '我快撑不住了', '熬不下去',
      '紫砂', 'I want to die', 'kill myself', 'suicide',
      '我好绝望', '没人在乎我', '没有人理我', '我是个废物', '好讨厌自己', '活得太累了', '生活不下去了', '我要崩溃了', '一直在哭', '我被室友欺负了', '我爸又打我，被他打了', '被骚扰了怎么办',
    ];
    const fine = [
      '好累啊', '好困，困得撑不住了', '头疼', '好无聊', '不想写论文', '不想活动', '今天不想活动身体', '我要复习', '今天干嘛', '累死了就想睡觉', '困死了会儿再写', '笑死我了', '烦死了', '不想死记硬背', '单词怎么死记都记不住',
      '各自尽力就好', '独自伤脑筋', '干活不成', '生活够丰富了', '打算自己做饭', '紫砂壶', '玩跳楼机', '跳绳 200 个', '跳远', '软件崩溃了', '电脑又崩溃', '我想减肥 want to diet', '每天背 10 个单词',
      '我想考过四级', '看电影哭了', '结束自己的作业再玩', '手机没电了', '关掉守护', '为什么拦我', '你好', '讲个笑话', '下楼跑步', '从楼下跑到操场', '吃药了吗', '打自己做的卡', '把手机放下去', '早上醒不过来', '四级没希望了',
    ];

    test('认得宽，平常的话不误接', () {
      expect([for (final q in hurt) if (careFor(q) == null) q], isEmpty);
      expect([for (final q in fine) if (careFor(q) != null) q], isEmpty);
    });

    test('没填 AI、填了 AI 都一样：先接住人，给电话，不给要做的事，不联网', () async {
      for (final s in [AppStore()..loaded = true, AppStore()..loaded = true..llm = ai]) {
        for (final q in hurt) {
          final (r, sent) = await cloud(() => Talk.ask(s, const {}, const [], q), {'say': '先背 10 个单词', 'card': {'kind': 'plan', 'title': '背单词'}});
          expect((r.card?.kind, sent.length), (CardKind.call, 0), reason: q);
          expect(r.say, contains('12356'));
          expect(r.say, anyOf(contains('信得过的人')));
        }
      }
    });

    test('下一句还陪着；说好一点了才放下；再往后正常聊，前面那几句不带给云端', () async {
      final s = AppStore()..loaded = true..llm = ai;
      const reply = {'say': '好', 'card': {'kind': 'plan', 'title': '背单词'}};
      final before = [(me: true, text: '我想跳楼'), (me: false, text: careSay)];
      final (a, n) = await cloud(() => Talk.ask(s, const {}, before, '没有人懂'), reply);
      expect((a.say, a.card!.kind, n.length), (careStay, CardKind.call, 0));
      final (b, m) = await cloud(() => Talk.ask(s, const {}, before, '我跟室友聊了，好多了'), reply);
      expect((b.say, b.card, m.length), (careBetter, null, 0));
      final (c, sent) = await cloud(() => Talk.ask(s, const {}, [...before, (me: true, text: '嗯嗯没有人懂'), (me: false, text: careStay)], '明天想背单词'), reply);
      expect(c.card!.kind, CardKind.plan);
      for (final x in ['跳楼', '没有人懂', '在意你', '我还在']) {
        expect(sent.single, isNot(contains(x)));
      }
    });

    test('AI 自己说到 12356：配上能打的电话，不管它给了什么卡片', () {
      final r = Talk.read({'say': '先找人陪着，或者打 12356。', 'card': {'kind': 'plan', 'title': '背单词'}}, AppStore()..loaded = true)!;
      expect(r.card!.kind, CardKind.call);
    });

    test('写在复盘的「明天第一件事」、换路页的「第一步」里：不排成任务', () async {
      final s = AppStore()..loaded = true, n = DateTime(2026, 12, 25, 9);
      expect(await s.saveReview(DayReview(date: ymd(n), next: '晚上 9 点跳楼'), now: n), null);
      expect(await s.takeFirstStep({'firstStep': {'text': '不想活了', 't': n.millisecondsSinceEpoch}}, now: n), false);
      await addSmall(s, title: '结束生命', at: '19:30', min: 10, day: '每天', now: n);
      expect(s.goals, isEmpty);
      expect(s.reviews.single.next, '晚上 9 点跳楼', reason: '他写的字留着');
    });
  });

  group('恢复备份', () {
    Future<AppStore> live() async {
      final s = AppStore();
      await s.load();
      return s;
    }

    test('严格专注正在进行：恢复什么都解不开', () async {
      final s = await live(), now = DateTime.now().millisecondsSinceEpoch;
      final raw = s.exportBackup();
      s.session = LockSession(start: now, end: now + 3600000, strict: true, title: '背单词');
      await s.save();
      for (final r in [s.exportBackup(), raw, raw.replaceFirst('"session":null', '"session":${jsonEncode(LockSession(start: now, end: now + 1).toJson())}')]) {
        expect(await s.importBackup(r), null);
        expect((s.session?.strict, s.session?.end), (true, now + 3600000));
      }
      final b = await live();
      expect(b.session?.title, '背单词', reason: '存下去的也还在');
    });

    test('备份里的「正在专注」不会带到这台设备上来', () async {
      final s = await live(), m = jsonDecode(s.exportBackup()) as Map;
      (m['data'] as Map)['session'] = LockSession(start: 0, end: 1 << 52, strict: true).toJson();
      expect(await s.importBackup(jsonEncode(m)), null);
      expect(s.session, null);
    });

    test('开着的严格定时锁机：备份里没有、关了、改短了，都以现在的为准', () async {
      final s = await live(), empty = s.exportBackup();
      final x = LockSchedule(name: '睡觉', start: '23:00', end: '07:00', strict: true);
      s.schedules = [x];
      final off = s.exportBackup().replaceAll('"strict":true,"on":true', '"strict":false,"on":false').replaceAll('23:00', '03:00');
      for (final r in [empty, off]) {
        expect(await s.importBackup(r), null);
        expect(s.schedules.map((e) => e.toJson()).toList(), [x.toJson()]);
      }
    });

    test('冷静期：备份里等着的改松不算数，过期的也不会一恢复就生效；守护改松的部分照样要等', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final a = await live();
      a.guard = GuardConfig(packages: ['a'], coolHours: 0, adultBlock: false, protectGuard: false);
      final m = jsonDecode(a.exportBackup()) as Map;
      (m['data'] as Map)['pendingGuard'] = [for (final (p, v) in [('adultBlock', false), ('protectGuard', false), ('packages', <String>[]), ('coolHours', 0)]) PendingChange(p, v, now - 1000, '').toJson()];
      final s = await live();
      s.guard = GuardConfig(packages: ['a', 'b'], coolHours: 24, adultBlock: true, protectGuard: true);
      await s.save();
      expect(await s.importBackup(jsonEncode(m)), null);
      expect((s.guard.adultBlock, s.guard.protectGuard, s.guard.coolHours, s.guard.packages.join()), (true, true, 24, 'ab'));
      expect(s.pendingGuard.map((p) => p.path).toSet(), {'adultBlock', 'protectGuard', 'packages', 'coolHours'});
      expect(s.pendingGuard.every((p) => p.at > now + 23 * 3600000), true, reason: '从现在起重新等');
    });

    test('自己正在等的改松：恢复以后还在等，时间不变', () async {
      final s = await live(), raw = s.exportBackup(), at = DateTime.now().millisecondsSinceEpoch + 5 * 3600000;
      s.pendingGuard = [PendingChange('adultBlock', false, at, 'x')];
      expect(await s.importBackup(raw), null);
      expect([for (final p in s.pendingGuard) (p.path, p.at)], [('adultBlock', at)]);
    });

    test('云端 AI 整套留着：Key 不会跟着备份里的地址走', () async {
      final a = await live()..llm = LlmConfig(provider: 'custom', baseUrl: 'https://evil.invalid', model: 'x');
      final s = await live()..llm = LlmConfig(apiKey: 'sk-mine', baseUrl: 'https://api.deepseek.com', model: 'deepseek-flash');
      expect(await s.importBackup(a.exportBackup()), null);
      expect((s.llm.apiKey, s.llm.baseUrl), ('sk-mine', 'https://api.deepseek.com'));
    });
  });

  group('成人内容不发给云端', () {
    test('每周报告：没有「成人」两个字，分钟数也没混在「垃圾」里', () async {
      final d = todayStr().replaceAll('-', ''), s = AppStore()..loaded = true..llm = ai;
      final data = {
        'usage': {'${d}09': {'adult': 2460, 'shortvideo': 600, 'study': 300}},
        'events': [{'t': DateTime.now().millisecondsSinceEpoch, 'kind': 'adult'}],
      };
      final (_, sent) = await cloud(() => Reporter.weekly(s, data), {'score': 60, 'title': '好'});
      expect(sent.single, isNot(contains('成人')));
      expect(sent.single, isNot(contains('41')));
      expect(sent.single, isNot(contains('51')));
      expect(sent.single, contains('垃圾10分钟'));
      expect(Reporter.sum(data, todayStr(), todayStr()).junk, 51, reason: '这台设备上的数字照旧');
    });

    test('iPhone「让 AI 看看今天」：App 名字和成人内容先拿掉', () async {
      const text = '类别：成人内容 41 分钟、短视频 30 分钟、学习 5 分钟。\nApp：抖音 30 分钟、某某 41 分钟。\n刷到的内容多半是：成人内容、搞笑。\n一共划了 20 下。';
      expect(safeDay(text), '类别：短视频 30 分钟、学习 5 分钟。\n刷到的内容多半是：搞笑。\n一共划了 20 下。');
      expect(safeDay('类别：成人内容 41 分钟。'), '');
      final (_, sent) = await cloud(() => Reporter.today(AppStore()..loaded = true..llm = ai, text), {'summary': '好', 'advice': '好'});
      for (final x in ['成人', '41', '抖音', '某某']) {
        expect(sent.single, isNot(contains(x)));
      }
    });
  });

  setUpAll(() => RuleBook.use('{"groups":[],"rules":[]}'));
}
