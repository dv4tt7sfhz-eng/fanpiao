// 主框架：底部五个页面（今天 / 计划 / 守护 / 报告 / 我的）。第一次打开先填作息和目标。
import 'package:material_ui/material_ui.dart';

import '../core/store.dart';
import '../guard/guard.dart';
import 'goal_form.dart';
import 'guard_page.dart';
import 'me.dart';
import 'plan.dart';
import 'practice.dart';
import 'report.dart';
import 'today.dart';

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
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _onResume();
  }

  /// 回到 App 时：iOS 检查临时放行是否到期；安卓看是不是从拦截页的「去处」跳过来的
  Future<void> _onResume() async {
    if (Guard.ios) await Guard.relockIfNeeded();
    await Guard.pushConfig(widget.store);
    guardKey.currentState?.refresh();
    reportKey.currentState?.refresh();
    final r = await Guard.takeRoute();
    if (!mounted || r == null || r.isEmpty) return;
    if (r == 'blank' || r == 'read') {
      setState(() => tab = 0);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PracticePage(store: widget.store, mode: r)));
    } else {
      setState(() => tab = 0);
    }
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
      body: IndexedStack(index: tab, children: [
        TodayPage(store: s, onRoll: _roll),
        PlanPage(key: planKey, store: s),
        GuardPage(key: guardKey, store: s),
        ReportPage(key: reportKey, store: s),
        MePage(store: s),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) {
          setState(() => tab = i);
          if (i == 2) guardKey.currentState?.refresh();
          if (i == 3) reportKey.currentState?.refresh();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: '今天'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: '计划'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: '守护'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: '报告'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '我的'),
        ],
      ),
    );
  }
}
