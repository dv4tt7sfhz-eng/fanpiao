// 「目标和计划」页：今天的任务、本周目标、接下来3天、按完成情况排下3天、长期安排、切换目标。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';
import 'goal_form.dart';
import 'lock_pages.dart';
import 'review.dart';

class PlanPage extends StatefulWidget {
  final AppStore store;
  const PlanPage({super.key, required this.store});
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  /// 雪岭上的灯：今天做完几成就亮几成
  final lanterns = SceneControl();
  final extra = TextEditingController();
  bool busy = false;

  final change = TextEditingController();
  bool adjusting = false;
  final open = <TaskItem>{};

  @override
  void initState() {
    super.initState();
    _light();
  }

  @override
  void dispose() {
    lanterns.dispose();
    super.dispose();
  }

  /// light 是画面里的高度：这条线以上的灯不亮（0.75 一盏没亮，0.13 全亮）
  void _light() {
    final g = widget.store.active;
    final tasks = g == null ? const <TaskItem>[] : (widget.store.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]);
    final ratio = tasks.isEmpty ? 0.0 : tasks.where((k) => k.done).length / tasks.length;
    final y = 0.75 - 0.62 * ratio;
    if (y != lanterns.light) lanterns.set(light: y);
  }

  Future<void> _adjust(Goal g) async {
    if (change.text.trim().isEmpty) {
      toast(context, '先写一句今天有什么变化。');
      return;
    }
    setState(() => adjusting = true);
    try {
      final r = await Planner.adjustToday(widget.store, g, change.text.trim());
      change.clear();
      await widget.store.save();
      if (mounted) toast(context, r.message);
    } catch (e) {
      if (mounted) toast(context, '$e。可以先手动跳过今天做不了的任务。');
    }
    if (mounted) setState(() => adjusting = false);
  }

  void _toggleDone(TaskItem k) {
    k.done = !k.done;
    k.skip = false;
    k.doneAt = k.done ? DateTime.now().millisecondsSinceEpoch : null;
    widget.store.save();
    setState(() {});
  }

  void _toggleSkip(TaskItem k) {
    k.skip = !k.skip;
    if (k.skip) k.done = false;
    widget.store.save();
    setState(() {});
  }

  /// 今天的安排：一行一件事，点左边的圆圈完成；点这一行展开看做法和按钮
  Widget _timeline(List<TaskItem> tasks) {
    final c = Bw.of(context);
    final s = widget.store;
    final rows = <Widget>[];
    for (final k in tasks) {
      final expanded = open.contains(k);
      if (rows.isNotEmpty) rows.add(Padding(padding: const EdgeInsets.only(left: 58), child: Divider(height: 1, thickness: 0.6, color: c.hairline)));
      rows.add(Opacity(
        opacity: k.skip ? 0.45 : 1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Press(
            scale: 0.99,
            onTap: () => setState(() => expanded ? open.remove(k) : open.add(k)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
              child: Row(children: [
                Press(
                  onTap: () => _toggleDone(k),
                  child: Semantics(
                    label: k.done ? '已完成' : '完成',
                    child: AnimatedContainer(
                      duration: M.fast,
                      width: 28,
                      height: 28,
                      margin: const EdgeInsets.only(right: 12, left: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: k.done ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kSilver) : null,
                        border: k.done ? null : Border.all(color: c.ink3, width: 1.6),
                                              ),
                      child: k.done ? const Icon(Icons.check_rounded, size: 18, color: kOnAccent) : null,
                    ),
                  ),
                ),
                SizedBox(width: MediaQuery.textScalerOf(context).scale(46), child: Text(k.time, style: Tx.number(14, color: c.ink2, weight: FontWeight.w600))),
                Expanded(
                  child: Text(k.title,
                      maxLines: expanded ? 4 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: Tx.callout.copyWith(
                        color: k.done ? c.ink3 : c.ink,
                        fontWeight: FontWeight.w600,
                        decoration: k.done ? TextDecoration.lineThrough : null,
                      )),
                ),
                const SizedBox(width: 6),
                Text('${k.min}分', style: Tx.footnote.copyWith(color: c.ink2)),
                AnimatedRotation(
                  turns: expanded ? 0.25 : 0,
                  duration: M.fast,
                  child: Icon(Icons.chevron_right_rounded, color: c.ink3, size: 20),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: M.normal,
            curve: M.curve,
            alignment: Alignment.topCenter,
            child: !expanded
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(58, 0, 14, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (k.how.isNotEmpty) Text(k.how, style: Tx.callout.copyWith(color: c.ink)),
                      if (k.tip.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('为什么：${k.tip}', style: Tx.footnote.copyWith(color: c.ink2))),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (!k.done && !k.skip && s.session == null)
                          PrimaryButton('专注做', expand: false, height: 42, onPressed: () => _push(FocusPage(store: s, task: k))),
                        GlassButton(k.skip ? '撤销跳过' : '跳过', expand: false, height: 42, color: c.ink2, onPressed: () => _toggleSkip(k)),
                      ]),
                    ]),
                  ),
          ),
        ]),
      ));
    }
    return Glass(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: rows));
  }

  Future<void> _delete(Goal g) async {
    final s = widget.store;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('删除这个目标？'),
        content: Text('「${g.title}」的计划和打卡记录都会删掉，不能恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除', style: TextStyle(color: kDanger))),
        ],
      ),
    );
    if (ok != true) return;
    s.goals.removeWhere((x) => x.id == g.id);
    if (s.activeId == g.id) s.activeId = s.goals.isEmpty ? null : s.goals.first.id;
    await s.save();
    if (mounted) setState(() {});
  }

  /// 切换和新建目标
  Widget _goals() {
    final s = widget.store;
    final c = Bw.of(context);
    return GroupList(children: [
      for (final g in s.goals)
        GroupRow(
          leading: Icon(g.id == s.active?.id ? CupertinoIcons.largecircle_fill_circle : CupertinoIcons.circle, color: kAccent, size: 22),
          title: g.title,
          subtitle: g.target.isEmpty ? '每周 ${g.days} 天，每天 ${g.minutes} 分钟' : g.target,
          trailing: IconButton(icon: Icon(CupertinoIcons.trash, color: c.ink2, size: 19), tooltip: '删除', onPressed: () => _delete(g)),
          onTap: () async {
            s.activeId = g.id;
            await s.save();
            if (mounted) setState(() {});
          },
        ),
      GroupRow(leading: const Icon(CupertinoIcons.add_circled, color: kAccent, size: 22), title: '新建目标', onTap: () => _push(GoalFormPage(store: s))),
    ]);
  }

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
    final c = Bw.of(context);
    _light();
    if (g == null) {
      return _page([
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('还没有目标。写一个想做到的事，它会拆成每天能做的小任务。', style: Tx.callout.copyWith(color: c.ink)),
            const SizedBox(height: 14),
            PrimaryButton('新建目标', onPressed: () => _push(GoalFormPage(store: s))),
          ]),
        ),
      ]);
    }
    final t = todayStr();
    final p = g.plan;
    final n = s.weekNo(g, t);
    final w = s.currentWeek(g, t);
    final total = p?.weeks.length ?? 0;
    final days = (p?.days ?? []).where((d) => d.date.compareTo(t) >= 0).toList()..sort((a, b) => a.date.compareTo(b.date));
    final start = p?.start ?? t;
    final phaseNow = _phaseIndex(p, n);
    final today = [...?s.dayOf(g, t)?.tasks]..sort((a, b) => a.time.compareTo(b.time));
    return _page(actions: [
      RoundGlass(CupertinoIcons.chart_bar, tip: '目标复盘', onTap: () => _push(GoalReviewPage(store: s, goal: g))),
    ], [
        Text(g.title, style: Tx.title2.copyWith(color: c.ink)),
        if (g.target.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(g.target, style: Tx.footnote.copyWith(color: c.ink2))),
        if (total > 0) ...[
          const SizedBox(height: 14),
          _weeksBar(n, total),
        ],
        const SectionLabel('今天的安排', top: 22),
        if (today.isEmpty)
          Glass(child: Text(s.dayOf(g, t) != null ? '今天是休息日，好好恢复。' : '今天没有安排任务。', style: Tx.callout.copyWith(color: c.ink2)))
        else ...[
          _timeline(today),
          Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 0), child: Text('做完点圆圈。今天实在做不了就「跳过」。', style: Tx.footnote.copyWith(color: c.ink2))),
        ],
        if (p?.summary.isNotEmpty == true) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text(p!.summary, style: Tx.callout.copyWith(color: c.ink2))),
        if (p?.by == 'tpl')
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Glass(tint: kAccent, child: Text('这份计划是内置模板，填好 AI 设置后点「排接下来3天」就会换成 AI 的安排。', style: Tx.footnote.copyWith(color: c.ink))),
          ),
        const SectionLabel('本周目标', top: 22),
        Glass(
          tint: kAccent,
          child: w == null
              ? Text('还没有每周的长期安排。点下面的「排接下来3天」，AI 会顺便补上。', style: Tx.callout.copyWith(color: c.ink2))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Pill(w.when.isEmpty ? '第$n周' : w.when, icon: Icons.flag_rounded, color: kAccent, filled: true),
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
          child: Text('详细任务只排最近3天，做完再按完成情况排下3天。', style: Tx.footnote.copyWith(color: c.ink2)),
        ),
        const SectionLabel('今天有变化？'),
        TextField(controller: change, maxLines: 3, decoration: const InputDecoration(hintText: '比如：下午临时要开会，晚上只有30分钟')),
        const SizedBox(height: 12),
        GlassButton(adjusting ? 'AI 正在调整…' : '让 AI 调整今天', onPressed: adjusting ? null : () => _adjust(g)),
        if (adjusting) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
        const SectionLabel('状态很差的时候'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('最低版本', style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(p?.minVersion.isNotEmpty == true ? p!.minVersion : '只做5分钟，复习昨天学过的一小部分。', style: Tx.callout.copyWith(color: c.ink)),
            const SizedBox(height: 12),
            Text('提前想好的应对', style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            for (final x in (p?.ifthen.isNotEmpty == true ? p!.ifthen : const ['如果不想开始，我就先只做5分钟。'])) Text('· $x', style: Tx.callout.copyWith(color: c.ink)),
          ]),
        ),
        const SectionLabel('排接下来 3 天'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('AI 会看你最近完成和跳过了什么，结合这周的长期目标，重新排接下来3天。', style: Tx.footnote.copyWith(color: c.ink2)),
            const SizedBox(height: 12),
            TextField(controller: extra, maxLines: 2, decoration: const InputDecoration(hintText: '想补充什么（可以不填），比如：单词太多了背不完')),
            const SizedBox(height: 12),
            PrimaryButton(busy ? 'AI 正在排…' : '排接下来3天', onPressed: busy ? null : roll),
            if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kAccent)),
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
        const SectionLabel('我的目标'),
        _goals(),
      ]);
  }

  Widget _page(List<Widget> children, {List<Widget> actions = const []}) =>
      ScenePage(scene: 'plan', title: '目标和计划', control: lanterns, actions: actions, children: children);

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
              color: kAccent,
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
                color: now || past ? kAccent : c.fill,
              ),
              child: past
                  ? const Icon(Icons.check_rounded, size: 17, color: kOnAccent)
                  : Text('${i + 1}', style: Tx.number(14, color: now ? kOnAccent : c.ink2)),
            ),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: past ? kAccent.withValues(alpha: 0.5) : c.hairline)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16, top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.when, style: Tx.caption.copyWith(color: now ? kAccent : c.ink2)),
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
      decoration: now ? ShapeDecoration(shape: squircle(18), color: kAccent.withValues(alpha: 0.1)) : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(86),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.when.isEmpty ? '第${i + 1}周' : x.when, style: Tx.callout.copyWith(color: now ? kAccent : c.ink, fontWeight: FontWeight.w700)),
            if (i < 26) Text('${mdCn(ws)}–${mdCn(addDays(ws, 6))}', style: Tx.caption.copyWith(color: c.ink2)),
            if (now) const Padding(padding: EdgeInsets.only(top: 4), child: Pill('本周', color: kAccent, filled: true)),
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
      tint: today ? kAccent : null,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${mdCn(d.date)} ${weekdayCn(d.date)}', style: Tx.headline.copyWith(color: c.ink)),
          if (today) ...[const SizedBox(width: 8), const Pill('今天', color: kAccent, filled: true)],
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
                Text('${k.min}分', style: Tx.footnote.copyWith(color: c.ink2)),
              ]),
            )),
      ]),
    );
  }
}
