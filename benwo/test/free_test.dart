import 'package:benwo/core/free.dart';
import 'package:benwo/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

TaskItem plan(String at, int min, [String t = '学']) => TaskItem(title: t, time: at, min: min);

void main() {
  String said(String s) => busyText(readBusy(s));

  test('认得出上课的时间', () {
    expect(said('周一到周五 8:00-12:00、14:00-17:30 上课'), '周一到周五 08:00–12:00、14:00–17:30');
    expect(said('周一至周五8:00~11:40上课，下午2点到5点半实训'), '周一到周五 08:00–11:40、14:00–17:30');
    expect(said('周一、三、五 上午8点到10点高数；周二周四下午两点到四点英语'), '周一、三、五 08:00–10:00；周二、四 14:00–16:00');
    expect(said('工作日 9:00-18:00 上班\n周末晚上 7 点到 9 点社团'), '周一到周五 09:00–18:00；周六、日 19:00–21:00');
    expect(said('每天12:00-12:40吃饭'), '每天 12:00–12:40');
    expect(said('8 点到 10 点上课'), '每天 08:00–10:00');
    expect(said('2 点到 4 点上课'), '每天 14:00–16:00');
    expect(said('星期三 19：00－21：00'), '');
    expect(said('周五 22:00-1:00 兼职'), '周五 22:00–01:00');
    expect(said('周末兼职，周三有社团'), '');
    expect(said(''), '');
  });

  test('空着的时间避开上课、吃饭、睡觉', () {
    final p = Profile(wake: '07:00', sleep: '23:00', busy: '周一到周五 8:00-12:00、14:00-17:30 上课');
    // 2026-12-28 是周一
    final f = FreeDay.of(p, '2026-12-28');
    expect(f.gaps, [(450, 480), (750, 840), (1050, 1080), (1110, 1350)]);
    expect(FreeDay.of(p, '2026-12-27').gaps.first, (450, 720), reason: '周日没课');
    expect(FreeDay.every(p).gaps, f.gaps, reason: '每天都要空着');
    // 写了吃饭就听他的，不另外留
    expect(FreeDay.of(Profile(busy: '每天 11:30-12:00 午饭'), '2026-12-28').fits(720, 30), isTrue);
    // 周日晚上干到周一凌晨 1 点
    final q = Profile(wake: '00:10', sleep: '23:00', busy: '周日 22:00-1:00 兼职');
    expect(FreeDay.of(q, '2026-12-28').gaps.first.$1, 60);
  });

  test('撞上课的挪到最近的空档，次序不变，自己定的不动', () {
    final p = Profile(wake: '07:00', sleep: '23:00', busy: '周一到周五 8:00-12:00、14:00-17:30 上课');
    final own = TaskItem(title: '跑步', time: '19:30', min: 30, src: 'me');
    final d = DayPlan('2026-12-28', [plan('09:30', 25, '一'), plan('10:00', 20, '二'), plan('19:40', 15, '三'), own]);
    fitDay(p, d);
    String at(String t) => d.tasks.firstWhere((k) => k.title == t).time;
    expect(own.time, '19:30');
    expect(at('一'), '07:30');
    expect(at('二').compareTo('12:30') >= 0, isTrue);
    expect(at('三').compareTo('20:00') >= 0, isTrue);
    expect([for (final k in d.tasks) k.title], containsAllInOrder(['一', '二', '跑步', '三']));
    // 再来一遍不会再动
    final was = [for (final k in d.tasks) k.time];
    fitDay(p, d);
    expect([for (final k in d.tasks) k.time], was);
  });

  test('今天只排现在以后的；没空了就缩短，再没有就不定时间', () {
    final p = Profile(wake: '07:00', sleep: '23:00');
    final d = DayPlan('2026-12-28', [plan('19:30', 25)]);
    fitDay(p, d, now: DateTime(2026, 12, 28, 21, 12));
    expect(d.tasks.single.time, '21:20');
    final e = DayPlan('2026-12-28', [plan('19:30', 60)]);
    fitDay(p, e, now: DateTime(2026, 12, 28, 21, 42));
    expect((e.tasks.single.time, e.tasks.single.min), ('21:50', 40));
    final g = DayPlan('2026-12-28', [plan('19:30', 60)]);
    fitDay(p, g, now: DateTime(2026, 12, 28, 22, 25));
    expect(g.tasks.single.time, '--:--');
  });

  test('做完的、跳过的不动', () {
    final a = plan('09:00', 20)..done = true, b = plan('09:00', 20)..skip = true;
    fitDay(Profile(busy: '每天 8:00-12:00 上课'), DayPlan('2026-12-28', [a, b]));
    expect([a.time, b.time], ['09:00', '09:00']);
  });

  test('没说几点的事，挑空着的', () {
    final p = Profile(busy: '每天 19:00-21:00 晚自习');
    expect(freeAt(p, '19:30', 10), '18:45');
    expect(freeAt(p, '21:30', 10), '21:30');
    expect(freeAt(null, '19:30', 10, date: '2026-12-28', have: [TaskItem(title: 'a', time: '19:20', min: 30)]), isNot('19:30'));
  });
}
