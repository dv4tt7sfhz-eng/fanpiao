// 5.2 又找了一遍毛病，这里一条一条看着，别再犯。
import 'dart:convert';

import 'package:benwo/ai/diary.dart';
import 'package:benwo/ai/talk.dart';
import 'package:benwo/core/dates.dart';
import 'package:benwo/core/free.dart';
import 'package:benwo/core/models.dart';
import 'package:benwo/core/store.dart';
import 'package:benwo/core/more_models.dart';
import 'package:benwo/guard/guard.dart';
import 'package:benwo/ui/bigfive_page.dart';
import 'package:benwo/ui/common.dart';
import 'package:benwo/ui/diary.dart';
import 'package:benwo/ui/guard_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

String card(String q) {
  final c = Talk.guess(AppStore(), q).card;
  return c == null ? '-' : '${c.kind.name}|${c.title}|${c.day}|${c.at}|${c.min}';
}

String ranges(String t) => busyText(readBusy(t));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('没有 AI：说了早上、下午没说几点，就放在那一段；今晚就是今天', () {
    expect(card('明天早上跑步'), 'plan|跑步|明天|07:30|20');
    expect(card('明天下午写作业'), 'plan|写作业|明天|15:00|20');
    expect(card('后天上午背单词'), 'plan|背单词|后天|09:00|20');
    expect(card('今晚跑步'), startsWith('plan|跑步|今天|'));
    expect(card('从明天开始早上7点背单词'), 'plan|背单词|每天|07:00|10');
    expect(card('能不能帮我把跑步放到明天早上7点'), 'plan|跑步|明天|07:00|20');
    expect(card('明天早上7点提醒我背单词吗'), startsWith('plan|'));
  });

  test('没有 AI：11 点前睡、自习到 9 点，都不是 11 点、9 点开始', () {
    expect(card('明天晚上9点前交作业'), 'plan|交作业|明天|20:00|20');
    expect(card('明天晚上11点前睡觉'), 'plan|睡觉|明天|22:30|20');
    expect(card('明天自习到晚上9点'), startsWith('plan|自习|明天|19:30'));
  });

  test('没有 AI：在问、在抱怨、说不做的话，不塞进计划', () {
    for (final q in ['明天怎么安排', '明天不想去跑步', '明天不跑步', '把跑步改到明天', '最近每天都刷到很晚', '每天早上都起不来', '明天要考试了', '取消明天的跑步']) {
      expect(Talk.guess(AppStore(), q).card?.kind, isNot(CardKind.plan), reason: q);
    }
    expect(Talk.guess(AppStore(), '好焦虑').card?.kind, CardKind.rain);
  });

  test('AI 说了接在哪件事后面的，时间不另外挪', () {
    final s = AppStore()..profile = Profile(sleep: '23:30', wake: '07:00');
    final c = Talk.read({'say': '好', 'card': {'kind': 'plan', 'title': '喝水', 'at': '07:05', 'day': '每天', 'min': 5, 'cue': '起床'}}, s, const {}, '每天起床喝水')!.card!;
    expect((c.at, c.cue), ('07:05', '起床'));
  });

  test('作息里提到饭、没写几点吃：午饭晚饭的时间还留着', () {
    FreeDay day(String b) => FreeDay.of(Profile(sleep: '23:30', wake: '07:00', busy: b), '2026-12-28');
    expect(day('每天 14:00-17:00 在餐厅打工').fits(720, 20), false);
    expect(day('每天 11:30-12:10 吃饭').fits(735, 10), true);
    expect(day('每天 11:30-12:10 吃饭').fits(1080, 20), false, reason: '晚饭没写，照样留');
  });

  testWidgets('日记改了没存，换一天看再回来，字还在；删别的一天也不丢', (t) async {
    final s = AppStore(), a = DateTime.now().hour < 5 ? addDays(todayStr(), -1) : todayStr();
    await t.runAsync(() => s.saveDiary(DayDiary(date: a, text: '原来的', t: 1)));
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: DiaryPage(store: s)));
    await t.pump(const Duration(seconds: 1));
    final field = find.byWidgetPredicate((w) => w is EditableText && w.controller.text == '原来的');
    await t.enterText(field, '改过的');
    await t.pump();
    final other = a == todayStr() ? '昨天' : '今天';
    await t.scrollUntilVisible(find.text(other).first, -200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text(other).first);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('改过的'), findsNothing);
    await t.tap(find.text(other == '昨天' ? '今天' : '昨天').first);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('改过的', skipOffstage: false), findsWidgets);
  });

  test('没有 AI：说了哪天几点，就放那一天，不变成每天', () {
    expect(card('明早七点跑步'), 'plan|跑步|明天|07:00|20');
    expect(card('今晚八点去跑步'), 'plan|去跑步|今天|20:00|20');
    expect(card('明天下午2点到4点写论文'), 'plan|写论文|明天|14:00|120');
    expect(card('后天下午三点交作业'), 'plan|交作业|后天|15:00|20');
    expect(card('今天下午四点打球'), 'plan|打球|今天|16:00|20');
    expect(card('后天要交高数作业'), startsWith('plan|交高数作业|后天|'));
    expect(card('每天复习高数'), startsWith('plan|复习高数|每天|'));
    expect(card('每天早上七点背单词'), 'plan|背单词|每天|07:00|10');
    expect(card('每天睡前看书'), 'plan|睡前看书|每天|22:50|10');
    expect(card('每天背 10 个单词'), startsWith('plan|背 10 个单词|每天|'));
  });

  test('没有 AI：三天以外的不硬塞；原来认得的几句照旧', () {
    for (final q in ['下周一考四级', '大后天交报告', '每周三跑步', '12月30号考试']) {
      expect(card(q), '-', reason: q);
      expect(Talk.guess(AppStore(), q).say, contains('今天、明天、后天'), reason: q);
    }
    expect(card('我要写作业了'), startsWith('focus'));
    expect(card('我好累'), startsWith('rain'));
    expect(card('今天学习'), startsWith('focus'));
    expect(card('今天天气怎么样'), '-');
  });

  test('这周几：在三天里就放那天，不在就说只排三天', () {
    final now = DateTime.now();
    for (var i = 0; i < 7; i++) {
      final w = '一二三四五六日'[(now.weekday - 1 + i) % 7], c = Talk.guess(AppStore(), '周$w晚上八点跑步').card;
      expect(c?.day, i < 3 ? planDays[i] : null, reason: '周$w');
      if (i < 3) expect(c!.at, '20:00');
    }
  });

  test('AI 写了不认识的日子：照他说的那天，对不上就不给卡片', () {
    TalkTurn? read(String day, String q) => Talk.read({'say': '好', 'card': {'kind': 'plan', 'title': '跑步', 'at': '07:00', 'day': day}}, AppStore(), const {}, q);
    expect(read('2026-12-29', '明早七点跑步')?.card?.day, '明天');
    expect(read('下周', '下周一考四级')?.card, isNull);
    expect(read('每天', '下周一考四级')?.card?.day, '每天');
    expect(read('', '跑步')?.card?.day, '每天');
  });

  test('日记：复盘和第一步里写的事，自己看得见，发出去没有名字', () {
    final s = AppStore(), t = todayStr();
    s.dayFor(s.ensureGoal(now: DateTime.now()), t).tasks.addAll([TaskItem(title: '跟妈妈道歉', done: true, src: 'road'), TaskItem(title: '背单词', done: true)]);
    expect(Diary.done(s, t).join(), contains('跟妈妈道歉'));
    final out = Diary.outline(s, {}, t);
    expect(out, isNot(contains('道歉')));
    expect(out, contains('背单词'));
    expect(out, contains('还做完了 1 件'));
  });

  test('课表：第几节课不是周几；斜杠隔开的几天都算', () {
    expect(ranges('周二1-2节 8:00-9:40'), '周二 08:00–09:40');
    expect(ranges('周三3-4节10:00-11:40，周五5-6节14:00-15:40'), '周三 10:00–11:40；周五 14:00–15:40');
    expect(ranges('周一/周三/周五 8:00-9:40'), '周一、三、五 08:00–09:40');
    expect(ranges('周1-5 8:00-9:40'), '周一到周五 08:00–09:40');
    expect(ranges('周一三五上午八点到十点'), '周一、三、五 08:00–10:00');
  });

  test('后面一段省了「下午」「晚上」：不会排到半夜去', () {
    expect(ranges('周三下午2:00-3:40、4:00-5:40'), '周三 14:00–15:40、16:00–17:40');
    expect(ranges('周三晚上7点到8点半、9点到10点'), '周三 19:00–20:30、21:00–22:00');
    expect(ranges('8:00-11:40 2:00-5:30'), '每天 08:00–11:40、14:00–17:30');
    expect(ranges('周一 14:00-16:00；周二 8:00-9:40'), '周一 14:00–16:00；周二 08:00–09:40');
    expect(ranges('周一 14:00-16:00，周二 8:00-9:40'), '周一 14:00–16:00；周二 08:00–09:40');
  });

  test('建了新目标，随口加的每天固定那件还在计划里', () async {
    final s = AppStore(), d = DateTime.now(), now = DateTime(d.year, d.month, d.day, 8), t = ymd(now);
    await addSmall(s, title: '背单词', at: '19:30', min: 10, day: '每天', now: now);
    final g = Goal(id: 'g2', title: '过四级', created: now.millisecondsSinceEpoch)..plan = Plan(by: 'ai', start: t, days: [DayPlan(t, [TaskItem(time: '19:30', title: '听力', min: 20)])]);
    s
      ..adoptSmall(g, now: now)
      ..goals.add(g)
      ..activeId = g.id;
    expect(s.active!.daily.single.title, '背单词');
    expect(s.dayOf(g, addDays(t, 1))!.tasks.where((k) => k.title == '背单词').length, 1);
    expect(s.dayOf(g, t)!.tasks.map((k) => k.title), containsAll(['背单词', '听力']));
  });

  test('冷静期里又改了主意：等着的那条不会到点把新的盖掉', () async {
    final s = AppStore()..guard = GuardConfig(coolHours: 12);
    await s.save();
    s.guard.coolHours = 0;
    await s.save();
    expect(s.pendingGuard.single.path, 'coolHours');
    s.guard.coolHours = 24;
    await s.save();
    expect(s.pendingGuard, isEmpty);
    expect(s.guard.coolHours, 24);
  });

  test('重点盯防先后删两个：两个都删', () async {
    final s = AppStore()..guard = GuardConfig(coolHours: 12, watch: ['a', 'b', 'c']);
    await s.save();
    s.guard.watch = ['b', 'c'];
    await s.save();
    s.guard.watch = [...s.guard.watch]..remove('b');
    await s.save();
    expect(s.guard.watch.toSet(), {'a', 'b', 'c'}, reason: '还没到时间，都还盯着');
    expect(s.pendingGuard.single.value, ['c']);
  });

  testWidgets('人格测试点快了两下，不跳题', (t) async {
    final s = AppStore();
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: BigFiveTestPage(store: s)));
    await t.pumpAndSettle();
    await t.tap(find.text('开始'));
    await t.pumpAndSettle();
    expect(find.textContaining('1'), findsWidgets);
    await t.tap(find.text('有点符合'));
    await t.pump(const Duration(milliseconds: 80));
    await t.tap(find.text('有点符合'), warnIfMissed: false);
    await t.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('我不太关心别人。'), findsOneWidget);
  });

  testWidgets('电脑上也看得到冷静期里等着的改动，能撤回', (t) async {
    Guard.testPlatform = 'win';
    addTearDown(() => Guard.testPlatform = null);
    final s = AppStore()..guard = GuardConfig(coolHours: 12);
    await t.runAsync(() async {
      await s.save();
      s.guard.adultBlock = false;
      await s.save();
    });
    expect(s.pendingGuard.length, 1, reason: jsonEncode(s.guard.toJson()));
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.dark), home: GuardPage(store: s)));
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('撤回'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('撤回'), findsOneWidget);
  });
}
