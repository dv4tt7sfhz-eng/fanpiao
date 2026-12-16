// 习惯打卡：用脑科学的方法养成习惯。
// 1. 挂在一个已有的习惯后面（「在……之后，我会……」）；2. 有一个最小版本，状态差也能做；
// 3. 不要连断两次；4. 平均要 66 天左右才会变成自动的（Lally 2010），别着急。
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import 'common.dart';

/// 今天页上的一行习惯
class HabitTile extends StatelessWidget {
  final AppStore store;
  final Habit h;
  const HabitTile({super.key, required this.store, required this.h});
  @override
  Widget build(BuildContext context) {
    final c = Bw.of(context);
    final t = todayStr();
    final done = h.doneOn(t);
    final streak = h.streak(t);
    final warn = !done && h.missedYesterday(t);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Press(
          onTap: () async {
            h.toggle(t);
            await store.save();
          },
          child: Semantics(
            label: done ? '已打卡' : '打卡',
            child: AnimatedContainer(
              key: const ValueKey('habit-check'),
              duration: M.fast,
              width: 32,
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kRedLight, kRed]) : null,
                border: done ? null : Border.all(color: c.ink3, width: 1.6),
                boxShadow: done ? [BoxShadow(color: kRed.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))] : null,
              ),
              child: done ? const Icon(Icons.check_rounded, size: 20, color: Colors.white) : null,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h.name,
                style: Tx.headline.copyWith(color: done ? c.ink3 : c.ink, decoration: done ? TextDecoration.lineThrough : null)),
            if (h.cue.isNotEmpty) Text(h.cue, style: Tx.footnote.copyWith(color: c.ink2)),
            if (!done && h.tiny.isNotEmpty) Text('最小版本：${h.tiny}', style: Tx.footnote.copyWith(color: c.ink2)),
            if (warn) Text('昨天漏了，今天一定做一下最小版本，不要连断两次。', style: Tx.footnote.copyWith(color: kRed)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.local_fire_department_rounded, size: 16, color: streak > 0 ? kRed : c.ink3),
            Text('$streak', style: Tx.number(20, color: streak > 0 ? kRed : c.ink3)),
          ]),
          Text('连续天', style: Tx.caption.copyWith(color: c.ink3)),
        ]),
        const SizedBox(width: 6),
      ]),
    );
  }
}

class HabitsPage extends StatelessWidget {
  final AppStore store;
  const HabitsPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final t = todayStr();
        final list = store.habits.where((h) => !h.archived).toList();
        return Scaffold(
          appBar: AppBar(title: const Text('习惯')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitEditPage(store: store))),
            icon: const Icon(Icons.add),
            label: const Text('新习惯'),
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 100), children: [
            const Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('养成习惯的 4 个窍门', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text('1. 挂在一件你每天都会做的事后面：「吃完早饭后，我就背 10 个单词」。'),
                Text('2. 准备一个最小版本：状态很差时，只做 1 个也算。'),
                Text('3. 漏一天没关系，不要连断两次。'),
                Text('4. 研究发现，平均要 66 天左右，一件事才会变成自动的。别着急。'),
              ]),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Muted('还没有习惯。点右下角添加一个。'))),
            ...list.map((h) => _card(context, h, t)),
          ]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Habit h, String t) {
    final total = h.done.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(h.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: '修改',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitEditPage(store: store, habit: h)))),
          ]),
          Muted('${h.cue.isEmpty ? '' : '${h.cue} · '}连续 ${h.streak(t)} 天 · 近 7 天做到 ${(h.rate(t, 7) * 100).round()}% · 一共 $total 天'),
          const SizedBox(height: 8),
          // 最近 4 周的格子
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: List.generate(28, (i) {
              final d = addDays(t, i - 27);
              final on = h.on(d), done = h.doneOn(d);
              return Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: done ? kRed : (on ? kRed.withValues(alpha: 0.12) : Colors.transparent),
                  borderRadius: BorderRadius.circular(4),
                  border: d == t ? Border.all(color: kRed, width: 2) : null,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: (total / 66).clamp(0, 1), minHeight: 8, color: kGood, backgroundColor: kGood.withValues(alpha: 0.15)),
          ),
          const SizedBox(height: 4),
          Muted(total >= 66 ? '已经做了 66 天以上，差不多是自动的了！' : '离 66 天还有 ${66 - total} 天'),
        ]),
      ),
    );
  }
}

