// 倒数日：考试、截止日期、出发的日子……倒着数（「不做手机控」也有）。
// 最近的一个也会显示在桌面小组件上。脑科学：把终点放在眼前，越接近终点越努力。
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import 'common.dart';

String countdownLine(String today, Countdown c) {
  final n = daysBetween(today, c.date);
  return n == 0 ? '今天就是「${c.title}」' : '离「${c.title}」还有 $n 天';
}

/// 今天页上的倒数日（不含目标的截止日期，那个在顶上）
class CountdownCard extends StatelessWidget {
  final AppStore store;
  final VoidCallback onChanged;
  const CountdownCard({super.key, required this.store, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final list = store.upcoming().where((c) => c.id != 'goal').take(3).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        child: Row(children: [
          const Icon(Icons.event_outlined, color: Ac.yellow),
          const SizedBox(width: 10),
          Expanded(
            child: list.isEmpty
                ? const Muted('倒数日：考试、截止日期，倒着数。')
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: list.map((c) => Text(countdownLine(t, c), style: const TextStyle(fontWeight: FontWeight.w700))).toList()),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountdownPage(store: store))).then((_) => onChanged()),
            child: Text(list.isEmpty ? '添加' : '管理'),
          ),
        ]),
      ),
    );
  }
}

class CountdownPage extends StatefulWidget {
  final AppStore store;
  const CountdownPage({super.key, required this.store});
  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  Future<void> _add() async {
    final title = TextEditingController();
    var date = addDays(todayStr(), 30);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('添加倒数日'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: title, decoration: const InputDecoration(hintText: '比如：四级考试、期末、回家')),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text('日期：$date（还有 ${daysBetween(todayStr(), date)} 天）'),
              onPressed: () async {
                final now = DateTime.now();
                final p = await showDatePicker(
                    context: c, initialDate: DateTime.parse(date), firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 10));
                if (p != null) set(() => date = '${p.year}-${pad2(p.month)}-${pad2(p.day)}');
              },
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('添加')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    widget.store.countdowns.add(Countdown(title: title.text.trim(), date: date));
    await widget.store.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final s = widget.store;
    final list = [...s.countdowns]..sort((a, b) => a.date.compareTo(b.date));
    return Tinted(color: Ac.yellow, child: Scaffold(
      appBar: AppBar(title: const Text('倒数日')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('添加')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 90), children: [
        const Muted('越接近终点，人越愿意努力。最近的一个倒数日也会显示在桌面小组件上；目标的截止日期会自动算进去。'),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 36),
            child: Column(children: [
              // 2.9.3：空的时候放一个写实台历，不只是一行字
              Image.asset(scifiIcon('icon_calendar'), width: 150, height: 150, filterQuality: FilterQuality.medium),
              const SizedBox(height: 14),
              Text('还没有倒数日', style: Tx.headline),
              const SizedBox(height: 4),
              const Muted('考试、比赛、回家的日子，点右下角「添加」。'),
            ]),
          ),
        ...list.map((c) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Muted(c.date.compareTo(t) < 0 ? '${c.date} · 已经过去了' : '${c.date} · ${countdownLine(t, c)}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: '删除',
                onPressed: () async {
                  s.countdowns.remove(c);
                  await s.save();
                  setState(() {});
                },
              ),
            )),
      ]),
    ));
  }
}
