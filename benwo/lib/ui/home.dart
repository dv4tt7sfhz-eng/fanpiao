// 主框架：首页是灯球（orb.dart）。第一次打开（或从旧版本升级上来）先走一遍设置。
import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import '../win/watch.dart';
import 'common.dart';
import 'growth.dart';
import 'guard_page.dart';
import 'lock_pages.dart';
import 'orb.dart';
import 'people.dart';
import 'practice.dart';
import 'report.dart';
import 'review.dart';
import 'road_page.dart';
import 'save_brain.dart';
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
  Timer? hour;
  String? goal;

  final page = GlobalKey<OrbPageState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_changed);
    if (Guard.ios) Guard.onRefresh(_told);
    if (Guard.win) {
      Win.me.onChange = () {
        // 窗口可能露出来了；换路页收回托盘后也会叫到这里，那时候还是看不见的
        Lamp.me.sleep(WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden);
        _refresh();
      };
      Win.me.onRoute = (_) => _onResume();
    }
    // 软件一直开着（电脑、平板）：每小时看一眼计划要不要续上
    hour = Timer.periodic(const Duration(hours: 1), (_) => _keep(push: true));
    scheduleMicrotask(_start);
  }

  void _refresh() {
    page.currentState?.refresh();
    if (widget.store.loaded) unawaited(Guard.roads().then(widget.store.takeFirstStep));
  }

  /// 原生说有变化。人就在本我里点了通知横幅也走这里：不会再「回到前台」，要自己去看有没有要打开的页面
  void _told() {
    _refresh();
    if (widget.store.loaded && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) unawaited(_open());
  }

  /// 计划续到 3 天。没变化时也推一次：日子可能已经翻过去了
  Future<void> _keep({bool push = false}) async {
    final s = widget.store;
    if (s.loaded && !await Planner.keepUp(s) && push) await Guard.pushConfig(s);
  }

  @override
  void dispose() {
    hour?.cancel();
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
    // tab-2：上面第几个分页；nav-1：下面第几个；talk：正在听
    int n() => int.tryParse(d.split('-').last) ?? 0;
    if (d.startsWith('tab-')) WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.turnTo(n()));
    if (d.startsWith('nav-')) WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.go(n()));
    if (d == 'talk') WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.open());
    if (d == 'demo') WidgetsBinding.instance.addPostFrameCallback((_) => page.currentState?.play());
    if (d.startsWith('road-')) _push(RoadPage(store: widget.store, road: d.substring(5)));
    if (d == 'report') _push(ReportPage(store: widget.store));
    if (d == 'mine-guard') _push(GuardPage(store: widget.store));
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // 不等画完一帧：开机就收在托盘里的窗口一帧都不画，等下去设置永远到不了守护
    scheduleMicrotask(_start);
    // 换了一个目标：它的计划可能停在好几天前
    if (started && goal != widget.store.active?.id) {
      goal = widget.store.active?.id;
      unawaited(_keep());
    }
    // 冷静期：刚才改松的设置没有马上生效，告诉一声
    final n = widget.store.justDelayed;
    if (n > 0) {
      widget.store.justDelayed = 0;
      final h = widget.store.guard.coolHours;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('有 $n 处改松的设置进了冷静期，${h > 0 ? '$h 小时后' : '稍后'}才生效。在「自己」的「守护和权限」里可以看到、可以撤回。'),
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
    await closeOldSave(s);
    // 冷静期到点的改动，现在生效
    final now = DateTime.now().millisecondsSinceEpoch;
    if (s.pendingGuard.any((p) => p.at <= now)) await s.save();
    await Guard.pushConfig(s);
    _refresh();
    goal = s.active?.id;
    unawaited(_keep());
    await _open();
  }

  /// 拦截页的「去处」、通知、小组件要打开哪一页
  Future<void> _open() async {
    final s = widget.store;
    // 首页还没搭好就等它搭好（窗口没露面时就等到露面）
    if (s.roadsReady && page.currentState == null) await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final r = await Guard.takeRoute();
    if (!mounted || !s.roadsReady) return;
    if (r == null || r.isEmpty) {
      if (s.session?.over == true && ModalRoute.of(context)?.isCurrent == true) _push(sessionPage(s));
      return;
    }
    void home() {
      Navigator.of(context).popUntil((x) => x.isFirst);
      page.currentState?.home();
    }

    // 到点提醒：打开说好的那一件；已经做完、删掉了，就打开下一件
    if (r.startsWith('focus:')) {
      home();
      final id = r.substring(6), g = s.active, all = g == null ? const <TaskItem>[] : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]);
      final left = all.where((k) => !k.done && !k.skip);
      return _push(s.session != null ? sessionPage(s) : FocusPage(store: s, task: left.where((k) => k.id == id).firstOrNull ?? left.firstOrNull));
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
      case 'save':
        home();
        await openSave(context, s);
      case 'focusNew':
        // 桌面小组件上的「专注」：专注下一个还没做的任务
        home();
        final g = s.active;
        final next = (g == null ? const <TaskItem>[] : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[])).where((k) => !k.done && !k.skip).firstOrNull;
        _push(s.session != null ? sessionPage(s) : FocusPage(store: s, task: next));
      case 'focus':
      case 'meet':
        // 救大脑那一页可能还开着：先收掉，别叠两层
        if (s.session?.kind == 'save') home();
        if (s.session != null) _push(sessionPage(s));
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
    if (!s.loaded) return const SizedBox.expand();
    if (!s.roadsReady) return SetupPage(store: s);
    return Scaffold(resizeToAvoidBottomInset: false, backgroundColor: LampStage.of(context) ? Colors.transparent : Bw.of(context).canvas, body: OrbPage(key: page, store: s));
  }
}
