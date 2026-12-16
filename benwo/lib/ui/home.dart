// 主框架：底部五个页面（今天 / 计划 / 守护 / 成长 / 报告），「我的」在今天页右上角。第一次打开先填作息和目标。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/adapt.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'goal_form.dart';
import 'growth.dart';
import 'guard_page.dart';
import 'lock_pages.dart';
import 'people.dart';
import 'plan.dart';
import 'practice.dart';
import 'report.dart';
import 'review.dart';
import 'today.dart';
import 'urge.dart';

class HomeShell extends StatefulWidget {
  final AppStore store;
  const HomeShell({super.key, required this.store});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;
  final planKey = GlobalKey<PlanPageState>();
  final guardKey = GlobalKey<GuardPageState>();
  final reportKey = GlobalKey<ReportPageState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onResume());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // 冷静期：刚才改松的设置没有马上生效，告诉一声
    final n = widget.store.justDelayed;
    if (n > 0) {
      widget.store.justDelayed = 0;
      final h = widget.store.guard.coolHours;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('有 $n 处改松的设置进了冷静期，${h > 0 ? '$h 小时后' : '稍后'}才生效。在「守护」页可以看到、可以撤回。'),
        duration: const Duration(seconds: 5),
      ));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _onResume();
  }

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p));

  /// 回到 App 时：iOS 检查临时放行是否到期；同步拦截页上提前结束的锁机；看是不是从拦截页的「去处」或通知跳过来的
  Future<void> _onResume() async {
    final s = widget.store;
    if (Guard.ios) await Guard.relockIfNeeded();
    if (Guard.android) {
      final d = await Guard.data();
      await s.syncSession(d);
      final before = s.adaptDay;
      await RuleAdapt.daily(s, d);
      if (s.adaptDay != before) await s.save();
    }
    // 冷静期到点的改动，现在生效
    final now = DateTime.now().millisecondsSinceEpoch;
    if (s.pendingGuard.any((p) => p.at <= now)) await s.save();
    await Guard.pushConfig(s);
    guardKey.currentState?.refresh();
    reportKey.currentState?.refresh();
    final r = await Guard.takeRoute();
    if (!mounted) return;
    if (r == null || r.isEmpty) {
      if (s.session?.over == true) _push(SessionPage(store: s));
      return;
    }
    switch (r) {
      case 'blank':
      case 'read':
        setState(() => tab = 0);
        _push(PracticePage(store: s, mode: r));
      case 'people':
        setState(() => tab = 0);
        _push(PeoplePage(store: s));
      case 'urge':
        setState(() => tab = 0);
        _push(UrgePage(store: s));
      case 'focusNew':
        // 桌面小组件上的「专注」：专注下一个还没做的任务
        setState(() => tab = 0);
        final g = s.active;
        final next = (g == null ? const <TaskItem>[] : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[])).where((k) => !k.done && !k.skip).firstOrNull;
        _push(s.session != null ? SessionPage(store: s) : FocusPage(store: s, task: next));
      case 'focus':
      case 'meet':
        if (s.session != null) _push(SessionPage(store: s));
      case 'review':
        setState(() => tab = 0);
        _push(DayReviewPage(store: s));
      case 'growth':
        setState(() => tab = 3);
      default:
        setState(() => tab = 0);
    }
  }

  /// 底部标签栏上面的悬浮条（像 Apple Music 的迷你播放条）：正在专注就显示倒计时，否则显示下一件事
  Widget _miniBar(AppStore s) {
    final t = Bw.of(context);
    final sess = s.session;
    final g = s.active;
    final next = g == null ? null : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]).where((k) => !k.done && !k.skip).firstOrNull;
    if (sess == null && next == null) return const SizedBox();
    final title = sess != null ? (sess.kind == 'meet' ? '见面中' : (sess.title.isEmpty ? '专注中' : sess.title)) : next!.title;
    final sub = sess != null ? (sess.over ? '时间到了，点这里记一下' : '点这里看剩余时间') : '${next!.time} · ${next.min} 分钟';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Press(
        scale: 0.98,
        onTap: () => _push(sess != null ? SessionPage(store: s) : FocusPage(store: s, task: next)),
        child: LiquidGlass(
          radius: 26,
          bend: 10,
          padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
          child: Row(children: [
            const Icon3D('icon_focus', fallback: Icons.timelapse_rounded, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.callout.copyWith(color: t.ink, fontWeight: FontWeight.w600)),
                Text(sub, maxLines: 1, style: Tx.caption.copyWith(color: t.ink2)),
              ]),
            ),
            Icon(sess != null ? Icons.timelapse_rounded : Icons.play_arrow_rounded, color: t.ink, size: 28),
          ]),
        ),
      ),
    );
  }

  void _roll() {
    setState(() => tab = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => planKey.currentState?.roll());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (s.goals.isEmpty) return GoalFormPage(store: s, first: true);
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: tab, children: [
        TodayPage(
            store: s,
            onRoll: _roll,
            onTab: (i) {
              setState(() => tab = i);
              if (i == 2) guardKey.currentState?.refresh();
            }),
        PlanPage(key: planKey, store: s),
        GuardPage(key: guardKey, store: s),
        GrowthPage(store: s),
        ReportPage(key: reportKey, store: s),
      ]),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        _miniBar(s),
        FloatingTabBar(
        index: tab,
        onTap: (i) {
          setState(() => tab = i);
          if (i == 2) guardKey.currentState?.refresh();
          if (i == 4) reportKey.currentState?.refresh();
        },
        items: const [
          TabItem('今天', CupertinoIcons.sun_max, CupertinoIcons.sun_max_fill),
          TabItem('计划', CupertinoIcons.map, CupertinoIcons.map_fill),
          TabItem('守护', CupertinoIcons.shield, CupertinoIcons.shield_fill),
          TabItem('成长', CupertinoIcons.leaf_arrow_circlepath, CupertinoIcons.leaf_arrow_circlepath),
          TabItem('报告', CupertinoIcons.chart_bar, CupertinoIcons.chart_bar_fill),
        ],
      ),
      ]),
    );
  }
}
