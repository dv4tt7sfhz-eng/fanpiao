// 「今天」页：今天的任务、本周目标、卡住时怎么办、今天有变化让 AI 调整。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';
import 'practice.dart';

class TodayPage extends StatefulWidget {
  final AppStore store;
  final VoidCallback onRoll;
  const TodayPage({super.key, required this.store, required this.onRoll});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  final change = TextEditingController();
  bool busy = false;

  Future<void> _adjust(Goal g) async {
    if (change.text.trim().isEmpty) {
      toast(context, '先写一句今天有什么变化。');
      return;
    }
    setState(() => busy = true);
    try {
      final r = await Planner.adjustToday(widget.store, g, change.text.trim());
      change.clear();
      await widget.store.save();
      if (mounted) toast(context, r.message);
    } catch (e) {
      if (mounted) toast(context, '$e。可以先手动跳过今天做不了的任务。');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _task(Goal g, TaskItem k) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor))),
      child: Opacity(
        opacity: k.skip ? 0.5 : 1,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 70,
              child: Text(k.time, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kRed, height: 1.1))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.title,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      decoration: k.done ? TextDecoration.lineThrough : null,
                      color: k.done ? muted : null)),
              if (k.how.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(k.how)),
              if (k.tip.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Muted('为什么：${k.tip}')),
              Padding(padding: const EdgeInsets.only(top: 4), child: Muted('${k.min} 分钟')),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: k.done ? kRed : Theme.of(context).colorScheme.onSurface),
                  onPressed: () {
                    k.done = !k.done;
                    k.skip = false;
                    k.doneAt = k.done ? DateTime.now().millisecondsSinceEpoch : null;
                    widget.store.save();
                  },
                  child: Text(k.done ? '已完成' : '完成'),
                ),
                OutlinedButton(
                  onPressed: () {
                    k.skip = !k.skip;
                    if (k.skip) k.done = false;
                    widget.store.save();
                  },
                  child: Text(k.skip ? '撤销跳过' : '跳过'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final g = s.active;
    if (g == null) return const SizedBox();
    final t = todayStr();
    final day = s.dayOf(g, t);
    final tasks = [...?day?.tasks]..sort((a, b) => a.time.compareTo(b.time));
    final done = tasks.where((k) => k.done).length;
    final hasFuture = (g.plan?.days ?? []).any((d) => d.date.compareTo(t) > 0);
    final needRoll = !hasFuture && tasks.every((k) => k.done || k.skip);
    final w = s.currentWeek(g, t);
    final p = g.plan;
    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        color: kRed,
        padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${mdCn(t)} ${weekdayCn(t)}', style: const TextStyle(color: Colors.white70, fontSize: 15)),
                const SizedBox(height: 6),
                Text(g.title, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.1)),
                if (w != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('本周目标：${w.target.isEmpty ? w.focus : w.target}', style: const TextStyle(color: Colors.white, fontSize: 15))),
              ]),
            ),
          ),
          Text(tasks.isEmpty ? '休' : '${(done * 100 / tasks.length).round()}%',
              style: const TextStyle(color: Colors.white, fontSize: 76, fontWeight: FontWeight.w800, height: 0.9)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Muted('做完点「完成」。今天实在做不了就点「跳过」，漏一天不影响习惯的形成。'),
          if (tasks.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(day != null ? '今天是休息日，好好恢复。' : '今天没有安排任务。')),
          ...tasks.map((k) => _task(g, k)),
          if (needRoll) ...[
            const SizedBox(height: 16),
            const Muted('后面还没有安排任务。'),
            const SizedBox(height: 8),
            FilledButton(onPressed: widget.onRoll, child: const Text('让 AI 排接下来3天')),
          ],
          const H2('卡住时怎么办'),
          Box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Muted('状态很差时的最低版本'),
              Text(p?.minVersion.isNotEmpty == true ? p!.minVersion : '只做5分钟，复习昨天学过的一小部分。'),
              const SizedBox(height: 10),
              const Muted('提前想好的应对'),
              ...((p?.ifthen.isNotEmpty == true ? p!.ifthen : ['如果不想开始，我就先只做5分钟。']).map((x) => Text('· $x'))),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PracticePage(store: s, mode: 'blank'))),
                    child: const Text('留白1分钟')),
                OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PracticePage(store: s, mode: 'read'))),
                    child: const Text('读10分钟')),
              ]),
            ]),
          ),
          const H2('今天有变化？'),
          TextField(
            controller: change,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '比如：下午临时要开会，晚上只有30分钟'),
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: busy ? null : () => _adjust(g), child: Text(busy ? 'AI 正在调整…' : '让 AI 调整今天')),
          if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kRed)),
        ]),
      ),
    ]);
  }
}
