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

  @override
  Widget build(BuildContext context) {
    final s = widget.store, g = s.active;
    if (g == null) return const SizedBox();
    final t = todayStr();
    final p = g.plan;
    final n = s.weekNo(g, t);
    final w = s.currentWeek(g, t);
    final days = (p?.days ?? []).where((d) => d.date.compareTo(t) >= 0).toList()..sort((a, b) => a.date.compareTo(b.date));
    final start = p?.start ?? t;
    return ListView(padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 40), children: [
      Text(g.title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.1)),
      if (p?.summary.isNotEmpty == true) Padding(padding: const EdgeInsets.only(top: 6), child: Muted(p!.summary)),
      if (p?.by == 'tpl') const Padding(padding: EdgeInsets.only(top: 6), child: Muted('这份计划是内置模板，填好 AI 设置后点「排接下来3天」就会换成 AI 的安排。')),
      const SizedBox(height: 14),
      Box(
        child: w == null
            ? const Muted('还没有每周的长期安排。点下面的「排接下来3天」，AI 会顺便补上。')
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('本周目标 · ${w.when.isEmpty ? '第$n周' : w.when}', style: const TextStyle(fontWeight: FontWeight.w700, color: kRed)),
                const SizedBox(height: 6),
                Text(w.target, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Muted('重点：${w.focus}'),
                Muted('周末检验：${w.check}'),
              ]),
      ),
      const H2('接下来3天'),
      const Muted('详细任务只排最近3天，做完再按完成情况排下3天。'),
      if (days.isEmpty) const Padding(padding: EdgeInsets.only(top: 10), child: Muted('没有接下来的任务了，点下面的按钮让 AI 排接下来3天。')),
      ...days.take(3).map((d) => _day(d, t)),
      const H2('排接下来3天'),
      const Muted('AI 会看你最近完成和跳过了什么，结合这周的长期目标，重新排接下来3天。'),
      const SizedBox(height: 10),
      TextField(controller: extra, maxLines: 2, decoration: const InputDecoration(hintText: '想补充什么（可以不填），比如：单词太多了背不完')),
      const SizedBox(height: 10),
      FilledButton(onPressed: busy ? null : roll, child: Text(busy ? 'AI 正在排…' : '排接下来3天')),
      if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kRed)),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoalReviewPage(store: s, goal: g))),
        child: const Text('目标复盘：看每周完成率，调整计划'),
      ),
      const H2('长期安排'),
      ...?p?.phases.asMap().entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 18, backgroundColor: kRed, child: Text('${e.key + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.value.when, style: const TextStyle(color: kRed, fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(e.value.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Muted(e.value.focus),
                ]),
              ),
            ]),
          )),
      const SizedBox(height: 8),
      Text('每周安排', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const Divider(thickness: 1.5),
      ...?p?.weeks.asMap().entries.map((e) {
        final i = e.key, x = e.value;
        final ws = addDays(start, i * 7);
        final now = i == n - 1;
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: now ? cardColor(context) : null, borderRadius: BorderRadius.circular(10)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 96,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.when.isEmpty ? '第${i + 1}周' : x.when, style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                if (i < 26) Muted('${mdCn(ws)}–${mdCn(addDays(ws, 6))}'),
                if (now) const Muted('本周'),
              ]),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.focus),
                if (x.target.isNotEmpty) Muted('目标：${x.target}'),
                if (x.check.isNotEmpty) Muted('检验：${x.check}'),
              ]),
            ),
          ]),
        );
      }),
    ]);
  }

  Widget _day(DayPlan d, String t) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${mdCn(d.date)} ${weekdayCn(d.date)}${d.date == t ? ' · 今天' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const Divider(thickness: 1.5),
          if (d.tasks.isEmpty) const Muted('休息日'),
          ...d.tasks.map((k) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 56, child: Text(k.time)),
                  Expanded(child: Text(k.title, style: TextStyle(decoration: k.done ? TextDecoration.lineThrough : null))),
                  Muted('${k.min}分钟'),
                ]),
              )),
        ]),
      );
}
