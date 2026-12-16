// 「计划」页：本周目标、接下来3天、按完成情况排下3天、细到每一周的长期安排。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';
import 'review.dart';

class PlanPage extends StatefulWidget {
  final AppStore store;
  const PlanPage({super.key, required this.store});
  @override
  State<PlanPage> createState() => PlanPageState();
}

class PlanPageState extends State<PlanPage> {
  final extra = TextEditingController();
  bool busy = false;

  Future<void> roll() async {
    final s = widget.store, g = s.active;
    if (g == null || busy) return;
    setState(() => busy = true);
    final r = await Planner.rollNext(s, g, extra.text.trim());
    extra.clear();
    await s.save();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, r.message);
  }

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    final s = widget.store, g = s.active;
    if (g == null) return const SizedBox();
    final c = Bw.of(context);
    final t = todayStr();
    final p = g.plan;
    final n = s.weekNo(g, t);
    final w = s.currentWeek(g, t);
    final total = p?.weeks.length ?? 0;
    final days = (p?.days ?? []).where((d) => d.date.compareTo(t) >= 0).toList()..sort((a, b) => a.date.compareTo(b.date));
    final start = p?.start ?? t;
    final phaseNow = _phaseIndex(p, n);
    return TabPage(
      overline: total > 0 ? '第 $n 周 · 共 $total 周' : null,
      title: '计划',
      actions: [GlassCircle(icon: Icons.insights_rounded, tooltip: '目标复盘', onTap: () => _push(GoalReviewPage(store: s, goal: g)))],
      hero: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          const Hero3D('plan_steps', size: 150, fallback: GlassToken(icon: Icons.stairs_rounded, size: 96)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.title2.copyWith(color: c.ink)),
              if (g.target.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(g.target, style: Tx.footnote.copyWith(color: c.ink2))),
              if (total > 0) ...[
                const SizedBox(height: 12),
                _weeksBar(n, total),
              ],
            ]),
          ),
        ]),
      ),
      children: [
        if (p?.summary.isNotEmpty == true) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text(p!.summary, style: Tx.callout.copyWith(color: c.ink2))),
        if (p?.by == 'tpl')
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Glass(tint: kRed, child: Text('这份计划是内置模板，填好 AI 设置后点「排接下来3天」就会换成 AI 的安排。', style: Tx.footnote.copyWith(color: c.ink))),
          ),
        const SectionLabel('本周目标', top: 22),
        Glass(
          tint: kRed,
          child: w == null
              ? Text('还没有每周的长期安排。点下面的「排接下来3天」，AI 会顺便补上。', style: Tx.callout.copyWith(color: c.ink2))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Pill(w.when.isEmpty ? '第$n周' : w.when, icon: Icons.flag_rounded, color: kRed, filled: true),
                  const SizedBox(height: 10),
                  Text(w.target, style: Tx.title3.copyWith(color: c.ink, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _kv('重点', w.focus),
                  _kv('周末检验', w.check),
                ]),
        ),
        const SectionLabel('接下来 3 天'),
        if (days.isEmpty)
          Glass(child: Text('没有接下来的任务了，点下面的按钮让 AI 排接下来3天。', style: Tx.callout.copyWith(color: c.ink2)))
        else
          ...days.take(3).map((d) => Padding(padding: const EdgeInsets.only(bottom: R.gap), child: _day(d, t))),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
          child: Text('详细任务只排最近3天，做完再按完成情况排下3天。', style: Tx.footnote.copyWith(color: c.ink3)),
        ),
        const SectionLabel('排接下来 3 天'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('AI 会看你最近完成和跳过了什么，结合这周的长期目标，重新排接下来3天。', style: Tx.footnote.copyWith(color: c.ink2)),
            const SizedBox(height: 12),
            TextField(controller: extra, maxLines: 2, decoration: const InputDecoration(hintText: '想补充什么（可以不填），比如：单词太多了背不完')),
            const SizedBox(height: 12),
            PrimaryButton(busy ? 'AI 正在排…' : '排接下来3天', icon: Icons.auto_awesome_rounded, onPressed: busy ? null : roll),
            if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kRed)),
          ]),
        ),
        const SizedBox(height: R.gap),
        GlassButton('目标复盘：看每周完成率，调整计划', icon: Icons.insights_rounded, onPressed: () => _push(GoalReviewPage(store: s, goal: g))),
        if (p != null && p.phases.isNotEmpty) ...[
          const SectionLabel('长期安排'),
          Glass(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Column(children: [
              for (var i = 0; i < p.phases.length; i++) _phase(i, p.phases[i], i == phaseNow, i < phaseNow, i == p.phases.length - 1),
            ]),
          ),
        ],
        if (p != null && p.weeks.isNotEmpty) ...[
          const SectionLabel('每周安排'),
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (var i = 0; i < p.weeks.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 0.6, color: c.hairline, indent: 16, endIndent: 16),
                _week(i, p.weeks[i], start, i == n - 1),
              ],
            ]),
          ),
        ],
      ],
    );
  }

  int _phaseIndex(Plan? p, int week) {
    if (p == null || p.phases.isEmpty) return -1;
    // 「第1~4周」这样的写法：找到本周落在哪个阶段
    for (var i = 0; i < p.phases.length; i++) {
      final m = RegExp(r'(\d+)\D+(\d+)').firstMatch(p.phases[i].when);
      if (m != null) {
        final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
        if (week >= a && week <= b) return i;
      }
    }
    return 0;
  }

  Widget _weeksBar(int n, int total) {
    final c = Bw.of(context);
    final r = (n / total).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        height: 10,
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.fill),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          heightFactor: 1,
          widthFactor: r < 0.05 ? 0.05 : r,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              gradient: const LinearGradient(colors: [kRedLight, kRed]),
              shadows: [BoxShadow(color: kRed.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 2))],
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text('走了 ${(r * 100).round()}%', style: Tx.caption.copyWith(color: c.ink2)),
    ]);
  }

  Widget _kv(String k, String v) {
    if (v.isEmpty) return const SizedBox();
    final c = Bw.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$k  ', style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600)),
        TextSpan(text: v, style: Tx.callout.copyWith(color: c.ink)),
      ])),
    );
  }

  Widget _phase(int i, Phase x, bool now, bool past, bool last) {
    final c = Bw.of(context);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 34,
          child: Column(children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: now || past ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kRedLight, kRed]) : null,
                color: now || past ? null : c.fill,
                boxShadow: now ? [BoxShadow(color: kRed.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))] : null,
              ),
              child: past
                  ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                  : Text('${i + 1}', style: Tx.number(14, color: now ? Colors.white : c.ink2)),
            ),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: past ? kRed.withValues(alpha: 0.5) : c.hairline)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16, top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.when, style: Tx.caption.copyWith(color: now ? kRed : c.ink2)),
              Text(x.name, style: Tx.headline.copyWith(color: c.ink)),
              if (x.focus.isNotEmpty) Text(x.focus, style: Tx.footnote.copyWith(color: c.ink2)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _week(int i, WeekPlan x, String start, bool now) {
    final c = Bw.of(context);
    final ws = addDays(start, i * 7);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      padding: const EdgeInsets.all(12),
      decoration: now ? ShapeDecoration(shape: squircle(18), color: kRed.withValues(alpha: c.dark ? 0.18 : 0.08)) : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 92,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.when.isEmpty ? '第${i + 1}周' : x.when, style: Tx.callout.copyWith(color: now ? kRed : c.ink, fontWeight: FontWeight.w700)),
            if (i < 26) Text('${mdCn(ws)}–${mdCn(addDays(ws, 6))}', style: Tx.caption.copyWith(color: c.ink3)),
            if (now) const Padding(padding: EdgeInsets.only(top: 4), child: Pill('本周', color: kRed, filled: true)),
          ]),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.focus, style: Tx.callout.copyWith(color: c.ink)),
            if (x.target.isNotEmpty) Text('目标：${x.target}', style: Tx.footnote.copyWith(color: c.ink2)),
            if (x.check.isNotEmpty) Text('检验：${x.check}', style: Tx.footnote.copyWith(color: c.ink2)),
          ]),
        ),
      ]),
    );
  }

  Widget _day(DayPlan d, String t) {
    final c = Bw.of(context);
    final today = d.date == t;
    return Glass(
      tint: today ? kRed : null,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${mdCn(d.date)} ${weekdayCn(d.date)}', style: Tx.headline.copyWith(color: c.ink)),
          if (today) ...[const SizedBox(width: 8), const Pill('今天', color: kRed, filled: true)],
          const Spacer(),
          Text('${d.tasks.where((k) => k.done).length}/${d.tasks.length}', style: Tx.number(14, color: c.ink3, weight: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        if (d.tasks.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('休息日', style: Tx.callout.copyWith(color: c.ink2))),
        ...d.tasks.map((k) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 52, child: Text(k.time, style: Tx.number(14, color: c.ink2, weight: FontWeight.w600))),
                Expanded(
                  child: Text(k.title,
                      style: Tx.callout.copyWith(color: k.done ? c.ink3 : c.ink, decoration: k.done ? TextDecoration.lineThrough : null)),
                ),
                const SizedBox(width: 8),
                Text('${k.min}分', style: Tx.footnote.copyWith(color: c.ink3)),
              ]),
            )),
      ]),
    );
  }
}
