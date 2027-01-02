// 习惯打卡：用脑科学的方法养成习惯。
// 1. 挂在一个已有的习惯后面（「在……之后，我会……」）；2. 有一个最小版本，状态差也能做；
// 3. 第二天接着做；4. 平均要 66 天左右才会变成自动的（Lally 2010），别着急。
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import 'common.dart';

/// 今天要做的一个习惯
class HabitTile extends StatelessWidget {
  final AppStore store;
  final Habit h;
  const HabitTile({super.key, required this.store, required this.h});
  @override
  Widget build(BuildContext context) {
    final c = Bw.of(context);
    final t = todayStr();
    final done = h.doneOn(t);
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
              margin: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? kAccent : null,
                border: done ? null : Border.all(color: c.ink3, width: 1.6),
              ),
              child: done ? const Icon(Icons.check_rounded, size: 20, color: kOnAccent) : null,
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
            if (warn) Text('今天做最小版本就好。', style: Tx.footnote.copyWith(color: kAccent)),
          ]),
        ),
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
        return ScenePage(
          title: '习惯',
          bottom: PrimaryButton('新习惯', icon: Icons.add, onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitEditPage(store: store)))),
          children: [
            const Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('怎么养成习惯', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text('接在每天都做的事后面，先做最小的一点。'),
                More('1. 「吃完早饭后，我就背 10 个单词」。\n2. 准备一个最小版本：状态差时，只做 1 个也算。\n3. 漏一天没关系，第二天接着做。\n4. 研究发现，平均 66 天左右，一件事才会变成自动的。'),
              ]),
            ),
            const SizedBox(height: 12),
            if (list.any((h) => h.on(t))) ...[
              const SectionLabel('今天', top: 6),
              Glass(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(children: [for (final h in list.where((h) => h.on(t))) HabitTile(store: store, h: h)]),
              ),
              const SectionLabel('全部', top: 18),
            ],
            if (list.isEmpty) const Glass(child: Center(child: Muted('还没有习惯。点下面的「新习惯」。'))),
            ...list.map((h) => _card(context, h, t)),
          ],
        );
      },
    );
  }

  Widget _card(BuildContext context, Habit h, String t) {
    final total = h.done.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(h.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: '修改',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitEditPage(store: store, habit: h)))),
          ]),
          Muted('${h.cue.isEmpty ? '' : '${h.cue} · '}一共做到 $total 天'),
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
                  color: done ? kAccent : (on ? Bw.of(context).fill : Colors.transparent),
                  borderRadius: BorderRadius.circular(4),
                  border: d == t ? Border.all(color: kAccent, width: 2) : null,
                ),
              );
            }),
          ),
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

  String get _now => [name.text, cue.text, tiny.text, time, (days.toList()..sort()).join()].join('|');
  late final String _was;
  @override
  void initState() {
    super.initState();
    _was = _now;
  }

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
    return AskLeave(
      dirty: () => _now != _was,
      child: ScenePage(
        title: widget.habit == null ? '新习惯' : '修改习惯',
        actions: [
          if (widget.habit != null)
            RoundGlass(Icons.delete_outline, tip: '删除', onTap: () async {
              final n = widget.habit!.done.length;
              if (!await sure(context, '删除「${widget.habit!.name}」？', n > 0 ? '打过的 $n 天也会一起删掉，不能恢复。' : '删了不能恢复。', '删除')) return;
              widget.store.habits.removeWhere((x) => x.id == widget.habit!.id);
              await widget.store.save();
              if (context.mounted) Navigator.of(context).pop();
            }),
        ],
        bottom: PrimaryButton('保存', onPressed: _save),
        children: [
          if (widget.habit == null) ...[
            const Hint('点一个例子，改成你自己的：'),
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
          const Padding(padding: EdgeInsets.only(top: 4), child: Hint('选一件每天都做的事。')),
          const SizedBox(height: 12),
          TextField(controller: tiny, decoration: const InputDecoration(labelText: '最小版本', hintText: '比如：背 1 个单词')),
          const Padding(padding: EdgeInsets.only(top: 4), child: Hint('状态差时做它，也算完成。')),
          const SectionLabel('哪几天做'),
          Wrap(
              spacing: 6, runSpacing: 8,
              children: List.generate(
                  7,
                  (i) => Pick(height: 44, 
                      label: Text('周${dn[i]}'),
                      selected: days.contains(i + 1),
                      onSelected: (v) => setState(() => v ? days.add(i + 1) : (days.length > 1 ? days.remove(i + 1) : null))))),
          const SectionLabel('提醒时间（可以不设）'),
          Row(children: [
            GlassButton(time.isEmpty ? '设置提醒' : '每天 $time 提醒', expand: false, height: 44, onPressed: () async {
              final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(time.split(':').first) ?? 8, minute: int.tryParse(time.split(':').last) ?? 0));
              if (r != null) setState(() => time = '${pad2(r.hour)}:${pad2(r.minute)}');
            }),
            if (time.isNotEmpty) TextButton(onPressed: () => setState(() => time = ''), child: const Text('不提醒')),
          ]),
        ],
      ),
    );
  }
}
