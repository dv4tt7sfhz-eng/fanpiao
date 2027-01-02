// 填作息 + 写目标 → AI 生成计划；也用来单独改作息。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/care.dart';
import '../core/dates.dart';
import '../core/free.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'care.dart';
import 'common.dart';

class GoalFormPage extends StatefulWidget {
  final AppStore store;
  final bool profileOnly;

  /// 从光球那边带过来的目标
  final String title;
  const GoalFormPage({super.key, required this.store, this.profileOnly = false, this.title = ''});
  @override
  State<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends State<GoalFormPage> {
  late final Profile p = widget.store.profile ?? Profile();
  late final wake = TextEditingController(text: '${waiting?['wake'] ?? p.wake}');
  late final sleep = TextEditingController(text: '${waiting?['sleep'] ?? p.sleep}');
  late final busy = TextEditingController(text: p.busy);
  late final notes = TextEditingController(text: p.notes);
  late String focus = p.focus;
  late final title = TextEditingController(text: widget.title);
  final target = TextEditingController(), level = TextEditingController();
  final why = TextEditingController(), obs = TextEditingController(), deadline = TextEditingController();
  int days = 5, minutes = 30;
  bool busyAi = false;
  String status = '';

  String get _now => [for (final c in [wake, sleep, busy, notes, title, target, level, why, obs, deadline]) c.text].join('|') + focus;
  late final String _was;
  @override
  void initState() {
    super.initState();
    _was = _now;
  }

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

  /// 正等着生效的睡觉时间，格子里显示改后的，不然像没存上
  late final Map? waiting = widget.store.pendingGuard.where((p) => p.path == AppStore.nightPath).map((p) => p.value).whereType<Map>().firstOrNull;

  DateTime? _saveProfile() {
    final s = widget.store, busyWas = p.busy;
    // 睡觉时间没动过：等着生效的那条照旧等，不重新算
    if (waiting != null && sleep.text == waiting!['sleep'] && wake.text == waiting!['wake']) {
      s.profile = Profile(wake: p.wake, sleep: p.sleep, busy: busy.text.trim(), focus: focus, notes: notes.text.trim());
      _refit(busyWas);
      return null;
    }
    final at = s.setProfile(Profile(wake: wake.text, sleep: sleep.text, busy: busy.text.trim(), focus: focus, notes: notes.text.trim()));
    _refit(busyWas);
    return at;
  }

  /// 上课时间变了：已经排好的三天里撞上的挪开
  void _refit(String was) {
    final s = widget.store, now = DateTime.now();
    if (busy.text.trim() == was) return;
    for (final d in s.active?.plan?.days ?? const <DayPlan>[]) {
      if (d.date.compareTo(ymd(now)) >= 0) fitDay(s.profile, d, now: now);
    }
  }

  Future<void> _submit() async {
    final s = widget.store;
    final late = _saveProfile();
    if (widget.profileOnly) {
      await s.save();
      if (!mounted) return;
      if (late != null) toast(context, '新的睡觉时间 ${late.month}月${late.day}日 ${hmOf(late)} 起生效，在那以前按原来的。');
      Navigator.of(context).pop();
      return;
    }
    if (title.text.trim().isEmpty) {
      setState(() => status = '先写下你想达成什么。');
      return;
    }
    if (careFor([title, target, why, obs, level].map((c) => c.text).join(' ')) case final say?) return showCare(context, say);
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
    s.adoptSmall(g);
    s.goals.add(g);
    s.activeId = g.id;
    await s.save();
    if (!mounted) return;
    setState(() => busyAi = false);
    toast(context, r.message);
    Navigator.of(context).pop();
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
          Text(label, style: Tx.callout.copyWith(color: Bw.of(context).ink, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: values
                  .map((v) => Pick(height: 44, label: Text(text(v)), selected: v == current, onSelected: (_) => setState(() => onSel(v))))
                  .toList()),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return AskLeave(dirty: () => _now != _was, child: ScenePage(title: widget.profileOnly ? '我的作息' : '新目标', children: [
      const SectionLabel('你的作息', top: 0),
      const Hint('AI 只把任务排在你的空闲时间。'),
      Row(children: [
        Expanded(child: _field('一般几点起床', wake, onTap: () => _pickTime(wake))),
        const SizedBox(width: 12),
        Expanded(child: _field('一般几点睡觉', sleep, onTap: () => _pickTime(sleep))),
      ]),
      _field('固定要做的事（上课、吃饭等）', busy, hint: '比如：周一到周五 8:00-12:00、14:00-17:30 上课', lines: 3),
      ValueListenableBuilder(
        valueListenable: busy,
        builder: (context, v, _) {
          if (v.text.trim().isEmpty) return const SizedBox.shrink();
          final got = busyText(readBusy(v.text, wake: wake.text));
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Hint(got.isEmpty ? '没认出几点到几点。写成「周一到周五 8:00-12:00 上课」，计划才能避开。' : '计划会避开：$got'),
          );
        },
      ),
      _chips<String>('精力最好的时段', ['早上', '上午', '下午', '晚上'], focus, (v) => v, (v) => focus = v),
      _field('其他情况（可以不填）', notes, hint: '比如：周三晚上有社团活动'),
      if (!widget.profileOnly) ...[
        const SectionLabel('你的目标'),
        const Hint('写下想做到的事，和最可能拦住你的东西。'),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: More('AI 会提前写好「如果……我就……」的应对办法。同时想到障碍和对策，更容易坚持。这个做法叫 WOOP。', label: '为什么问障碍')),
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
      PrimaryButton(widget.profileOnly ? '保存作息' : (busyAi ? 'AI 正在排计划…' : '让 AI 生成计划'), onPressed: busyAi ? null : _submit),
      if (busyAi) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: kAccent)),
      if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Muted(status)),
    ]));
  }
}
