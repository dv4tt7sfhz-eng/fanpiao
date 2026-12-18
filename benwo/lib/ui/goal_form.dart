// 填作息 + 写目标 → AI 生成计划。第一次打开 App 时就是这一页。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';

class GoalFormPage extends StatefulWidget {
  final AppStore store;
  final bool first;
  final bool profileOnly;
  const GoalFormPage({super.key, required this.store, this.first = false, this.profileOnly = false});
  @override
  State<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends State<GoalFormPage> {
  late final Profile p = widget.store.profile ?? Profile();
  late final wake = TextEditingController(text: p.wake);
  late final sleep = TextEditingController(text: p.sleep);
  late final busy = TextEditingController(text: p.busy);
  late final notes = TextEditingController(text: p.notes);
  late String focus = p.focus;
  final title = TextEditingController(), target = TextEditingController(), level = TextEditingController();
  final why = TextEditingController(), obs = TextEditingController(), deadline = TextEditingController();
  int days = 5, minutes = 30;
  bool busyAi = false;
  String status = '';

  Future<void> _pickTime(TextEditingController c) async {
    final parts = c.text.split(':');
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 7, minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0));
    if (t != null) c.text = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: DateTime(now.year + 5), initialDate: now.add(const Duration(days: 90)));
    if (d != null) deadline.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  void _saveProfile() {
    widget.store.profile = Profile(wake: wake.text, sleep: sleep.text, busy: busy.text.trim(), focus: focus, notes: notes.text.trim());
  }

  Future<void> _submit() async {
    final s = widget.store;
    _saveProfile();
    if (widget.profileOnly) {
      await s.save();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (title.text.trim().isEmpty) {
      setState(() => status = '先写下你想达成什么。');
      return;
    }
    final g = Goal(
        title: title.text.trim(),
        target: target.text.trim(),
        deadline: deadline.text.trim(),
        level: level.text.trim(),
        why: why.text.trim(),
        obs: obs.text.trim(),
        days: days,
        minutes: minutes);
    setState(() {
      busyAi = true;
      status = 'AI 正在排计划，大约需要半分钟到一分钟…';
    });
    final r = await Planner.create(s, g);
    s.goals.add(g);
    s.activeId = g.id;
    await s.save();
    if (!mounted) return;
    setState(() => busyAi = false);
    toast(context, r.message);
    if (!widget.first) Navigator.of(context).pop();
  }

  Widget _field(String label, TextEditingController c, {String hint = '', int lines = 1, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: c,
          maxLines: lines,
          readOnly: onTap != null,
          onTap: onTap,
          decoration: InputDecoration(labelText: label, hintText: hint, floatingLabelBehavior: FloatingLabelBehavior.always),
        ),
      );

  Widget _chips<T>(String label, List<T> values, T current, String Function(T) text, void Function(T) onSel) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: values
                  .map((v) => ChoiceChip(label: Text(text(v)), selected: v == current, onSelected: (_) => setState(() => onSel(v))))
                  .toList()),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final body = ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
      if (widget.first) ...[
        const SizedBox(height: 12),
        const Text('本我', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: Ac.blue, height: 1.05)),
        const SizedBox(height: 8),
        const Muted('在碎片化的时代，帮你守住注意力、一步步达成目标。先告诉我你的作息和目标，AI 会把它拆成每天能做的小任务。'),
      ],
      const H2('你的作息'),
      const Muted('AI 只会把任务排在你的空闲时间里。'),
      Row(children: [
        Expanded(child: _field('一般几点起床', wake, onTap: () => _pickTime(wake))),
        const SizedBox(width: 12),
        Expanded(child: _field('一般几点睡觉', sleep, onTap: () => _pickTime(sleep))),
      ]),
      _field('固定要做的事（上课、吃饭、通勤等）', busy, hint: '比如：周一到周五 8:00-12:00、14:00-17:30 上课', lines: 3),
      _chips<String>('精力最好的时段', ['早上', '上午', '下午', '晚上'], focus, (v) => v, (v) => focus = v),
      _field('其他情况（可以不填）', notes, hint: '比如：周三晚上有社团活动'),
      if (!widget.profileOnly) ...[
        const H2('你的目标'),
        const Muted('这一页用的是心理学里很有效的「WOOP」方法：先想清楚愿望和做到后的样子，再想清楚最可能拦住你的障碍，'
            'AI 会帮你提前写好「如果……我就……」的应对办法。研究发现，只想美好结果反而容易放弃；同时想到障碍和对策，更容易坚持下来。'),
        const SizedBox(height: 8),
        _field('想达成什么', title, hint: '比如：学英语'),
        _field('具体想做到什么程度', target, hint: '比如：半年后能看懂简单的英文文章'),
        _field('截止日期（可以不填）', deadline, onTap: _pickDate),
        _field('现在的水平', level, hint: '比如：零基础，只认识少量单词'),
        _field('为什么想做这件事', why, hint: '比如：想看懂专业的英文资料'),
        _field('最可能拦住你的是什么', obs, hint: '比如：一回宿舍就想刷短视频'),
        _chips<int>('每周练几天', [3, 4, 5, 6, 7], days, (v) => '$v 天', (v) => days = v),
        _chips<int>('每天最多花多少分钟', [15, 30, 45, 60, 90, 120], minutes, (v) => '$v 分钟', (v) => minutes = v),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: busyAi ? null : _submit,
        child: Text(widget.profileOnly ? '保存作息' : (busyAi ? 'AI 正在排计划…' : '让 AI 生成计划')),
      ),
      if (busyAi) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: Ac.blue)),
      if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Muted(status)),
    ]);
    return Tinted(color: Ac.blue, child: Scaffold(
      appBar: widget.first ? null : AppBar(title: Text(widget.profileOnly ? '我的作息' : '新目标')),
      body: SafeArea(child: body),
    ));
  }
}