class HabitEditPage extends StatefulWidget {
  final AppStore store;
  final Habit? habit;
  const HabitEditPage({super.key, required this.store, this.habit});
  @override
  State<HabitEditPage> createState() => _HabitEditPageState();
}

class _HabitEditPageState extends State<HabitEditPage> {
  late final name = TextEditingController(text: widget.habit?.name ?? '');
  late final cue = TextEditingController(text: widget.habit?.cue ?? '');
  late final tiny = TextEditingController(text: widget.habit?.tiny ?? '');
  late String time = widget.habit?.time ?? '';
  late final Set<int> days = (widget.habit?.days ?? [1, 2, 3, 4, 5, 6, 7]).toSet();

  static const ideas = [
    ['背单词', '吃完早饭后', '背 1 个单词'],
    ['读书', '晚上洗完澡后', '读 1 页'],
    ['运动', '下课回到宿舍后', '做 5 个俯卧撑'],
    ['早睡', '晚上 11 点闹钟响后', '把手机放到桌子另一头'],
    ['整理桌面', '起床后', '收好 1 样东西'],
    ['写复盘', '睡前刷牙后', '写 1 句话'],
  ];

  Future<void> _save() async {
    if (name.text.trim().isEmpty) {
      toast(context, '先写一个习惯的名字');
      return;
    }
    final c = cue.text.trim();
    final h = widget.habit ?? Habit(name: '');
    h
      ..name = name.text.trim()
      ..cue = c.isEmpty ? '' : (c.startsWith('在') ? c : '在$c')
      ..tiny = tiny.text.trim()
      ..time = time
      ..days = (days.toList()..sort());
    if (widget.habit == null) widget.store.habits.add(h);
    await widget.store.save();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const dn = ['一', '二', '三', '四', '五', '六', '日'];
    return Scaffold(
      appBar: AppBar(title: Text(widget.habit == null ? '新习惯' : '修改习惯'), actions: [
        if (widget.habit != null)
          IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '删除',
              onPressed: () async {
                widget.store.habits.removeWhere((x) => x.id == widget.habit!.id);
                await widget.store.save();
                if (context.mounted) Navigator.of(context).pop();
              }),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        if (widget.habit == null) ...[
          const Muted('可以直接点一个例子，再改成你自己的：'),
          const SizedBox(height: 8),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ideas
                  .map((x) => ActionChip(
                      label: Text(x[0]),
                      onPressed: () => setState(() {
                            name.text = x[0];
                            cue.text = x[1];
                            tiny.text = x[2];
                          })))
                  .toList()),
          const SizedBox(height: 16),
        ],
        TextField(controller: name, decoration: const InputDecoration(labelText: '习惯', hintText: '比如：背单词')),
        const SizedBox(height: 12),
        TextField(controller: cue, decoration: const InputDecoration(labelText: '在什么之后做', hintText: '比如：吃完早饭后')),
        const Padding(padding: EdgeInsets.only(top: 4), child: Muted('挂在一件每天都会做的事后面，大脑就会自动想起来。')),
        const SizedBox(height: 12),
        TextField(controller: tiny, decoration: const InputDecoration(labelText: '最小版本', hintText: '比如：背 1 个单词')),
        const Padding(padding: EdgeInsets.only(top: 4), child: Muted('状态很差的时候，做最小版本也算完成。保住「每天都做」比做多少更重要。')),
        const H2('哪几天做'),
        Wrap(
            spacing: 6,
            children: List.generate(
                7,
                (i) => FilterChip(
                    label: Text('周${dn[i]}'),
                    selected: days.contains(i + 1),
                    onSelected: (v) => setState(() => v ? days.add(i + 1) : (days.length > 1 ? days.remove(i + 1) : null))))),
        const H2('提醒时间（可以不设）'),
        Row(children: [
          OutlinedButton(
              onPressed: () async {
                final r = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
                if (r != null) setState(() => time = '${pad2(r.hour)}:${pad2(r.minute)}');
              },
              child: Text(time.isEmpty ? '设置提醒' : '每天 $time 提醒')),
          if (time.isNotEmpty) TextButton(onPressed: () => setState(() => time = ''), child: const Text('不提醒')),
        ]),
        const SizedBox(height: 20),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ]),
    );
  }
}
