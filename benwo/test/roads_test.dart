// 「三条路」判断程序的独立考题（照搬 RoadsTest.kt，名字一一对应），后面是 road_store.dart 的考题
// ignore_for_file: non_constant_identifier_names
import 'dart:convert';
import 'dart:math' show pow;

import 'package:benwo/win/road_store.dart';
import 'package:flutter_test/flutter_test.dart';

const tired = Roads.TIRED, bored = Roads.BORED, avoid = Roads.AVOID;
const observe = Roads.OBSERVE, build = Roads.BUILD, firm = Roads.FIRM, hold = Roads.HOLD;
const self = Roads.SELF, neu = Roads.NEW, left = Roads.LEFT, old = Roads.OLD, seen = Roads.SEEN;
const minute = Roads.MIN, hour = Roads.HOUR, day = Roads.DAY;

/// 2026-12-01 12:00 本地时间
final int t0 = DateTime(2026, 12, 1, 12).millisecondsSinceEpoch;

int at(int d, int h, [int m = 0]) => t0 + d * day + (h - 12) * hour + m * minute;
Sig sig(int h, [int m = 0, int sleep = 23 * 60, int wake = 390, int screen = 0, int study = 0, bool pending = false, int switches = 0, int pickups = 0]) =>
    Sig(h * 60 + m, sleep: sleep, wake: wake, screen: screen, study: study, pending: pending, switches5: switches, pickups30: pickups);
Sig sg(int h, {int m = 0, int sleep = 23 * 60, int wake = 390, int screen = 0, int study = 0, bool pending = false, int switches = 0, int pickups = 0}) =>
    sig(h, m, sleep, wake, screen, study, pending, switches, pickups);

RoadState state([int stage = build, int amount = 0]) {
  final s = RoadState();
  s.started = t0 - 10 * day;
  s.buildAt = t0 - 7 * day;
  for (final r in s.roads.values) {
    r.stage = stage;
    r.stageAt = t0 - 7 * day;
    r.amount = amount;
  }
  return s;
}

/// 直接往记录里塞：good 次做到（其中 self 次自己走），bad 次旧路，每条隔 1 小时
void fill(Road r, int from, int good, int selfN, int bad) {
  var t = from;
  void add(String x) {
    r.hits.add(Hit(t, x));
    t += hour;
  }

  for (var i = 0; i < bad; i++) {
    add(old);
  }
  for (var i = 0; i < good - selfN; i++) {
    add(neu);
  }
  for (var i = 0; i < selfN; i++) {
    add(self);
  }
}

Hit rec(RoadState s, String result, int now, [String road = tired]) => Roads.record(s, road, result, 'p', now);
void times(int n, void Function(int i) f) {
  for (var i = 0; i < n; i++) {
    f(i);
  }
}

List<String> results(RoadState s) => [for (final h in s.road(tired).hits) h.r];
int paused(RoadState s) => s.roads.values.where((r) => r.paused).length;

/// java.util.Random：30 天模拟要和安卓那边用同一串数
class JavaRandom {
  int _s;
  JavaRandom(int seed) : _s = (seed ^ 0x5DEECE66D) & ((1 << 48) - 1);
  int _next(int bits) {
    _s = (_s * 0x5DEECE66D + 0xB) & ((1 << 48) - 1);
    return (_s >> (48 - bits)).toSigned(32);
  }

  int nextInt(int bound) {
    var r = _next(31);
    final m = bound - 1;
    if (bound & m == 0) return (bound * r) >> 31;
    for (var u = r; (u - (r = u % bound) + m).toSigned(32) < 0; u = _next(31)) {}
    return r;
  }

  double nextDouble() => ((_next(26) << 27) + _next(27)) / (1 << 53);
  bool nextBoolean() => _next(1) != 0;
}

class MemKV implements KV {
  final Map<String, String> m = {};
  @override
  String? get(String k) => m[k];
  @override
  Future<void> set(String k, String v) async => m[k] = v;
}

