// 照你的记录给一条能做的事：挑哪一条、什么时候不给、文案合不合规矩
import 'dart:convert';
import 'dart:io';

import 'package:benwo/core/advise.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/guard/guard.dart';
import 'package:flutter_test/flutter_test.dart';

final tips = jsonDecode(File('assets/tips.json').readAsStringSync()) as List;
final road = jsonDecode(File('assets/road_tips.json').readAsStringSync()) as Map;
final all = doTips(tips, road);

/// 第 slot 格、第 why 种原因伸手 n 次
List<List<int>> rhythm(int slot, int why, [int n = 9]) => [for (var i = 0; i < 12; i++) [for (var j = 0; j < 3; j++) i == slot && j == why ? n : 0]];
Map<String, RoadWeek> weeks({int stage = 1, int self = 3, int fresh = 3, int left = 0, int old = 1}) => {for (final r in adviceRoads) r: (stage: stage, self: self, fresh: fresh, left: left, old: old)};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => Guard.testPlatform = 'win');

  test('知识库里「能做」而且可靠程度强或中的，每条都有一句短的；短、不说教', () {
    final want = [for (final x in road['tips'] as List) if (const ['do', 'both'].contains(x['k']) && const ['强', '中'].contains(tips[x['i']]['e'])) x['i']];
    expect([for (final x in all) x.id], want);
    expect({for (final x in all) x.text}.length, all.length, reason: '没有两条一样的');
    for (final x in all) {
      expect(x.text.length, lessThanOrEqualTo(20), reason: x.text);
      expect(RegExp('别(?!人)|不要|又|！|应该|坚持').hasMatch(x.text), false, reason: x.text);
      expect(const ['强', '中'].contains(x.ev), true);
      expect(x.min, inInclusiveRange(5, 10));
    }
  });

  test('对着最常伸手的那一格和原因，说得出几点和为什么', () {
    final a = pickAdvice(all, rhythm: rhythm(11, 0), roads: weeks(), date: '2026-12-25')!;
    expect((a.road, a.slot, a.why, a.when, a.at), ('tired', 11, '你最常在 22 点到 24 点伸手，多半因为累。', '今晚试试', '22:00'));
    expect(a.tip.roads, contains('tired'));
    expect(a.tip.stages, contains('build'));
    final b = pickAdvice(all, rhythm: rhythm(7, 2), roads: weeks(), date: '2026-12-25')!;
    expect((b.road, b.when, b.at), ('avoid', '今天试试', '14:00'));
    expect(pickAdvice(all, rhythm: rhythm(0, 0), roads: weeks(), date: '2026-12-25')!.at, '23:30', reason: '半夜那一格放到睡前');
  });

  test('同样的记录结果一样；记录太少不给', () {
    Advice? f(String d) => pickAdvice(all, rhythm: rhythm(10, 1), roads: weeks(), date: d);
    expect(f('2026-12-25')!.tip.id, f('2026-12-25')!.tip.id);
    expect({for (var i = 0; i < 10; i++) f(addDays('2026-12-25', i))!.tip.id}.length, greaterThan(3));
    expect(pickAdvice(all, rhythm: rhythm(10, 1, 4), roads: weeks(), date: '2026-12-25'), null);
    expect(pickAdvice(all, rhythm: rhythmOf(null), roads: const {}, date: '2026-12-25'), null);
  });

  test('「删除全部记录」以后：以前那条不再说「你最常在几点」；原生没回话时先留着', () {
    final s = AppStore()..loaded = true, n = DateTime(2026, 12, 25, 9);
    expect(s.adviceToday(all, {'rhythm': rhythm(11, 0)}, now: n), isNotNull);
    expect(s.adviceToday(all, const {}, now: n), null);
    expect(s.advised, hasLength(1));
    expect(s.adviceToday(all, {'rhythm': [for (var i = 0; i < 12; i++) [0, 0, 0]]}, now: n), null);
    expect(s.advised, isEmpty);
  });

  test('白天不说睡前的，夜里不说看云', () {
    for (var i = 0; i < 60; i++) {
      final d = addDays('2026-12-01', i);
      expect(pickAdvice(all, rhythm: rhythm(7, 0), roads: weeks(), date: d)!.tip.fit, isNot(Fit.night));
      expect(pickAdvice(all, rhythm: rhythm(11, 0), roads: weeks(), date: d)!.tip.fit, isNot(Fit.day));
    }
  });

  test('走到后面的阶段，这周却进去的多：按「建立」挑', () {
    Advice f({required int old}) => pickAdvice(all, rhythm: rhythm(7, 2), roads: weeks(stage: 3, self: 1, fresh: 1, left: 1, old: old), date: '2026-12-25')!;
    expect(f(old: 1).tip.stages, contains('hold'));
    expect(f(old: 9).tip.stages, contains('build'));
  });

  test('一天一条，14 天内不重复，每条路、每个阶段、白天夜里都给得出来；关掉再打开也记得', () async {
    for (var why = 0; why < 3; why++) {
      for (final slot in [7, 11]) {
        for (var stage = 0; stage < 4; stage++) {
          final roads = {
            'rhythm': rhythm(slot, why),
            'roads': [for (final r in adviceRoads) {'id': r, 'stage': stage, 'week': {'self': 3, 'new': 2, 'left': 0, 'old': 1}}]
          };
          var s = AppStore()..loaded = true;
          final ids = <int>[];
          for (var i = 0; i < 40; i++) {
            final n = DateTime(2026, 12, 20 + i, 9), a = s.adviceToday(all, roads, now: n);
            expect(a, isNotNull, reason: '$why $slot $stage 第 $i 天');
            expect(ids.length > 13 ? ids.sublist(ids.length - 13) : ids, isNot(contains(a!.tip.id)));
            ids.add(a.tip.id);
            if (i % 10 == 5) {
              final b = AppStore()..loaded = true;
              await b.importBackup(s.exportBackup());
              s = b;
            }
            // 同一天再看：还是这一条，哪怕记录变了
            final again = s.adviceToday(all, {'rhythm': rhythm(3, (why + 1) % 3)}, now: n)!;
            expect((again.tip.id, again.why), (a.tip.id, a.why));
          }
        }
      }
    }
  });
}
