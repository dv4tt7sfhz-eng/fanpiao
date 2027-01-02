// 首页下面的两页：「计划」只排三天，「记录」看你什么时候爱拿手机。「自己」在 mine.dart。
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ai/report.dart';
import '../ai/talk.dart' show addSmall, planDays;
import '../core/advise.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'diary.dart';
import 'lock_pages.dart';
import 'plan.dart';
import 'report.dart';
import 'review.dart';
import 'roads.dart';
import 'save_brain.dart';

/// 今天、明天、后天，一件事一块。做完点圆圈，按这一块就开始做
class PlanTab extends StatefulWidget {
  final AppStore store;
  final VoidCallback onTalk;
  const PlanTab({super.key, required this.store, required this.onTalk});
  @override
  State<PlanTab> createState() => _PlanTabState();
}

class _PlanTabState extends State<PlanTab> {
  AppStore get s => widget.store;

  @override
  void initState() {
    super.initState();
    // 刚写的「第一步」：点进来就看得到
    unawaited(Guard.roads().then(s.takeFirstStep).then((hit) => hit && mounted ? setState(() {}) : null));
  }

  /// 每天固定的停掉一件：做过的留着。点错了能放回去
  Future<void> _stop(Goal g, Daily x) async {
    s.dropDaily(g, x, DateTime.now());
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('「${x.title}」停了'),
        action: SnackBarAction(
            label: '放回去',
            onPressed: () async {
              g.daily.add(x);
              s.fillDaily(g, DateTime.now());
              await s.save();
              if (mounted) setState(() {});
            }),
      ));
    await s.save();
  }

  Future<void> _done(TaskItem k) async {
    k
      ..done = !k.done
      ..skip = false
      ..doneAt = k.done ? DateTime.now().millisecondsSinceEpoch : null;
    HapticFeedback.lightImpact();
    Lamp.me.kick(k.done ? 0.9 : 0.3);
    setState(() {});
    await s.save();
  }

  Future<void> _start(TaskItem k) async {
    if (s.session == null && !await startFocus(context, s, minutes: k.min, title: k.title, taskId: k.id)) return;
    if (mounted) await _push(sessionPage(s));
  }

  Future<void> _push(Widget p) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => p));
    if (mounted) setState(() {});
  }

  Widget _task(TaskItem k, bool today) {
    final t = Bw.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: R.gap),
      child: Glass(
        onTap: today && !k.done ? () => _start(k) : null,
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
        child: Row(children: [
          Expanded(
            child: Opacity(
              opacity: k.done || k.skip ? 0.5 : 1,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.headline.copyWith(color: t.ink)),
                const SizedBox(height: 2),
                Text([if (!k.time.startsWith('-')) k.time, '${k.min} 分钟', if (k.from.isNotEmpty) '每天', if (k.skip) '跳过了'].join('，'), style: Tx.callout.copyWith(color: t.ink2)),
              ]),
            ),
          ),
          Semantics(
            button: true,
            label: k.done ? '已完成' : '完成',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _done(k),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: Tick(k.done)),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), g = s.active, day0 = todayStr();
    final rows = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final l = [...?(g == null ? null : s.dayOf(g, addDays(day0, i))?.tasks)]..sort((a, b) => a.time.compareTo(b.time));
      rows.add(SectionLabel(planDays[i], top: i == 0 ? 4 : 20));
      if (l.isEmpty) {
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(i == 0 ? '还空着，点光球说一句就排上。' : '还空着', style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene)),
        ));
      }
      for (final k in l) {
        rows.add(_task(k, i == 0));
      }
    }
    return ScenePage(
      title: '计划',
      line: g == null ? '只排三天' : '只排三天，朝着「${g.title}」走',
      root: true,
      actions: [RoundGlass(CupertinoIcons.mic, tip: '说一句，排进去', onTap: widget.onTalk)],
      children: [
        ...rows,
        if (g != null && g.daily.isNotEmpty) ...[
          const SectionLabel('每天固定', top: 20),
          GroupList(children: [
            for (final x in g.daily)
              GroupRow(
                title: x.title,
                subtitle: [x.at, '${x.min} 分钟', if (x.cue.isNotEmpty) '${x.cue}就做'].join('，'),
                trailing: IconButton(icon: Icon(CupertinoIcons.xmark, color: t.ink2, size: 18), tooltip: '停掉', onPressed: () => _stop(g, x)),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        GroupList(children: [
          GroupRow(leading: const Icon(CupertinoIcons.flag, color: kAccent, size: 22), title: '目标和长期安排', subtitle: g?.title, onTap: () => _push(PlanPage(store: s))),
          GroupRow(leading: const Icon(CupertinoIcons.pencil_outline, color: kAccent, size: 22), title: '今天的复盘', onTap: () => _push(DayReviewPage(store: s))),
        ]),
      ],
    );
  }
}

/// 图里三种原因的颜色（累 / 无聊 / 躲事）
const _reasonColors = [kAccent, Color(0xFF9DA1A5), Color(0xFF5C6064)];

String rhythmFinding(List<List<int>> r) {
  final p = peakOf(r);
  return p == null ? '再过几天，这里会告诉你什么时候最容易伸手。' : peakText(p.slot, p.road);
}

/// 「记录」：一天里什么时候伸手、自己走了几次、进去值不值
class RecordPage extends StatefulWidget {
  final AppStore store;
  final bool root;
  const RecordPage({super.key, required this.store, this.root = false});
  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  Map<String, dynamic> data = {};
  Advice? tip;
  ({String text, String advice})? last;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final d = await Guard.roads(), use = await Guard.data();
    if (!mounted) return;
    setState(() {
      data = d;
      last = Reporter.lastHour(use, DateTime.now());
    });
    final a = widget.store.adviceToday(await DoTips.all(), d);
    if (mounted) setState(() => tip = a);
  }

  /// 照你的记录，今天给一条能做的
  Widget _tip(Advice a) {
    final t = Bw.of(context), s = widget.store, g = s.active, on = g != null && (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]).any((k) => k.title == a.tip.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: R.gap),
      child: Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.why, style: Tx.callout.copyWith(color: t.ink2)),
          const SizedBox(height: 4),
          Text('${a.when}：${a.tip.text}。', style: Tx.headline.copyWith(color: t.ink)),
          const SizedBox(height: 4),
          Text('可靠程度：${a.tip.ev}', style: Tx.caption.copyWith(color: t.ink3)),
          const SizedBox(height: 12),
          GlassButton(on ? '在今天的计划里了' : '放进今天', height: 44, onPressed: on ? null : () => _put(a)),
        ]),
      ),
    );
  }

  Future<void> _put(Advice a) async {
    await addSmall(widget.store, title: a.tip.text, at: a.at, min: a.tip.min, day: planDays.first);
    if (mounted) setState(() {});
  }

  Future<void> _push(Widget p) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => p));
    if (mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), roads = asMaps(data['roads']);
    int sum(String week, List<String> keys) => [for (final r in roads) for (final k in keys) asInt(asMap(r[week])[k])].fold(0, (a, b) => a + b);
    final went = sum('week', const ['old']), bad = [for (final r in roads) asInt(asMap(r['worth'])['bad'])].fold(0, (a, b) => a + b), said = [for (final r in roads) asInt(asMap(r['worth'])['n'])].fold(0, (a, b) => a + b);
    Widget fact(String a, String b) => Padding(
          padding: const EdgeInsets.only(top: R.gap),
          child: Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a, style: Tx.headline.copyWith(color: t.ink)),
              const SizedBox(height: 2),
              Text(b, style: Tx.callout.copyWith(color: t.ink2)),
            ]),
          ),
        );
    return ScenePage(
      title: '记录',
      line: tip == null ? rhythmFinding(rhythmOf(data['rhythm'])) : null,
      root: widget.root,
      onRefresh: refresh,
      children: [
        if (tip != null) _tip(tip!),
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(bottom: R.gap),
            child: Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('上一小时：${last!.text}', style: Tx.headline.copyWith(color: t.ink)),
                if (last!.advice.isNotEmpty) ...[const SizedBox(height: 2), Text(last!.advice, style: Tx.callout.copyWith(color: t.ink2))],
              ]),
            ),
          ),
        _chart(),
        if (roads.isNotEmpty) ...[
          fact('没等拦，自己就走了', '这周 ${asInt(data['selfWeek'])} 次，上周 ${sum('weekBefore', const ['self'])} 次'),
          fact('进去刷了 $went 次', said == 0 ? '出来的时候会问你一句值不值' : '最近答了 $said 次，$bad 次你说不值'),
        ],
        const SizedBox(height: R.gap),
        GroupList(children: [
          GroupRow(leading: const Icon(CupertinoIcons.chart_bar, color: kAccent, size: 22), title: '每周报告', onTap: () => _push(ReportPage(store: widget.store))),
          GroupRow(leading: const Icon(CupertinoIcons.book, color: kAccent, size: 22), title: '今天看了什么', subtitle: '按时段看一眼，写成日记', onTap: () => _push(DiaryPage(store: widget.store))),
          GroupRow(leading: const Icon(CupertinoIcons.pencil_outline, color: kAccent, size: 22), title: '复盘', onTap: () => _push(DayReviewPage(store: widget.store))),
        ]),
      ],
    );
  }

  Widget _chart() {
    final t = Bw.of(context);
    final r = rhythmOf(data['rhythm']);
    final totals = [for (final x in r) x[0] + x[1] + x[2]];
    final max = totals.fold(1, (a, b) => a > b ? a : b);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('一天里什么时候伸手', style: Tx.footnote.copyWith(color: t.ink2)),
        const SizedBox(height: 16),
        SizedBox(
          height: 90,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 12; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (totals[i] == 0) Container(height: 3, color: t.fill),
                    for (var j = 2; j >= 0; j--)
                      if (r[i][j] > 0) Container(height: 90 * r[i][j] / max, color: _reasonColors[j]),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [for (final h in const [0, 6, 12, 18]) Expanded(child: Padding(padding: const EdgeInsets.only(left: 3), child: Text('$h', style: Tx.caption.copyWith(color: t.ink3))))]),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 6, children: [
          for (var j = 0; j < 3; j++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 9, height: 9, color: _reasonColors[j]),
              const SizedBox(width: 6),
              Text(roadNames[roadIds[j]]!, style: Tx.caption.copyWith(color: t.ink2)),
            ]),
        ]),
      ]),
    );
  }
}
