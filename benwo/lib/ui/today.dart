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

  Widget _task(Goal g, TaskItem k) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Opacity(
        opacity: k.skip ? 0.5 : 1,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 70,
              child: Text(
                k.time,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kRed, height: 1.1),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    k.title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      decoration: k.done ? TextDecoration.lineThrough : null,
                      color: k.done ? muted : null,
                    ),
                  ),
                  if (k.how.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(k.how)),
                  if (k.tip.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Muted('为什么：${k.tip}')),
                  Padding(padding: const EdgeInsets.only(top: 4), child: Muted('${k.min} 分钟')),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!k.done && !k.skip && widget.store.session == null)
                        FilledButton.tonal(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FocusPage(store: widget.store, task: k),
                            ),
                          ),
                          child: const Text('专注做'),
                        ),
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
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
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
    final sess = s.session;
    final habitsToday = s.habits.where((h) => !h.archived && h.on(t)).toList();
    final evening = DateTime.now().hour >= 18;
    final reviewed = s.reviewOf(t) != null;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          color: kRed,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 6, 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${mdCn(t)} ${weekdayCn(t)}', style: const TextStyle(color: Colors.white70, fontSize: 15)),
                          ),
                          IconButton(
                            tooltip: '我的',
                            icon: const Icon(Icons.person_outline, color: Colors.white),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MePage(store: s, page: true))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        g.title,
                        style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.1),
                      ),
                      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(g.deadline) && g.deadline.compareTo(t) >= 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '离截止还有 ${daysBetween(t, g.deadline)} 天',
                            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                      if (w != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('本周目标：${w.target.isEmpty ? w.focus : w.target}', style: const TextStyle(color: Colors.white, fontSize: 15)),
                        ),
                    ],
                  ),
                ),
              ),
              Text(
                tasks.isEmpty ? '休' : '${(done * 100 / tasks.length).round()}%',
                style: const TextStyle(color: Colors.white, fontSize: 76, fontWeight: FontWeight.w800, height: 0.9),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _onboard(),
              _adaptNotice(),
              CountdownCard(store: s, onChanged: () => setState(() {})),
              if (sess != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionPage(store: s))),
                    child: Text(
                      sess.over
                          ? '${sess.kind == 'meet' ? '见面' : '专注'}结束了，点这里记一下'
                          : '${sess.kind == 'meet' ? '见面中' : '专注中'}：${sess.title.isEmpty ? '点这里看剩余时间' : sess.title}',
                    ),
                  ),
                ),
              if (evening && !reviewed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DayReviewPage(store: s))),
                    child: const Text('花 2 分钟复盘今天'),
                  ),
                ),
              const Muted('做完点「完成」。今天实在做不了就点「跳过」，漏一天不影响习惯的形成。'),
              if (tasks.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(day != null ? '今天是休息日，好好恢复。' : '今天没有安排任务。')),
              ...tasks.map((k) => _task(g, k)),
              if (needRoll) ...[
                const SizedBox(height: 16),
                const Muted('后面还没有安排任务。'),
                const SizedBox(height: 8),
                FilledButton(onPressed: widget.onRoll, child: const Text('让 AI 排接下来3天')),
              ],
              Row(
                children: [
                  const Expanded(child: H2('习惯打卡')),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HabitsPage(store: s))),
                    child: Text(s.habits.isEmpty ? '添加习惯' : '管理'),
                  ),
                ],
              ),
              if (habitsToday.isEmpty) const Muted('还没有今天要做的习惯。点「添加习惯」，挂在一件每天都做的事后面。'),
              ...habitsToday.map((h) => HabitTile(store: s, h: h)),
              const H2('今天的小挑战'),
              ChallengeCard(store: s),
              const H2('卡住时怎么办'),
              Box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Muted('状态很差时的最低版本'),
                    Text(p?.minVersion.isNotEmpty == true ? p!.minVersion : '只做5分钟，复习昨天学过的一小部分。'),
                    const SizedBox(height: 10),
                    const Muted('提前想好的应对'),
                    ...((p?.ifthen.isNotEmpty == true ? p!.ifthen : ['如果不想开始，我就先只做5分钟。']).map((x) => Text('· $x'))),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PracticePage(store: s, mode: 'blank'),
                            ),
                          ),
                          child: const Text('留白1分钟'),
                        ),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PracticePage(store: s, mode: 'read'),
                            ),
                          ),
                          child: const Text('读10分钟'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const H2('今天有变化？'),
              TextField(
                controller: change,
                maxLines: 3,
                decoration: const InputDecoration(hintText: '比如：下午临时要开会，晚上只有30分钟'),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: busy ? null : () => _adjust(g), child: Text(busy ? 'AI 正在调整…' : '让 AI 调整今天')),
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: LinearProgressIndicator(color: kRed),
                ),
              if (!evening || reviewed) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DayReviewPage(store: s))),
                  child: Text(reviewed ? '看看今天的复盘' : '今天的复盘'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
