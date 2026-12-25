// 主框架：首页是一镜到底（journey.dart）。第一次打开（或从旧版本升级上来）先走一遍设置。
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import '../win/watch.dart';
import 'common.dart';
import 'growth.dart';
import 'guard_page.dart';
import 'journey.dart';
import 'lock_pages.dart';
import 'people.dart';
import 'practice.dart';
import 'report.dart';
import 'review.dart';
import 'road_page.dart';
import 'setup.dart';
import 'urge.dart';

class HomeShell extends StatefulWidget {
  final AppStore store;
  const HomeShell({super.key, required this.store});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  bool started = false;

  /// 刚走完第一次设置：从书页那里飞回小屋
  int from = 0;
  final page = GlobalKey<JourneyPageState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_changed);
    if (Guard.ios) Guard.onRefresh(_refresh);
    if (Guard.win) {
      Win.me.onChange = _refresh;
      Win.me.onRoute = (_) => _onResume();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _refresh() => page.currentState?.refresh();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(_changed);
    super.dispose();
  }

  /// 数据读完以后才处理跳转（早了会把空设置交给原生）
  void _start() {
    if (started || !widget.store.loaded || !mounted) return;
    started = true;
    if (kDebugMode && Guard.ios) _demo();
    _onResume();
  }

  /// 云端截图用：跳过第一次设置，直接打开要拍的页面
  Future<void> _demo() async {
    final d = await Guard.demo();
    if (d.isEmpty || d == 'setup' || !mounted) return;
    widget.store.profile ??= Profile();
    widget.store.roadsReady = true;
    setState(() {});
    // at-0.42：镜头停在第几个地方、走了多少
    if (d.startsWith('at-')) WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.cam.put(double.tryParse(d.substring(3)) ?? 0));
    if (d.startsWith('mine')) WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.cam.put(5));
    if (d.startsWith('road-')) _push(RoadPage(store: widget.store, road: d.substring(5)));
    if (d == 'report') _push(ReportPage(store: widget.store));
    if (d == 'mine-guard') _push(GuardPage(store: widget.store));
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    // 冷静期：刚才改松的设置没有马上生效，告诉一声
    final n = widget.store.justDelayed;
    if (n > 0) {
      widget.store.justDelayed = 0;
      final h = widget.store.guard.coolHours;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('有 $n 处改松的设置进了冷静期，${h > 0 ? '$h 小时后' : '稍后'}才生效。在「我」的「守护和权限」里可以看到、可以撤回。'),
        duration: const Duration(seconds: 5),
      ));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && widget.store.loaded) _onResume();
  }

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p));

  /// 回到 App 时：iOS 检查临时放行是否到期；同步拦截页上提前结束的锁机；看是不是从拦截页的「去处」或通知跳过来的
  Future<void> _onResume() async {
    final s = widget.store;
    if (Guard.ios) await Guard.relockIfNeeded();
    if (Guard.android) await s.syncSession(await Guard.data());
    // 冷静期到点的改动，现在生效
    final now = DateTime.now().millisecondsSinceEpoch;
    if (s.pendingGuard.any((p) => p.at <= now)) await s.save();
    await Guard.pushConfig(s);
    _refresh();
    final r = await Guard.takeRoute();
    if (!mounted || !s.roadsReady) return;
    if (r == null || r.isEmpty) {
      if (s.session?.over == true && ModalRoute.of(context)?.isCurrent == true) _push(SessionPage(store: s));
      return;
    }
    void home() {
      Navigator.of(context).popUntil((x) => x.isFirst);
      page.currentState?.home();
    }

    switch (r) {
      case 'now':
        home();
      case 'calm':
        home();
        await page.currentState?.refresh();
        page.currentState?.openCalm();
      case 'blank':
      case 'read':
        home();
        _push(PracticePage(store: s, mode: r));
      case 'people':
        home();
        _push(PeoplePage(store: s));
      case 'urge':
        home();
        _push(UrgePage(store: s));
      case 'focusNew':
        // 桌面小组件上的「专注」：专注下一个还没做的任务
        home();
        final g = s.active;
        final next = (g == null ? const <TaskItem>[] : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[])).where((k) => !k.done && !k.skip).firstOrNull;
        _push(s.session != null ? SessionPage(store: s) : FocusPage(store: s, task: next));
      case 'focus':
      case 'meet':
        if (s.session != null) _push(SessionPage(store: s));
      case 'review':
        home();
        _push(DayReviewPage(store: s));
      case 'growth':
        home();
        _push(GrowthPage(store: s));
      default:
        home();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.loaded) return ColoredBox(color: Bw.of(context).canvas);
    if (!s.roadsReady) {
      from = 2;
      return SetupPage(store: s);
    }
    return Scaffold(resizeToAvoidBottomInset: false, backgroundColor: Bw.of(context).canvas, body: JourneyPage(key: page, store: s, from: from));
  }
}
