// 「今天」页：正在进行的专注、今天的任务（可以一键专注）、习惯打卡、今日小挑战、
// 卡住时怎么办、今天有变化让 AI 调整、晚上复盘。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'bigfive_page.dart';
import 'brain_page.dart';
import 'common.dart';
import 'countdown.dart';
import 'growth.dart';
import 'habits.dart';
import 'lock_pages.dart';
import 'people.dart';
import 'urge.dart';
import 'me.dart';
import 'practice.dart';
import 'review.dart';
import 'rules_page.dart';

class TodayPage extends StatefulWidget {
  final AppStore store;
  final VoidCallback onRoll;
  final void Function(int tab)? onTab;
  const TodayPage({super.key, required this.store, required this.onRoll, this.onTab});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  final change = TextEditingController();
  bool busy = false;
  bool guardOn = true;

  @override
  void initState() {
    super.initState();
    _checkGuard();
  }

  Future<void> _checkGuard() async {
    if (!Guard.android) return;
    final st = await Guard.status();
    if (mounted) setState(() => guardOn = st['accessibility'] == true);
  }

  /// 规则今天自动调过：告诉你调了什么、为什么
  Widget _adaptNotice() {
    final s = widget.store;
    final t = todayStr();
    final today = s.adaptLog.where((x) => x['date'] == t).toList();
    if (today.isEmpty || s.adaptSeen == t) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('锁机规则自动调整了', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          ...today.map((x) => Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('「${x['name']}」${x['loose'] == true ? '放松' : '收紧'}：${x['change']}。${x['why']}。'))),
          Row(children: [
            TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RulesPage(store: s))).then((_) => setState(() {})),
                child: const Text('去看规则')),
            TextButton(
                onPressed: () async {
                  s.adaptSeen = t;
                  await s.save();
                  if (mounted) setState(() {});
                },
                child: const Text('知道了')),
          ]),
        ]),
      ),
    );
  }

  /// 上手清单：刚开始用时一步步带着做，做完或关掉就不再出现
  Widget _onboard() {
    final s = widget.store;
    final steps = <(String, String, bool, VoidCallback)>[
      if (Guard.android) ('打开守护', '在「守护」页打开无障碍等权限，拦截和识别才会生效。', guardOn, () => widget.onTab?.call(2)),
      if (Guard.android)
        (
          '下载本地大脑',
          '手机里的 AI，每 30 秒判断你在做什么。建议连 Wi-Fi 下载。',
          s.brain.enabled,
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BrainPage(store: s))).then((_) => _checkGuard()),
        ),
      if (Guard.android)
        (
          '选你最想改的毛病',
          '比如「晚上停不下来」「色情内容」，相关的脑科学锁机规则会自动收紧。',
          s.guard.problems.isNotEmpty,
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RulesPage(store: s))).then((_) => setState(() {})),
        ),
      (
        '做一次大五人格测试',
        '5 分钟，找到最不擅长的一面，每天给你一个小挑战。',
        s.bigFive.isNotEmpty,
        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BigFiveTestPage(store: s))),
      ),
      (
        '添加一个习惯',
        '挂在一件每天都会做的事后面，比如「吃完早饭后背 10 个单词」。',
        s.habits.isNotEmpty,
        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitEditPage(store: s))),
      ),
    ];
    if (s.onboardDone || steps.every((x) => x.$3)) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Box(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('上手清单', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => s.onboardDone = true);
                      s.save();
                    },
                    child: const Text('不用了'),
                  ),
                ],
              ),
              ...steps.map(
                (x) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(x.$3 ? Icons.check_circle : Icons.radio_button_unchecked, color: x.$3 ? kGood : kRed),
                  title: Text(
                    x.$1,
                    style: TextStyle(fontWeight: FontWeight.w700, decoration: x.$3 ? TextDecoration.lineThrough : null),
                  ),
                  subtitle: x.$3 ? null : Muted(x.$2),
                  trailing: x.$3 ? null : const Icon(Icons.chevron_right),
                  onTap: x.$3 ? null : x.$4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) {
        if (mounted) setState(() {});
      });

  void _toggleDone(TaskItem k) {
    k.done = !k.done;
    k.skip = false;
    k.doneAt = k.done ? DateTime.now().millisecondsSinceEpoch : null;
    widget.store.save();
  }

  void _toggleSkip(TaskItem k) {
    k.skip = !k.skip;
    if (k.skip) k.done = false;
    widget.store.save();
  }

  final open = <TaskItem>{};

  /// 顶部主视觉：一颗玻璃球，里面的橙色液体 = 今天完成了多少；旁边是目标
  Widget _hero(Goal g, String t, int done, int total) {
    final c = Bw.of(context);
    final ratio = total == 0 ? 0.0 : done / total;
    final w = widget.store.currentWeek(g, t);
    final hasDeadline = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(g.deadline) && g.deadline.compareTo(t) >= 0;
    final level = (ratio * 10).round().clamp(0, 10).toString().padLeft(2, '0');
    final heroSize = (MediaQuery.sizeOf(context).width * 0.42).clamp(130.0, 180.0);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Press(
        onTap: () => widget.onTab?.call(1),
        scale: 0.985,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Hero3D('today_orb_$level', size: heroSize, fallback: GlassOrb(size: heroSize * 0.76, fill: ratio)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.title2.copyWith(color: c.ink)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (hasDeadline) Pill('离截止 ${daysBetween(t, g.deadline)} 天', icon: Icons.flag_rounded, color: kRed, filled: true),
              ]),
              if (w != null) ...[
                const SizedBox(height: 8),
                Text('本周：${w.target.isEmpty ? w.focus : w.target}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.footnote.copyWith(color: c.ink2)),
              ],
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(total == 0 ? '休' : '${(ratio * 100).round()}', style: Tx.number(46, color: c.ink)),
                if (total > 0) Text('%', style: Tx.number(22, color: c.ink2, weight: FontWeight.w600)),
                const SizedBox(width: 8),
                Flexible(child: Text(total == 0 ? '今天休息' : '今天完成 $done/$total', style: Tx.footnote.copyWith(color: c.ink2))),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  /// 「下一件事」：只突出一件事，做完再看下一件（减少选择、降低开始的阻力）
  Widget _next(TaskItem k) {
    final c = Bw.of(context);
    final s = widget.store;
    return Glass(
      tint: kRed,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill(k.time, icon: Icons.schedule_rounded, color: kRed, filled: true),
          const SizedBox(width: 6),
          Pill('${k.min} 分钟'),
        ]),
        const SizedBox(height: 12),
        Text(k.title, style: Tx.title3.copyWith(color: c.ink, fontWeight: FontWeight.w700)),
        if (k.how.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(k.how, style: Tx.callout.copyWith(color: c.ink))),
        if (k.tip.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.psychology_alt_rounded, size: 16, color: c.ink2)),
              const SizedBox(width: 6),
              Expanded(child: Text('为什么：${k.tip}', style: Tx.footnote.copyWith(color: c.ink2))),
            ]),
          ),
        const SizedBox(height: 16),
        Row(children: [
          if (s.session == null) ...[
            Expanded(flex: 3, child: PrimaryButton('专注做', icon: Icons.play_arrow_rounded, onPressed: () => _push(FocusPage(store: s, task: k)))),
            const SizedBox(width: 10),
          ],
          Expanded(flex: 2, child: GlassButton('完成', onPressed: () => _toggleDone(k))),
        ]),
        Align(
          alignment: Alignment.center,
          child: TextButton(onPressed: () => _toggleSkip(k), child: Text('跳过', style: TextStyle(color: c.ink2))),
        ),
      ]),
    );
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
                        gradient: k.done ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kRedLight, kRed]) : null,
                        border: k.done ? null : Border.all(color: c.ink3, width: 1.6),
                        boxShadow: k.done ? [BoxShadow(color: kRed.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))] : null,
                      ),
                      child: k.done ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
                    ),
                  ),
                ),
                SizedBox(width: 50, child: Text(k.time, style: Tx.number(15, color: c.ink2, weight: FontWeight.w600))),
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
                const SizedBox(width: 8),
                Text('${k.min}分', style: Tx.footnote.copyWith(color: c.ink3)),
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
                          SizedBox(width: 120, child: PrimaryButton('专注做', height: 42, onPressed: () => _push(FocusPage(store: s, task: k)))),
                        SizedBox(width: 104, child: GlassButton(k.skip ? '撤销跳过' : '跳过', height: 42, color: c.ink2, onPressed: () => _toggleSkip(k))),
                      ]),
                    ]),
                  ),
          ),
        ]),
      ));
    }
    return Glass(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: rows));
  }

  /// 卡住的时候：四个去处（冲动冲浪 / 留白 / 阅读 / 找人聊天）
  Widget _stuck(Plan? p) {
    final c = Bw.of(context);
    final s = widget.store;
    Widget tile(String icon, IconData fb, String title, String sub, Widget page) => Expanded(
          child: Glass(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            onTap: () => _push(page),
            child: Row(children: [
              Icon3D(icon, fallback: fb, size: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.callout.copyWith(color: c.ink, fontWeight: FontWeight.w700)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: c.ink2)),
                ]),
              ),
            ]),
          ),
        );
    return Column(children: [
      Row(children: [
        tile('icon_wave', Icons.waves_rounded, '冲动冲浪', '看着它退下去', UrgePage(store: s)),
        const SizedBox(width: R.gap),
        tile('icon_stones', Icons.spa_rounded, '留白1分钟', '什么都不做', PracticePage(store: s, mode: 'blank')),
      ]),
      const SizedBox(height: R.gap),
      Row(children: [
        tile('icon_book', Icons.menu_book_rounded, '读10分钟', '换个慢节奏', PracticePage(store: s, mode: 'read')),
        const SizedBox(width: R.gap),
        tile('icon_bubbles', Icons.forum_rounded, '找人聊天', '联系一个真人', PeoplePage(store: s)),
      ]),
      const SizedBox(height: R.gap),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('状态很差时的最低版本', style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(p?.minVersion.isNotEmpty == true ? p!.minVersion : '只做5分钟，复习昨天学过的一小部分。', style: Tx.callout.copyWith(color: c.ink)),
          const SizedBox(height: 12),
          Text('提前想好的应对', style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          ...((p?.ifthen.isNotEmpty == true ? p!.ifthen : ['如果不想开始，我就先只做5分钟。'])
              .map((x) => Padding(padding: const EdgeInsets.only(top: 2), child: Text('· $x', style: Tx.callout.copyWith(color: c.ink))))),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final g = s.active;
    if (g == null) return const SizedBox();
    final c = Bw.of(context);
    final t = todayStr();
    final day = s.dayOf(g, t);
    final tasks = [...?day?.tasks]..sort((a, b) => a.time.compareTo(b.time));
    final done = tasks.where((k) => k.done).length;
    final hasFuture = (g.plan?.days ?? []).any((d) => d.date.compareTo(t) > 0);
    final needRoll = !hasFuture && tasks.every((k) => k.done || k.skip);
    final sess = s.session;
    final habitsToday = s.habits.where((h) => !h.archived && h.on(t)).toList();
    final evening = DateTime.now().hour >= 18;
    final reviewed = s.reviewOf(t) != null;
    final next = tasks.where((k) => !k.done && !k.skip).firstOrNull;
    return TabPage(
      overline: '${mdCn(t)} ${weekdayCn(t)}',
      title: '今天',
      actions: [GlassCircle(icon: Icons.person_rounded, tooltip: '我的', onTap: () => _push(MePage(store: s, page: true)))],
      hero: _hero(g, t, done, tasks.length),
      children: [
        const SizedBox(height: 14),
        _onboard(),
        _adaptNotice(),
        if (sess != null)
          Padding(
            padding: const EdgeInsets.only(bottom: R.gap),
            child: Glass(
              tint: kRed,
              onTap: () => _push(SessionPage(store: s)),
              child: Row(children: [
                Icon3D('icon_focus', fallback: Icons.timelapse_rounded, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    sess.over
                        ? '${sess.kind == 'meet' ? '见面' : '专注'}结束了，点这里记一下'
                        : '${sess.kind == 'meet' ? '见面中' : '专注中'}：${sess.title.isEmpty ? '点这里看剩余时间' : sess.title}',
                    style: Tx.callout.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.ink3),
              ]),
            ),
          ),
        if (evening && !reviewed)
          Padding(
            padding: const EdgeInsets.only(bottom: R.gap),
            child: GlassButton('花 2 分钟复盘今天', icon: Icons.edit_note_rounded, onPressed: () => _push(DayReviewPage(store: s))),
          ),
        if (next != null) ...[
          SectionLabel('下一件事', top: 10),
          _next(next),
        ],
        SectionLabel('今天的安排', action: '全部计划', onAction: () => widget.onTab?.call(1)),
        if (tasks.isEmpty)
          Glass(child: Text(day != null ? '今天是休息日，好好恢复。' : '今天没有安排任务。', style: Tx.callout.copyWith(color: c.ink2)))
        else
          _timeline(tasks),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
          child: Text('做完点圆圈。今天实在做不了就「跳过」，漏一天不影响习惯的形成。', style: Tx.footnote.copyWith(color: c.ink3)),
        ),
        if (needRoll) ...[
          const SizedBox(height: 14),
          PrimaryButton('让 AI 排接下来 3 天', icon: Icons.auto_awesome_rounded, onPressed: widget.onRoll),
        ],
        const SizedBox(height: R.gap),
        CountdownCard(store: s, onChanged: () => setState(() {})),
        SectionLabel('习惯', action: s.habits.isEmpty ? '添加习惯' : '管理', onAction: () => _push(HabitsPage(store: s)), top: 18),
        if (habitsToday.isEmpty)
          Glass(child: Text('还没有今天要做的习惯。点「添加习惯」，挂在一件每天都做的事后面。', style: Tx.callout.copyWith(color: c.ink2)))
        else
          Glass(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < habitsToday.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 0.6, color: c.hairline, indent: 56),
                HabitTile(store: s, h: habitsToday[i]),
              ],
            ]),
          ),
        const SectionLabel('今天的小挑战'),
        ChallengeCard(store: s),
        const SectionLabel('卡住了？'),
        _stuck(g.plan),
        const SectionLabel('今天有变化？'),
        TextField(
          controller: change,
          maxLines: 3,
          decoration: const InputDecoration(hintText: '比如：下午临时要开会，晚上只有30分钟'),
        ),
        const SizedBox(height: 12),
        PrimaryButton(busy ? 'AI 正在调整…' : '让 AI 调整今天', icon: Icons.auto_awesome_rounded, onPressed: busy ? null : () => _adjust(g)),
        if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kRed)),
        if (!evening || reviewed) ...[
          const SizedBox(height: 12),
          GlassButton(reviewed ? '看看今天的复盘' : '今天的复盘', icon: Icons.edit_note_rounded, onPressed: () => _push(DayReviewPage(store: s))),
        ],
      ],
    );
  }
}