void main() {
  // ================= 一、走哪条路 =================

  test('r1_yourCorrectionWinsOverEverything', () {
    final s = RoadState();
    final x = sg(23, m: 40, study: 120);
    Roads.correct(s, x, tired, bored);
    expect(Roads.recognise(s, x, t0).road, bored);
    expect(s.wrongs, 1);
  });

  test('r1_correctionSameAsGuessNotWrong_otherSituationUnaffected', () {
    final s = RoadState();
    Roads.correct(s, sg(15), bored, bored);
    expect(s.wrongs, 0);
    Roads.correct(s, sg(15), bored, avoid);
    expect(s.wrongs, 1);
    expect(Roads.recognise(s, sg(9), t0).road, bored);
    expect(Roads.recognise(s, sg(23, m: 40), t0).road, tired);
  });

  test('r2_sleepTimeAcrossMidnight', () {
    final s = RoadState();
    for (final x in [sg(23), sg(23, m: 59), sg(0), sg(6, m: 29)]) {
      final g = Roads.recognise(s, x, t0);
      expect(g.road, tired, reason: 'minute ${x.minute}');
      expect(g.unsure, isFalse);
    }
    expect(Roads.recognise(s, sg(22, m: 59), t0).road, bored);
    expect(Roads.recognise(s, sg(6, m: 30), t0).road, bored);
  });

  test('r2_sleepTimeAfterMidnight', () {
    final s = RoadState();
    expect(Roads.recognise(s, sg(0, m: 30, sleep: 60, wake: 480), t0).road, bored);
    expect(Roads.recognise(s, sg(1, sleep: 60, wake: 480), t0).road, tired);
  });

  test('r3_study89_90', () {
    final s = RoadState();
    expect(Roads.recognise(s, sg(15, study: 89), t0).road, bored);
    final g = Roads.recognise(s, sg(15, study: 90, pending: true, switches: 30), t0);
    expect(g.road, tired);
    expect(g.unsure, isFalse);
  });

  test('r4_screen44_45', () {
    final s = RoadState();
    expect(Roads.recognise(s, sg(15, screen: 44), t0).road, bored);
    final g = Roads.recognise(s, sg(15, screen: 45, pending: true, switches: 30), t0);
    expect(g.road, tired);
    expect(g.unsure, isFalse);
  });

  test('r5_fixedThresholds', () {
    final s = RoadState();
    Guess g(int sw, int pk) => Roads.recognise(s, sg(15, pending: true, switches: sw, pickups: pk), t0);
    expect(g(11, 9).unsure, isTrue);
    expect(g(11, 9).road, avoid);
    expect(g(12, 0).unsure, isFalse);
    expect(g(12, 0).road, avoid);
    expect(g(0, 10).unsure, isFalse);
    expect(g(0, 10).road, avoid);
  });

  test('r6_otherwiseBored', () {
    final g = Roads.recognise(RoadState(), sg(15, switches: 30, pickups: 30), t0);
    expect(g.road, bored);
    expect(g.unsure, isFalse);
  });

  RoadState baseState(double sw, double pk, int n) => RoadState()
    ..started = t0
    ..base[Roads.bucket(15 * 60)] = [sw, pk, n.toDouble()];

  test('r_many_personalAfter7DaysAnd40Records', () {
    final s = baseState(8, 6, 40);
    expect(Roads.limits(s, 900, t0 + 7 * day - hour), (12, 10));
    expect(Roads.limits(s, 900, t0 + 7 * day), (12, 9));
    expect(Roads.limits(baseState(8, 6, 39), 900, t0 + 8 * day), (12, 10));
    expect(Roads.limits(s, 9 * 60, t0 + 8 * day), (12, 10));
  });

  test('r_many_clamped', () {
    expect(Roads.limits(baseState(1, 1, 100), 900, t0 + 8 * day), (6, 5));
    expect(Roads.limits(baseState(40, 40, 100), 900, t0 + 8 * day), (24, 20));
    expect(Roads.limits(baseState(10, 8, 100), 900, t0 + 8 * day), (15, 12));
  });

  test('r_many_learnBaseAccumulates', () {
    final s = RoadState()..started = t0;
    times(40, (_) => Roads.learnBase(s, 900, 4, 4));
    expect(Roads.limits(s, 900, t0 + 8 * day), (6, 6));
  });

  // ================= 二、做多少 =================

  test('m_threeGoodInARowAddsOneStep', () {
    final s = state();
    rec(s, self, t0);
    rec(s, neu, t0 + hour);
    expect(s.road(tired).amount, 0);
    rec(s, left, t0 + 2 * hour);
    expect(s.road(tired).amount, 1);
  });

  test('m_canReachTopOfLadder', () {
    final s = state();
    times(12, (i) => rec(s, neu, t0 + i * hour));
    expect(s.road(tired).amount, 4, reason: '连续做到 12 次应到最高档 4');
  });

  test('m_oldHalvesAndResetsStreak', () {
    final s = state(build, 3);
    rec(s, neu, t0);
    rec(s, neu, t0 + hour);
    rec(s, old, t0 + 2 * hour);
    expect(s.road(tired).amount, 1);
    expect(s.road(tired).okRow, 0);
    rec(s, neu, t0 + 3 * hour);
    expect(s.road(tired).amount, 1);
  });

  test('m_fiveOldInARowSwap', () {
    final s = state();
    times(4, (i) => rec(s, old, t0 + i * hour));
    expect(s.road(tired).swap, isFalse);
    rec(s, old, t0 + 5 * hour);
    expect(s.road(tired).swap, isTrue);
  });

  test('m_goodInTheMiddleRestartsSwapCount', () {
    final s = state();
    times(4, (i) => rec(s, old, t0 + i * hour));
    rec(s, neu, t0 + 5 * hour);
    times(4, (i) => rec(s, old, t0 + (6 + i) * hour));
    expect(s.road(tired).swap, isFalse);
  });

  test('m_repeatedReachAndLeaveCountsOnce', () {
    final s = state();
    rec(s, left, t0);
    rec(s, left, t0 + minute);
    rec(s, left, t0 + 5 * minute - 1);
    expect(s.road(tired).hits.length, 1);
    expect(s.road(tired).okRow, 1);
    rec(s, left, t0 + 5 * minute);
    expect(s.road(tired).hits.length, 2);
  });

  test('m_leftThenOldBecomesOneOld', () {
    final s = state(build, 3);
    rec(s, left, t0);
    rec(s, old, t0 + 2 * minute);
    expect(results(s), [old]);
    expect(s.road(tired).amount, 1);
    expect(s.road(tired).okRow, 0);
  });

  // 那一次是「旧路」，它之前的 LEFT 不该让数量先加一档
  test('m_leftThenOldAfterTwoGoodSameAsPlainOld', () {
    final s = state(build, 1);
    rec(s, neu, t0);
    rec(s, neu, t0 + hour);
    rec(s, left, t0 + 2 * hour);
    rec(s, old, t0 + 2 * hour + minute);
    expect(s.road(tired).amount, 0, reason: '1 档走旧路应减半到 0');
  });

  test('m_leftThenOldKeepsOldStreakForSwap', () {
    final s = state();
    times(4, (i) => rec(s, old, t0 + i * hour));
    rec(s, left, t0 + 5 * hour);
    rec(s, old, t0 + 5 * hour + minute);
    expect(results(s).where((r) => r == old).length, 5);
    expect(s.road(tired).swap, isTrue, reason: '第 5 次连着走旧路应建议换');
  });

  test('m_newThenOldCountsBoth', () {
    final s = state();
    rec(s, neu, t0);
    rec(s, old, t0 + 2 * minute);
    expect(results(s), [neu, old]);
  });

  test('m_selfOncePerHalfHour', () {
    final s = state();
    rec(s, self, t0);
    rec(s, self, t0 + 29 * minute);
    expect(s.road(tired).hits.length, 1);
    rec(s, self, t0 + 30 * minute);
    expect(s.road(tired).hits.length, 2);
  });

  test('m_selfOncePerHalfHourEvenWithOtherHitBetween', () {
    final s = state();
    rec(s, self, t0);
    rec(s, neu, t0 + 10 * minute);
    rec(s, self, t0 + 20 * minute);
    expect(results(s).where((r) => r == self).length, 1, reason: '半小时里自己走只算一次');
  });

  test('m_observeAndPausedOnlyRecord', () {
    for (final p in [false, true]) {
      final s = state(p ? build : observe, 3);
      s.road(tired).paused = p;
      times(6, (i) => rec(s, old, t0 + i * hour));
      times(6, (i) => rec(s, neu, t0 + (10 + i) * hour));
      expect(s.road(tired).amount, 3);
      expect(s.road(tired).hits.length, 12);
      expect(s.road(tired).swap, isFalse);
    }
  });

  test('m_pausedRoadLeftThenOldDoesNotChangeAmount', () {
    final s = state(build, 3);
    s.road(tired).paused = true;
    rec(s, left, t0);
    rec(s, old, t0 + minute);
    expect(s.road(tired).amount, 3);
  });

  test('m_observeRoadLeftThenOldDoesNotSuggestSwap', () {
    final s = state(observe);
    times(5, (i) {
      rec(s, left, t0 + i * hour);
      rec(s, old, t0 + i * hour + minute);
    });
    expect(s.road(tired).swap, isFalse);
  });

  test('m_keepsAtMost240', () {
    final s = state();
    times(260, (i) => rec(s, neu, t0 + i * hour));
    expect(s.road(tired).hits.length, 240);
    expect(s.road(tired).hits.first.t, t0 + 20 * hour);
  });

  // ================= 三、门 =================

  test('g_observeThreeDaysThenBuildAllWithNotice', () {
    final s = RoadState();
    Roads.advance(s, t0);
    Roads.advance(s, t0 + 3 * day - 1);
    for (final id in Roads.ALL) {
      expect(s.road(id).stage, observe);
      expect(Roads.gate(s, id, t0 + 3 * day - 1), isNull);
    }
    expect(s.notice, '');
    Roads.advance(s, t0 + 3 * day);
    for (final id in Roads.ALL) {
      expect(s.road(id).stage, build);
    }
    expect(s.notice, isNotEmpty);
  });

  test('g_gateEnterAndAuto', () {
    for (final (stage, enter) in [(build, 0), (firm, 1), (hold, 2)]) {
      final s = state(stage);
      for (final id in Roads.ALL) {
        final g = Roads.gate(s, id, t0)!;
        expect(g.enter, enter);
        expect(g.auto, id == tired);
      }
    }
  });

  test('g_pausedAndCalmNoGate_resume', () {
    final s = state();
    s.road(tired).paused = true;
    expect(Roads.gate(s, tired, t0), isNull);
    Roads.resume(s, tired);
    expect(Roads.gate(s, tired, t0), isNotNull);
    s.calms.add(Calm(t0, t0 + hour));
    expect(Roads.gate(s, tired, t0), isNull);
    expect(Roads.gate(s, tired, t0 + hour), isNotNull);
  });

  Road only(int stage, int good, int selfN, int bad) {
    final r = Road(tired)
      ..stage = stage
      ..stageAt = t0;
    fill(r, t0 + hour, good, selfN, bad);
    return r;
  }

  test('g_buildToFirmBoundaries', () {
    final r = only(build, 7, 0, 3);
    expect(Roads.ready(r, t0 + 7 * day - hour), isFalse);
    expect(Roads.ready(r, t0 + 7 * day), isTrue);
    expect(Roads.ready(only(build, 9, 0, 0), t0 + 8 * day), isFalse);
    expect(Roads.ready(only(build, 6, 0, 4), t0 + 8 * day), isFalse);
  });

  test('g_buildToFirmIgnoresRecordsBeforeStage', () {
    final r = only(build, 5, 0, 0);
    fill(r, t0 - 2 * day, 10, 0, 0);
    r.hits.sort((a, b) => a.t.compareTo(b.t));
    expect(Roads.ready(r, t0 + 8 * day), isFalse);
  });

  test('g_firmToHoldBoundaries', () {
    expect(Roads.ready(only(firm, 16, 8, 4), t0 + 7 * day), isTrue);
    expect(Roads.ready(only(firm, 16, 8, 4), t0 + 7 * day - hour), isFalse);
    expect(Roads.ready(only(firm, 19, 10, 0), t0 + 8 * day), isFalse);
    expect(Roads.ready(only(firm, 15, 10, 5), t0 + 8 * day), isFalse);
    expect(Roads.ready(only(firm, 16, 7, 4), t0 + 8 * day), isFalse);
  });

  test('g_neverLoosens', () {
    for (final stage in [build, firm, hold]) {
      final s = state(stage);
      times(100, (i) {
        rec(s, old, t0 + i * hour);
        Roads.advance(s, t0 + i * hour);
      });
      expect(s.road(tired).stage, stage);
    }
  });

  test('g_onlyOneTighteningPerWeek', () {
    final s = state()..checked = true;
    for (final r in s.roads.values) {
      fill(r, t0 - 6 * day, 10, 0, 0);
    }
    int firms() => s.roads.values.where((r) => r.stage == firm).length;
    Roads.advance(s, t0);
    expect(firms(), 1);
    Roads.advance(s, t0);
    Roads.advance(s, t0 + 7 * day - 1);
    expect(firms(), 1);
    Roads.advance(s, t0 + 7 * day);
    expect(firms(), 2);
  });

  RoadState built() {
    final s = RoadState();
    Roads.advance(s, t0 - 3 * day);
    Roads.advance(s, t0);
    return s;
  }

  // 某一周里塞 n 条，其中 good 条做到
  void week(Road r, int weekStart, int good, int n) => fill(r, weekStart + hour, good, 0, n - good);

  test('g_day21_noProgressKeepsOnlyOne_checkedOnce', () {
    final s = built();
    for (final r in s.roads.values) {
      week(r, t0, 2, 8);
      week(r, t0 + 14 * day, 2, 8);
    }
    Roads.advance(s, t0 + 21 * day - 1);
    expect(paused(s), 0);
    s.notice = '';
    Roads.advance(s, t0 + 21 * day);
    expect(paused(s), 2);
    expect(s.notice, isNotEmpty);
    for (final id in Roads.ALL) {
      Roads.resume(s, id);
    }
    Roads.advance(s, t0 + 22 * day);
    expect(paused(s), 0);
  });

  test('g_day21_oneFirmPausesNothing', () {
    final s = built();
    s.road(avoid).stage = firm;
    Roads.advance(s, t0 + 21 * day);
    expect(paused(s), 0);
  });

  test('g_day21_oneImprovedPausesNothing', () {
    final s = built();
    week(s.road(bored), t0, 2, 8);
    week(s.road(bored), t0 + 14 * day, 6, 8);
    Roads.advance(s, t0 + 21 * day);
    expect(paused(s), 0);
  });

  test('g_improvedExactlyPointOne', () {
    for (var a = 0; a <= 9; a++) {
      final r = Road(tired);
      week(r, t0, a, 10);
      week(r, t0 + 14 * day, a + 1, 10);
      expect(Roads.improved(r, t0, t0 + 21 * day), isTrue, reason: '$a/10 → ${a + 1}/10 应算变好');
    }
  });

  // 规则补充：最近一周一次都没伸手，而头一周走过旧路 = 旧习惯安静了，算变好
  test('g_improvedWhenYouStoppedReaching', () {
    final r = Road(tired);
    week(r, t0, 2, 8);
    expect(Roads.improved(r, t0, t0 + 21 * day), isTrue);
    expect(Roads.improved(Road(bored), t0, t0 + 21 * day), isFalse, reason: '从来没有记录的，不算变好');
    final fine = Road(bored);
    week(fine, t0, 8, 8);
    expect(Roads.improved(fine, t0, t0 + 21 * day), isFalse, reason: '头一周就全做到，没有可变好的');
  });

  // ================= 四、对账 =================

  Road worthRoad(List<int> w) {
    final r = Road(tired);
    times(w.length, (i) => r.hits.add(Hit(t0 + i * hour, old, '', w[i])));
    return r;
  }

  test('w_fewerThanTwoSilent', () {
    expect(Roads.worthLine(worthRoad([])), '');
    expect(Roads.worthLine(worthRoad([0, -1, -1])), '');
    final r = worthRoad([0])..hits.add(Hit(t0, neu, '', 0));
    expect(Roads.worthLine(r), '');
  });

  test('w_lastFiveMajorityAndBadCount', () {
    final l = Roads.worthLine(worthRoad([2, 2, 2, 0, 0, 1, 1, 1]));
    expect(Roads.worth(worthRoad([2, 2, 2, 0, 0, 1, 1, 1])).n, 5);
    expect(l, isNot(contains('安心刷')));
    final good = Roads.worthLine(worthRoad([0, 0, 2, 2, 2, 2, 1]));
    expect(good, allOf(contains('4'), contains('安心刷')));
    final bad = Roads.worthLine(worthRoad([0, 0, 0, 1, 1]));
    expect(bad, allOf(contains('3'), contains('不值')));
  });

  test('w_noScoldingWords', () {
    for (var n = 2; n <= 5; n++) {
      for (var code = 0; code < pow(3, n); code++) {
        var c = code;
        final a = List.generate(n, (_) {
          final x = c % 3;
          c ~/= 3;
          return x;
        });
        final l = Roads.worthLine(worthRoad(a));
        for (final bad in ['别', '不要', '又']) {
          expect(l, isNot(contains(bad)));
        }
      }
    }
    expect(Roads.worthLine(worthRoad([2, 1])), '上 2 次进去，1 次你说值，其余一般。');
    expect(Roads.worthLine(worthRoad([2, 2, 2, 0, 0])), '上 5 次进去，3 次你说值，2 次不值。可以改成安心刷。');
  });

  // ================= 五、安心刷 =================

  String plan(RoadState s, int start, [int len = hour]) => Roads.planCalm(s, start, start + len, t0);

  test('c_ahead60Ok', () => expect(plan(RoadState(), t0 + 60 * minute), ''));

  test('c_ahead59Rejected', () {
    final s = RoadState();
    expect(plan(s, t0 + 59 * minute), isNotEmpty, reason: '提前 59 分钟应拒绝');
    expect(s.calms, isEmpty);
  });

  test('c_length120_121_andOrder', () {
    expect(plan(RoadState(), t0 + 2 * hour, 120 * minute), '');
    final s = RoadState();
    expect(plan(s, t0 + 2 * hour, 121 * minute), isNotEmpty);
    expect(plan(s, t0 + 2 * hour, 0), isNotEmpty);
    expect(plan(s, t0 + 2 * hour, -minute), isNotEmpty);
    expect(s.calms, isEmpty);
  });

  test('c_sevenDaysAndOnePerDay', () {
    expect(plan(RoadState(), t0 + 7 * day), '');
    expect(plan(RoadState(), t0 + 7 * day + minute), isNotEmpty);
    final s = RoadState();
    expect(plan(s, at(1, 9)), '');
    expect(plan(s, at(1, 20)), isNotEmpty);
    expect(plan(s, at(2, 0)), '');
    expect(s.calms.length, 2);
  });

  test('c_cancelOnlyBeforeStart', () {
    final s = RoadState();
    plan(s, t0 + 2 * hour);
    expect(Roads.cancelCalm(s, t0 + 2 * hour, t0 + 2 * hour), isFalse);
    expect(Roads.cancelCalm(s, t0 + 2 * hour, t0 + 2 * hour - 1), isTrue);
    expect(s.calms, isEmpty);
  });

  test('c_calmOverWindow', () {
    final s = RoadState();
    plan(s, t0 + 2 * hour);
    final end = t0 + 3 * hour;
    expect(Roads.calmOver(s, end - 1), isNull);
    expect(Roads.calmOver(s, end), isNotNull);
    expect(Roads.calmOver(s, end + 30 * minute - 1), isNotNull);
    expect(Roads.calmOver(s, end + 31 * minute), isNull);
    s.calms[0].asked = true;
    expect(Roads.calmOver(s, end + minute), isNull);
  });

  // ================= 六、七、八 =================

  test('s_softenTodayOnlyMinimum', () {
    final s = state(firm, 3);
    expect(Roads.soften(s, t0), isTrue);
    final g = Roads.gate(s, tired, t0)!;
    expect(g.amount, s.road(tired).h().ladder[0]);
    expect(g.enter, 1);
    expect(g.stage, firm);
    expect(Roads.gate(s, tired, t0 + day)!.amount, s.road(tired).h().ladder[3]);
  });

  test('s_softenTwicePerSevenDays', () {
    final s = state();
    expect(Roads.soften(s, at(0, 9)), isTrue);
    expect(Roads.soften(s, at(0, 20)), isTrue);
    expect(s.softDays.length, 1);
    expect(Roads.soften(s, at(1, 9)), isTrue);
    expect(Roads.soften(s, at(2, 9)), isFalse);
    expect(Roads.soften(s, at(6, 23)), isFalse);
    expect(Roads.soften(s, at(7, 9)), isTrue);
    expect(Roads.soften(s, at(7, 9) - 5 * day), isFalse);
  });

  test('s_movedResetsAmountKeepsStage', () {
    final s = state(hold, 3);
    Roads.moved(s);
    for (final r in s.roads.values) {
      expect(r.amount, 0);
      expect(r.stage, hold);
    }
  });

  test('s_workDoneThreeInARow', () {
    final s = RoadState();
    times(2, (_) => Roads.workDone(s, 'a', 900, false));
    expect(Roads.oftenWorks(s, 'a', 900), isFalse);
    Roads.workDone(s, 'a', 900, false);
    expect(Roads.oftenWorks(s, 'a', 900), isTrue);
    expect(Roads.oftenWorks(s, 'b', 900), isFalse);
    expect(Roads.oftenWorks(s, 'a', 540), isFalse);
    Roads.workDone(s, 'a', 900, true);
    expect(Roads.oftenWorks(s, 'a', 900), isFalse);
  });

  // ================= 九、存取 =================

  List<Object> dump(RoadState s) => [
        s.started, s.buildAt, s.tightenAt, s.checked, s.notice, s.guesses, s.wrongs,
        [
          for (final r in s.roads.values)
            [r.id, r.habit, r.stage, r.stageAt, r.amount, r.okRow, r.oldRow, r.paused, r.swap, [for (final h in r.hits) [h.t, h.r, h.p, h.worth, h.feel]]]
        ],
        [for (final c in s.calms) [c.start, c.end, c.asked]], [...s.softDays], s.fixes, s.base, s.works,
      ];

  RoadState parse(String j) => RoadState.of(jsonDecode(j) as Map);

  test('p_roundTripAllFields', () {
    final s = state(firm, 3)
      ..tightenAt = t0
      ..checked = true
      ..notice = '你好'
      ..guesses = 7
      ..wrongs = 2;
    final r = s.road(bored)
      ..habit = 'photo'
      ..okRow = 2
      ..oldRow = 4
      ..paused = true
      ..swap = true;
    r.hits.add(Hit(t0, old, 'com.x', 2, 0));
    s.calms.add(Calm(t0, t0 + hour, true));
    s.softDays.add(Roads.dayStart(t0));
    s.fixes['3_0_1'] = avoid;
    s.base[3] = [7.25, 3.5, 41.0];
    s.works['com.x@3'] = 3;
    expect(dump(parse(jsonEncode(s.json()))), dump(s));
  });

  test('p_badData_emptyStage99UnknownHabit', () {
    final e = RoadState.of({});
    for (final r in e.roads.values) {
      expect(r.stage, observe);
      expect(r.amount, 0);
    }
    final b = parse('{"roads":[{"id":"tired","stage":99,"habit":"nope","amount":99},{"id":"zzz"},5],"fixes":{"3_0_0":"zzz"}}');
    expect(b.road(tired).stage, hold);
    expect(b.road(tired).habit, 'rain');
    expect(b.road(tired).amount, 4);
    expect(b.roads.length, 3);
    expect(Roads.recognise(b, sg(15), t0).road, bored);
  });

  test('p_badData_nonNumericBaseKey', () => parse('{"base":{"abc":[1,2,3]}}'));

  test('p_badData_shortBaseArrayCanStillBeSaved', () => jsonEncode(parse('{"base":{"3":[]}}').json()));

  // ================= B 十个场景 =================

  test('scene01_2340LyingDownOpensShortVideo', () {
    final s = state();
    final g = Roads.recognise(s, sg(23, m: 40), at(0, 23, 40));
    expect(g.road, tired);
    expect(g.unsure, isFalse);
    expect(Roads.gate(s, g.road, at(0, 23, 40))!.auto, isTrue);
  });

  test('scene02_after95MinutesStudy', () {
    final g = Roads.recognise(RoadState(), sg(16, study: 95), t0);
    expect(g.road, tired);
    expect(g.unsure, isFalse);
  });

  test('scene03_idleAfternoon', () {
    final g = Roads.recognise(RoadState(), sg(15), t0);
    expect(g.road, bored);
    expect(g.unsure, isFalse);
  });

  test('scene04_homeworkDueAnd14Switches', () {
    final g = Roads.recognise(RoadState(), sg(20, pending: true, switches: 14), t0);
    expect(g.road, avoid);
    expect(g.unsure, isFalse);
  });

  test('scene05_pendingButQuietAsks', () {
    final g = Roads.recognise(RoadState(), sg(15, pending: true, switches: 2, pickups: 2), t0);
    expect(g.road, avoid);
    expect(g.unsure, isTrue);
  });

  test('scene06_wrongGuessFixedThenRight', () {
    final s = RoadState();
    final x = sg(15);
    Roads.correct(s, x, Roads.recognise(s, x, t0).road, avoid);
    final g = Roads.recognise(RoadState.of(s.json()), sg(15, m: 20), t0 + day);
    expect(g.road, avoid);
    expect(g.unsure, isFalse);
    expect(s.wrongs, 1);
  });

  test('scene07_threeReachesInFiveMinutes', () {
    final s = state();
    times(3, (i) => rec(s, left, t0 + i * 2 * minute));
    expect(s.road(tired).hits.length, 1);
  });

  test('scene08_leftThenBackIn2Minutes', () {
    final s = state();
    rec(s, left, t0);
    rec(s, old, t0 + 2 * minute);
    expect(results(s), [old]);
  });

  test('scene09_openDuringCalm', () {
    final s = state(hold);
    expect(plan(s, t0 + 2 * hour), '');
    for (final id in Roads.ALL) {
      expect(Roads.gate(s, id, t0 + 2 * hour + 10 * minute), isNull);
    }
  });

  test('scene10_holidayAtHome', () {
    final s = state(firm, 3);
    Roads.moved(s);
    for (final id in Roads.ALL) {
      final g = Roads.gate(s, id, t0)!;
      expect(g.stage, firm);
      expect(g.amount, s.road(id).h().ladder[0]);
    }
  });

  // ================= C 30 天模拟 =================

  // ok(day, rnd, 第几次) → 是否做到；selfShare(day) → 做到里自己走的比例
  RoadState simulate(String name, int seed, bool Function(int, JavaRandom, int) ok, double Function(int) selfShare) {
    final rnd = JavaRandom(seed);
    final s = RoadState();
    final count = [0, 0, 0];
    final stages = [0, 0, 0];
    final tightenings = <int>[];
    void check(int now, int d) {
      Roads.advance(s, now);
      times(3, (i) {
        final r = s.road(Roads.ALL[i]);
        expect(r.stage >= stages[i], isTrue, reason: '$name 第$d 天 阶段减小');
        if (r.stage > stages[i] && r.stage >= firm) tightenings.add(now);
        stages[i] = r.stage;
        expect(r.amount, inInclusiveRange(0, 4), reason: '$name 数量越界');
        if (d <= 3) expect(Roads.gate(s, r.id, now), isNull, reason: '$name 第$d 天出手了');
      });
    }

    printOnFailure('TABLE $name（阶段/数量，P=暂停）累 | 无聊 | 躲事');
    for (var d = 1; d <= 30; d++) {
      check(at(d - 1, 8), d);
      times(3, (i) {
        final id = Roads.ALL[i];
        final n = 4 + rnd.nextInt(3);
        for (var k = 0; k < n; k++) {
          final now = at(d - 1, 9, i * 7) + k * 2 * hour;
          final good = ok(d, rnd, count[i]++);
          final isSelf = rnd.nextDouble() < selfShare(d);
          final other = rnd.nextBoolean() ? neu : left;
          final active = Roads.gate(s, id, now) != null;
          final result = good && isSelf ? self : (!active ? seen : (good ? other : old));
          Roads.record(s, id, result, 'p', now);
          check(now, d);
        }
      });
      if (const [3, 7, 14, 21, 30].contains(d)) {
        printOnFailure('TABLE $name 第$d 天: ${s.roads.values.map((r) => '${Roads.STAGES[r.stage]}/${r.amount}${r.paused ? ' P' : ''}').join(' | ')}');
      }
    }
    for (var i = 1; i < tightenings.length; i++) {
      expect(tightenings[i] - tightenings[i - 1] >= 7 * day, isTrue, reason: '$name 7 天里收紧两次');
    }
    return s;
  }

  test('sim_steadilyImproving', () {
    final s = simulate('稳步变好', 11, (d, r, _) => r.nextDouble() < 0.40 + 0.55 * (d - 1) / 29.0, (d) => 0.1 + 0.6 * (d - 1) / 29.0);
    expect(s.checked, isTrue);
    expect(paused(s), 0);
  });

  test('sim_neverChanges', () {
    final s = simulate('一直25%', 22, (d, r, n) => n % 4 == 3, (_) => 0.2);
    expect(s.checked, isTrue);
    expect(paused(s), 2);
    expect(Roads.ALL.where((id) => Roads.gate(s, id, at(29, 22)) != null).length, 1);
  });

  test('sim_hardWorkerWithBadWeek', () {
    simulate('崩一周', 33, (d, r, _) => r.nextDouble() < (d >= 15 && d <= 21 ? 0.1 : 0.8), (_) => 0.5);
  });

  // ================= D 找漏洞 =================

  test('d_clockSetBackDoesNotSwallowRecords', () {
    final s = state();
    rec(s, left, t0);
    rec(s, left, t0 - day);
    expect(s.road(tired).hits.length, 2, reason: '相隔一天不是 5 分钟内');
  });

  test('d_clockSetBackOldDoesNotRewriteTomorrowsLeft', () {
    final s = state();
    rec(s, left, t0);
    rec(s, old, t0 - day);
    expect(results(s), [left, old]);
  });

  test('d_clockSetBackNeverLoosensStage', () {
    final s = state(firm);
    Roads.advance(s, t0);
    Roads.advance(s, t0 - 100 * day);
    for (final r in s.roads.values) {
      expect(r.stage, firm);
    }
  });

  test('d_calmAcrossMidnightThenNextDay', () {
    final s = RoadState();
    expect(plan(s, at(0, 23), 2 * hour), '');
    expect(Roads.calmNow(s, at(1, 0, 30)), isNotNull);
    final second = plan(s, at(1, 0, 0), 2 * hour);
    expect(second, isNotEmpty, reason: '同一夜不能再接一段');
    expect(s.calms.length, 1);
    expect(plan(s, at(1, 21), 2 * hour), '', reason: '第二天晚上可以');
  });

  test('d_advanceTwiceSameInstant', () {
    final s = RoadState();
    Roads.advance(s, t0);
    Roads.advance(s, t0 + 3 * day);
    final a = jsonEncode(s.json());
    Roads.advance(s, t0 + 3 * day);
    expect(jsonEncode(s.json()), a);
  });

  test('d_roadWithNoRecordsAndNoRecordsAtAll', () {
    final s = built();
    Roads.advance(s, t0 + 21 * day);
    // 规则补充：一共不到 10 次记录，看不出好坏，先不检查；攒够了再看
    expect(paused(s), 0);
    expect(s.checked, isFalse);
    for (final r in s.roads.values) {
      expect(r.stage, build);
    }
    week(s.road(tired), t0 + 22 * day, 2, 10);
    Roads.advance(s, t0 + 29 * day);
    expect(s.checked, isTrue, reason: '攒够 10 次以后补上这次检查');
  });

  test('d_full240CanStillReachHold', () {
    final s = state(firm)..checked = true;
    final r = s.road(tired);
    times(240, (i) => r.hits.add(Hit(t0 - 40 * day + i * hour, old)));
    times(20, (i) => rec(s, self, t0 + i * hour));
    Roads.advance(s, t0 + day);
    expect(r.hits.length, 240);
    expect(r.stage, hold);
  });

  // 每天伸手很多次的人：头 7 天的记录会被 240 上限挤掉，一直 60% 不该算变好
  test('d_heavyUserFlatRateIsNotImprovedAfterCap', () {
    final s = built();
    final r = s.road(tired);
    var n = 0;
    for (var d = 0; d < 21; d++) {
      for (var k = 0; k < 20; k++) {
        rec(s, n++ % 5 < 3 ? neu : old, t0 + d * day + k * 30 * minute);
        s.tightenAt = t0 + d * day; // 只看「变好」，不让它进下一阶段
        Roads.advance(s, t0 + d * day + k * 30 * minute);
      }
    }
    expect(Roads.improved(r, s.buildAt, t0 + 21 * day), isFalse, reason: '一直 60% 却算变好');
  });

  test('d_leftOldLeftOldWithinFiveMinutes', () {
    final s = state(build, 3);
    times(4, (i) => rec(s, i % 2 == 0 ? left : old, t0 + i * minute));
    printOnFailure('HOLE 4分钟内 走开/进去×2: ${results(s)} amount=${s.road(tired).amount} oldRow=${s.road(tired).oldRow}');
  });

  test('d_softDayMissChangesTomorrow', () {
    final s = state(build, 3);
    Roads.soften(s, t0);
    rec(s, old, t0);
    expect(Roads.amountIdx(s, s.road(tired), t0 + day), 3, reason: '放轻那天走了旧路，明天还是原来的数量');
  });

  // ================= road_store.dart =================

  group('store', () {
    final now = DateTime(2026, 12, 1, 12);
    DateTime plus(Duration d) => now.add(d);

    /// 已经过了观察期、三条路都在 stage 的一份存储
    (RoadStore, MemKV) ready([int stage = build]) {
      final kv = MemKV()..m['state'] = jsonEncode(state(stage).json());
      return (RoadStore(kv), kv);
    }

    test('snapshot 的键和类型', () {
      final m = RoadStore(MemKV()).snapshot(now);
      expect(m.keys.toSet(), {
        'day', 'line', 'roads', 'habits', 'studyApp', 'book', 'calm', 'softToday', 'softLeft', 'notice', 'trying', 'selfWeek', 'steps', 'stepsBefore',
        'guesses', 'wrongs', 'rhythm', 'firstStep', 'calmLog' //
      });
      expect(m['firstStep'], isNull);
      expect(m['calmLog'], isA<List>());
      expect(m['calmLog'], isEmpty);
      expect(m['day'], 1);
      expect(m['line'], '头 3 天只看不拦，先认识你。');
      expect(m['calm'], isNull);
      expect(m['softLeft'], 2);
      final r = (m['roads'] as List).first as Map;
      expect(r.keys.toSet(), {
        'id', 'name', 'habit', 'habitName', 'do', 'amount', 'unit', 'stage', 'stageName', 'paused', 'swap', 'next', 'worthLine', 'worth', 'week',
        'weekBefore', 'last', 'hits' //
      });
      expect((m['roads'] as List).map((x) => (x as Map)['habitName']), ['听雨声', '读书', '只写开头']);
      final habits = m['habits'] as Map;
      expect((habits[tired] as List).map((h) => (h as Map)['name']), ['听雨声', '闭眼休息', '拉伸']);
      expect((habits[bored] as List).map((h) => (h as Map)['name']), ['读书', '出去拍照片', '打开学习软件']);
      expect((habits[avoid] as List).map((h) => (h as Map)['name']), ['只写开头', '写下第一步', '收拾桌面']);
      expect((m['rhythm'] as List).length, 12);
      expect(jsonDecode(jsonEncode(m)), m);
    });

    test('改了原因门不变松：取更紧的，停着的不算，学到的时段不改原本认成哪条', () {
      final (s, _) = ready();
      final st = s.state, ms = now.millisecondsSinceEpoch;
      const night = Sig(23 * 60 + 30);
      st.road(tired).stage = Roads.HOLD;
      Roads.correct(st, night, tired, bored);
      expect(Roads.recognise(st, night, ms).road, bored);
      expect(Roads.natural(st, night, ms), tired);
      expect(st.fixes.values, [bored]);
      final g = Roads.gate(st, bored, ms, floor: [tired])!;
      expect((g.road, g.stage, g.enter), (bored, Roads.HOLD, 2));
      st.road(bored).paused = true;
      expect(Roads.gate(st, bored, ms, floor: [tired])?.enter, 2);
      expect(Roads.gate(st, bored, ms), isNull);
      st.road(bored)
        ..paused = false
        ..stage = Roads.HOLD;
      st.road(tired).stage = Roads.BUILD;
      expect(Roads.gate(st, bored, ms, floor: [tired])?.enter, 2, reason: '改成紧的路就照紧的');
    });

    test('snapshot 里的 firstStep 是 {text,t}，calmLog 只列过完的安心刷、新的在前', () {
      final (s, _) = ready();
      s.setFirstStep('打开文档\n第二行', now);
      final ms = now.millisecondsSinceEpoch;
      s.state.calms.addAll([Calm(ms - 9 * Roads.HOUR, ms - 8 * Roads.HOUR)..worth = 2, Calm(ms - 3 * Roads.HOUR, ms - 2 * Roads.HOUR), Calm(ms + Roads.HOUR, ms + 2 * Roads.HOUR)]);
      final m = s.snapshot(now);
      expect(m['firstStep'], {'text': '打开文档', 't': ms});
      expect(m['calmLog'], [
        {'start': ms - 3 * Roads.HOUR, 'end': ms - 2 * Roads.HOUR, 'worth': -1},
        {'start': ms - 9 * Roads.HOUR, 'end': ms - 8 * Roads.HOUR, 'worth': 2},
      ]);
      expect(jsonDecode(jsonEncode(m)), m);
    });

    test('记录出现在 hits、last、week、rhythm 里', () {
      final (s, _) = ready();
      s.label = (a) => '名字:$a';
      s.record(tired, old, 'x.exe', now);
      final m = s.snapshot(plus(const Duration(minutes: 1)));
      final r = (m['roads'] as List).first as Map;
      final h = (r['hits'] as List).single as Map;
      expect(h, {'t': now.millisecondsSinceEpoch, 'r': old, 'p': 'x.exe', 'w': -1, 'f': -1, 'label': '名字:x.exe'});
      expect(r['last'], [old]);
      expect((r['week'] as Map)[old], 1);
      expect(m['steps'], 1);
      expect((m['rhythm'] as List)[6], [1, 0, 0]);
    });

    test('存了再读回来一样', () async {
      final (s, kv) = ready();
      s.apply({'op': 'habit', 'road': bored, 'k': 'photo'}, now);
      s.record(tired, neu, 'a', now);
      s.apply({'op': 'app', 'pkg': 'code.exe', 'label': 'VS Code'}, now);
      await s.flush();
      final again = RoadStore(kv);
      expect(jsonEncode(again.state.json()), jsonEncode(s.state.json()));
      expect(again.snapshot(now), s.snapshot(now));
      expect(again.snapshot(now)['studyApp'], 'code.exe');
      expect((again.snapshot(now)['habits'] as Map)[bored][2]['name'], '打开VS Code');
    });

    test('坏掉的 JSON 从头开始', () {
      for (final bad in ['{{{', '', 'null', '[1]', '"x"', '{"roads":5,"calms":"a","base":[],"softDays":{},"started":"x"}', '{"started":1e999}']) {
        final s = RoadStore(MemKV()..m['state'] = bad);
        final m = s.snapshot(now);
        expect(m['day'], 1, reason: bad);
        expect(((m['roads'] as List).first as Map)['stage'], observe, reason: bad);
      }
    });

    test('安心刷、取消、放轻', () {
      final (s, _) = ready();
      int ms(Duration d) => plus(d).millisecondsSinceEpoch;
      expect(s.apply({'op': 'calm', 'start': ms(const Duration(minutes: 30)), 'end': ms(const Duration(hours: 1))}, now), '至少提前 1 小时定。');
      final start = ms(const Duration(hours: 2));
      expect(s.apply({'op': 'calm', 'start': start, 'end': ms(const Duration(hours: 3))}, now), '');
      expect(s.snapshot(now)['calm'], {'start': start, 'end': ms(const Duration(hours: 3)), 'on': false});
      expect(s.apply({'op': 'calmCancel', 'start': start}, plus(const Duration(hours: 2))), '已经开始了，不能取消。');
      expect(s.apply({'op': 'calmCancel', 'start': start}, now), '');
      expect(s.snapshot(now)['calm'], isNull);
      expect(s.apply({'op': 'soft'}, now), '');
      expect(s.apply({'op': 'soft'}, plus(const Duration(days: 1))), '');
      expect(s.apply({'op': 'soft'}, plus(const Duration(days: 2))), '这周的 2 次用完了。');
      expect(s.snapshot(now)['softToday'], isTrue);
    });

    test('fix、seen、clear、moved、resume、未知操作', () {
      final (s, _) = ready();
      s.record(tired, old, 'a', now);
      final t = now.millisecondsSinceEpoch;
      expect(s.apply({'op': 'fix', 'road': tired, 't': t, 'r': self}, now), '没找到这条记录。');
      expect(s.apply({'op': 'fix', 'road': tired, 't': t + 1, 'r': neu}, now), '没找到这条记录。');
      expect(s.apply({'op': 'fix', 'road': tired, 't': t, 'r': neu}, now), '');
      expect(s.state.road(tired).hits.single.r, neu);
      s.state.notice = 'x';
      s.apply({'op': 'seen'}, now);
      expect(s.state.notice, '');
      s.state.road(avoid).paused = true;
      s.state.road(avoid).amount = 3;
      s.apply({'op': 'resume', 'road': avoid}, now);
      s.apply({'op': 'moved'}, now);
      expect(s.state.road(avoid).paused, isFalse);
      expect(s.state.road(avoid).amount, 0);
      s.apply({'op': 'clear'}, now);
      expect(s.state.road(tired).hits, isEmpty);
      expect(s.apply({'op': 'nope'}, now), '不认识这个操作。');
    });

    test('start 和 try 走回调', () {
      final got = <String>[];
      final (s, _) = ready();
      expect(s.apply({'op': 'start', 'road': tired}, now), isNotEmpty);
      s.onStart = got.add;
      s.onTry = () => got.add('try');
      expect(s.apply({'op': 'start', 'road': tired}, now), '');
      expect(s.apply({'op': 'start', 'road': 'zzz'}, now), '没有这条路。');
      expect(s.apply({'op': 'try'}, now), '');
      expect(got, [tired, 'try']);
      expect(s.snapshot(now)['trying'], isTrue);
    });

    test('观察期：只记 seen，一分钟一次；试一次照样出来一回', () {
      final s = RoadStore(MemKV());
      expect(s.reach('a', now), isNull);
      expect(s.reach('a', plus(const Duration(seconds: 30))), isNull);
      expect(s.state.road(bored).hits.map((h) => h.r), [seen]);
      s.apply({'op': 'try'}, now);
      final r = s.reach('a', plus(const Duration(minutes: 2)))!;
      expect(r.trial, isTrue);
      expect(r.gate(plus(const Duration(minutes: 2)))!.enter, 0);
      expect(s.reach('a', plus(const Duration(minutes: 4))), isNull);
    });

    test('走开后又进去：改成旧路，并放行 10 分钟', () {
      final (s, _) = ready();
      s.reach('a', now)!.leave(now);
      final two = plus(const Duration(minutes: 2));
      final r = s.reach('a', two)!;
      r.enter(two);
      r.leave(two);
      expect(s.state.road(bored).hits.map((h) => h.r), [old]);
      expect(s.state.guesses, 2);
      expect(s.reach('a', plus(const Duration(minutes: 11))), isNull);
      expect(s.reach('a', plus(const Duration(minutes: 13))), isNotNull);
    });

    test('做完最小的、问好点了吗、再进去问值吗', () {
      final (s, _) = ready(firm);
      final r = s.reach('a', now)!;
      expect(r.achieved(now), isTrue);
      expect(r.achieved(now), isFalse);
      expect(r.feel(2, now), 1);
      r.enter(now);
      expect(s.state.road(bored).hits.map((h) => h.r), [neu, old]);
      expect(s.state.road(bored).hits.first.feel, 2);
      s.worthAsk(bored, 'a').price(0);
      expect(s.state.road(bored).hits.last.worth, 0);
    });

    test('自己走、改原因、呼吸几秒、没选软件就改回读书', () {
      final (s, _) = ready();
      final me = s.self(avoid);
      expect(me.breatheSeconds, 6);
      me.leave(now);
      expect(s.state.road(avoid).hits, isEmpty);
      me.achieved(now);
      expect(s.state.road(avoid).hits.single.r, self);
      final r = s.reach('a', now)!;
      expect(r.road, bored);
      r.correct(tired, now);
      expect(r.road, tired);
      expect(r.breatheSeconds, 3);
      expect(s.state.wrongs, 1);
      s.apply({'op': 'habit', 'road': bored, 'k': 'app'}, now);
      expect(s.self(bored).habit(now).habit.k, 'read');
    });

    test('设置里的作息和要做的事决定原因', () {
      final (s, _) = ready();
      s.setConfig({
        'profile': {'sleep': '11:00', 'wake': '13:00'},
        'goal': {'behind': true, 'nextTask': '写作业'}
      });
      expect(Roads.recognise(s.state, s.sig(now), now.millisecondsSinceEpoch).road, tired);
      final later = plus(const Duration(hours: 3));
      expect(Roads.recognise(s.state, s.sig(later), later.millisecondsSinceEpoch).road, avoid);
      expect(s.nextTask, '写作业');
    });

    test('安心刷里不出手，结束后问一次', () {
      final (s, _) = ready();
      s.apply({'op': 'calm', 'start': plus(const Duration(hours: 2)).millisecondsSinceEpoch, 'end': plus(const Duration(hours: 3)).millisecondsSinceEpoch}, now);
      expect(s.reach('a', plus(const Duration(minutes: 150))), isNull);
      final end = plus(const Duration(minutes: 181));
      expect(s.calmDue(end), isTrue);
      s.calmAsk('a', end).price(2);
      expect(s.calmDue(end), isFalse);
    });

    test('读书：自带短文轮分类，自己的书翻页，为什么轮着出', () {
      final s = RoadStore(MemKV());
      final reads = [
        {'c': 'x', 't': '甲', 'p': ['一', '二']},
        {'c': 'x', 't': '乙', 'p': ['三']},
        {'c': 'y', 't': '丙', 'p': ['四']},
      ];
      expect(s.page(reads), (title: '甲　1/2', text: '一'));
      s.nextPage();
      s.nextPage();
      expect(s.page(reads).text, '四');
      s.apply({'op': 'book', 'title': '我的', 'text': '这是一句话。' * 60}, now);
      expect(s.page(reads).title, startsWith('我的　1/'));
      expect(RoadStore.split('这是一句话。' * 60).every((p) => p.endsWith('。') && p.length <= 200), isTrue);
      s.apply({'op': 'book', 'text': ''}, now);
      expect(s.page(reads).text, '四');
      final tips = [for (var i = 0; i < 3; i++) {'t': 't$i', 'w': 'w$i', 'e': i == 2 ? '弱' : '强'}];
      final rt = [for (var i = 0; i < 3; i++) {'i': i, 'k': 'why', 'r': [tired], 's': ['build']}];
      expect([for (var i = 0; i < 3; i++) s.why(tired, build, tips, rt)!.index], [0, 1, 0]);
      expect(s.why(bored, build, tips, rt), isNull);
    });
  });
}
