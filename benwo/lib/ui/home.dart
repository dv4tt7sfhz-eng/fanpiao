// 主框架：底部两个页面（现在 / 我）。第一次打开（或从旧版本升级上来）先走一遍设置。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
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
import 'lock_pages.dart';
import 'mine.dart';
import 'now.dart';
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
  int tab = 0;
  bool started = false;
  final nowKey = GlobalKey<NowPageState>();
  final mineKey = GlobalKey<MinePageState>();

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

  void _refresh() {
    nowKey.currentState?.refresh();
    mineKey.currentState?.refresh();
  }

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
    setState(() => tab = d.startsWith('mine') ? 1 : 0);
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
    nowKey.currentState?.refresh();
    mineKey.currentState?.refresh();
    final r = await Guard.takeRoute();
    if (!mounted || !s.roadsReady) return;
    if (r == null || r.isEmpty) {
      if (s.session?.over == true && ModalRoute.of(context)?.isCurrent == true) _push(SessionPage(store: s));
      return;
    }
    void home() {
      Navigator.of(context).popUntil((x) => x.isFirst);
      setState(() => tab = 0);
    }

    switch (r) {
      case 'now':
        home();
      case 'calm':
        home();
        await nowKey.currentState?.refresh();
        nowKey.currentState?.openCalm();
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
    if (!s.loaded) return Scaffold(backgroundColor: Bw.of(context).canvas, body: const SceneView('now'));
    if (!s.roadsReady) return SetupPage(store: s);
    final wide = isWide(context);
    final bar = FloatingTabBar(
      index: tab,
      vertical: wide,
      onTap: (i) {
        setState(() => tab = i);
        (i == 0 ? nowKey.currentState?.refresh() : mineKey.currentState?.refresh());
      },
      items: const [
        TabItem('现在', CupertinoIcons.circle, CupertinoIcons.largecircle_fill_circle),
        TabItem('我', CupertinoIcons.person, CupertinoIcons.person_fill),
      ],
    );
    final pages = IndexedStack(index: tab, children: [
      TickerMode(enabled: tab == 0, child: NowPage(key: nowKey, store: s)),
      TickerMode(enabled: tab == 1, child: MinePage(key: mineKey, store: s)),
    ]);
    return Scaffold(
      extendBody: true,
      backgroundColor: Bw.of(context).canvas,
      body: wide ? Stack(fit: StackFit.expand, children: [pages, Positioned(left: 26, top: 0, bottom: 0, child: Center(child: bar))]) : pages,
      bottomNavigationBar: wide ? null : bar,
    );
  }
}
