// 电脑上的换路页：整屏盖住。先是湖上的光球，呼一口气，它飞进雪山小屋的窗，镜头跟着推进去，到了那条路的地方。
// 流程和手机上一样（RoadActivity.kt / RoadView.swift）：呼气 → 一句话一个按钮 → 走新路 → 好点了吗。
import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../ui/common.dart';
import 'host.dart';
import 'keys.dart';
import 'road_store.dart';
import 'watch.dart';

class RoadFlowPage extends StatefulWidget {
  final Reach reach;
  final String label;

  /// 盖在别的窗口上（不是自己在本我里点开的）
  final bool cover;
  const RoadFlowPage({super.key, required this.reach, required this.label, this.cover = false});

  static RoadFlowState? current;

  /// 截图和测试：跳过等待
  static bool fast = false;

  @override
  State<RoadFlowPage> createState() => RoadFlowState();
}

class RoadFlowState extends State<RoadFlowPage> with TickerProviderStateMixin {
  Reach get r => widget.reach;
  late final cam = TripCamera(r.mode == 'gate' ? 0 : tripPlaces.indexOf(r.road), r.mode == 'gate');
  final text = TextEditingController();
  final paper = FocusNode();
  final keys = FocusNode(); // 整页的键盘：焦点在这里时回车才当「开始」
  late final auto = AnimationController(vsync: this, duration: const Duration(milliseconds: Reach.autoStartMs));
  late final breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  Timer? timer;
  String screen = '', toastText = '';
  Why? why;
  Gate? gate;
  DateTime t0 = Win.clock(), shown = Win.clock();
  int secs = 0, turned = 0, pageNo = 0;
  bool over = false, went = false, muted = false, closing = false, dim = false;

  DateTime get now => Win.clock();
  Win get win => Win.me;
  RoadStore get st => r.store;

  @override
  void initState() {
    super.initState();
    RoadFlowPage.current = this;
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    switch (r.mode) {
      case 'self':
        WidgetsBinding.instance.addPostFrameCallback((_) => start());
        screen = 'do';
      case 'worth' || 'calm':
        screen = 'worth';
      default:
        screen = 'breathe';
        breath.forward();
        breath.addStatusListener((s) {
          if (s == AnimationStatus.completed && screen == 'breathe' && r.breatheSeconds > 3 && _round++ == 0) breath.forward(from: 0);
        });
        if (RoadFlowPage.fast) {
          cam.put(_at);
          Timer(Duration.zero, _arrive);
          break;
        }
        void here() {
          if (mounted && screen == 'breathe') _arrive();
        }

        // 光球先飞进小屋（镜头会等它）；最后一口气的时候，镜头开始往前走
        final last = (r.breatheSeconds - 3) * 1000;
        Timer(Duration(milliseconds: last), () => mounted ? cam.goTo(tripPlaces.indexOf(r.road), seconds: 4.4, near: here) : null);
        Timer(Duration(milliseconds: last + 3000), () {
          if (mounted && screen == 'breathe') setState(() => quiet = true);
        });
        // 电脑太慢，镜头一直没到：不让人干等
        Timer(Duration(milliseconds: last + 9500), here);
    }
    auto.addStatusListener((s) {
      if (s == AnimationStatus.completed && screen == 'ask') start();
    });
  }

  int _round = 0;

  /// 气呼完了，字先收掉，只剩镜头往前走
  bool quiet = false;

  /// 这条路是第几个地方
  double get _at => tripPlaces.indexOf(r.road) * 1.0;

  @override
  void dispose() {
    if (RoadFlowPage.current == this) RoadFlowPage.current = null;
    timer?.cancel();
    if (_raining) win.play('off');
    for (final d in [auto, breath]) {
      d.dispose();
    }
    cam.dispose();
    text.dispose();
    paper.dispose();
    keys.dispose();
    super.dispose();
  }

  /// 快到那条路的地方了
  void _arrive() => r.unsure ? _go('which') : _ask();

  void _go(String s) {
    setState(() {
      auto.reset();
      screen = s;
    });
    // 换了一屏，原来选中的按钮没了：焦点收回来。要写字的两屏直接放进纸里
    if (_typing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted && _typing ? paper.requestFocus() : null);
    } else {
      keys.requestFocus();
    }
  }

  bool get _typing => screen == 'write' || (screen == 'do' && _habit.k == 'start');

  void _ask() {
    gate = r.gate(now);
    if (gate == null) {
      _close(away: false);
      return;
    }
    _go('ask');
    // 累的时候人只挑最省力的：什么都不按，就等于走新路
    if (gate!.auto && !RoadFlowPage.fast) auto.forward();
  }

  void _pick(String road) {
    r.correct(road, now);
    cam.goTo(tripPlaces.indexOf(road), seconds: 2.4);
    _ask();
  }

  // ---------------- 离开 ----------------

  ModalRoute<Object?>? _route;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  Future<void> _close({bool away = false, bool stay = false, String next = ''}) async {
    if (closing) return;
    closing = true;
    if (_raining) await win.play('off');
    if (widget.cover) {
      await win.uncover(away: away, stay: stay, next: next);
    } else if (mounted) {
      // 上面可能又盖了别的页：只收自己这一页
      final n = Navigator.of(context), o = _route;
      o == null || o.isCurrent ? n.pop() : n.removeRoute(o);
      win.onChange?.call();
    }
  }

  void leave() {
    r.leave(now);
    _close(away: true);
  }

  /// 你直接去了别的窗口：不挡着，马上让开
  Future<void> away() async {
    if (closing) return;
    if (screen == 'do' && _habit.k == 'start') {
      if (text.text.trim().isNotEmpty) await _keep();
      // 去自己的文档里写，也是走这条路：用满 2 分钟记上
      if (!r.did) win.follow(r);
    }
    r.leave(now);
    await _close(stay: true);
  }

  /// 按 Esc、关窗口
  void esc() {
    if (screen == 'why') return _ask();
    if (screen == 'do' && r.did) {
      _finish();
      return;
    }
    // 纸上写了字：先存下来再走
    if (screen == 'do' && _habit.k == 'start' && text.text.trim().isNotEmpty) {
      _finish();
      return;
    }
    if (screen == 'worth' || screen == 'after') {
      _close(away: r.mode == 'gate');
    } else {
      leave();
    }
  }

  // ---------------- 走新路 ----------------

  bool _raining = false;
  Habit get _habit => r.habit(now).habit;
  int get _amount => r.habit(now).amount;

  Future<void> start() async {
    if (!mounted) return;
    t0 = shown = now;
    secs = turned = 0;
    over = went = dim = false;
    final k = _habit.kind;
    if (k == 'app') {
      final e = await win.openStudy(r);
      if (e.isEmpty) {
        // 把刚才那个窗口收起来：只收掉自己的话，会把它推到前面，挡住刚打开的软件
        await _close(away: true);
      } else {
        st.edit((s) => Roads.setHabit(s, r.road, 'read'));
        _say('$e先读一页。');
        await start();
      }
      return;
    }
    if (k == 'step') {
      cam.ride(_at - 0.47);
      return _go('write');
    }
    // 读：推到白页占满；写：推到桌上的纸占满；别的走近一点
    if (k == 'read') {
      cam.ride(_at + 0.47);
    } else if (_habit.k == 'start') {
      cam.ride(_at - 0.47);
    } else {
      cam.nearer(true);
    }
    if (k == 'sound') {
      _raining = true;
      unawaited(win.play('rain'));
    }
    if (_habit.k == 'start') text.text = '';
    _go('do');
  }

  DateTime _ticked = Win.clock();

  void _tick() {
    // 电脑睡着了、时间被改了：跳过去的那一段不算做过
    final gap = now.difference(_ticked);
    _ticked = now;
    if (gap.isNegative || gap.inSeconds >= 30) {
      t0 = t0.add(gap);
      shown = shown.add(gap);
    }
    if (!mounted || screen != 'do') return;
    final h = _habit;
    if (h.kind != 'sound' && h.kind != 'timer') return;
    final s = now.difference(t0).inSeconds;
    if (s == secs) return;
    setState(() {
      secs = s;
      if (h.kind == 'sound' && s >= 8) dim = true;
      if (s >= h.ladder.first * 60) r.achieved(now);
      if (s >= _amount * 60) over = true;
    });
    if (over && !went && h.kind == 'timer' && h.k != 'start' && s > _amount * 60 + 180) _close(away: r.mode == 'gate');
    if (s > 3600) h.k == 'start' && text.text.trim().isNotEmpty ? _finish() : _close(away: r.mode == 'gate');
  }

  String get _clock {
    final total = _amount * 60, v = secs < total ? total - secs : secs;
    return '${v ~/ 60}:${'${v % 60}'.padLeft(2, '0')}';
  }

  Future<void> _finish() async {
    if (_raining) {
      _raining = false;
      await win.play('off');
    }
    if (_habit.k == 'start' && text.text.trim().isNotEmpty) await _keep();
    r.did ? _after() : leave();
  }

  /// 写下的字留一份在「文档 / 本我」里
  String saved = '', _kept = '';

  /// 要退出、要关机了：纸上写了字就先存
  Future<void> keepNow() async {
    if (screen == 'do' && _habit.k == 'start' && text.text.trim().isNotEmpty) await _keep();
  }

  Future<void> _keep() async {
    // 关机取消了又接着写：没多写就不再存一遍
    if (_kept == text.text.trim()) return;
    _kept = text.text.trim();
    try {
      final d = Directory('${(await getApplicationDocumentsDirectory()).path}\\本我');
      await d.create(recursive: true);
      final n = now;
      final f = File('${d.path}\\写的开头 ${n.year}-${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}.txt');
      await f.writeAsString('${f.existsSync() ? '\r\n\r\n' : ''}${n.hour}:${'${n.minute}'.padLeft(2, '0')}  ${st.next(n)}\r\n${text.text.trim()}', mode: FileMode.append, flush: true);
      saved = f.path;
    } catch (_) {
      // 磁盘满了、「文档」被安全软件拦着：字不能就这么没了
      await Clipboard.setData(ClipboardData(text: text.text.trim()));
      await WinHost.notify('刚写的没存进文件', '字已经复制好了，找个地方粘贴一下。');
    }
    st.setFirstStep(text.text, now);
  }

  void _turn() {
    // 太快翻过去的不算读
    if (now.difference(shown).inMilliseconds >= (RoadFlowPage.fast ? 0 : 4000)) {
      turned++;
      r.achieved(now);
    }
    st.nextPage();
    shown = now;
    setState(() => pageNo++);
  }

  void _stopReading() {
    if (!r.did && now.difference(shown).inSeconds >= 8) r.achieved(now);
    r.did ? _after() : leave();
  }

  void _wrote() {
    final s = text.text.trim();
    if (s.length < 2) return _say('写几个字就行。');
    st.setFirstStep(s, now);
    r.achieved(now);
    _after();
  }

  void _after() {
    gate = r.mode == 'gate' ? r.gate(now) : null;
    cam.nearer(true);
    if (cam.s != _at) cam.ride(_at, seconds: 2.0);
    _go('after');
  }

  void _feel(int v) {
    r.feel(v, now);
    _close(away: r.mode == 'gate');
  }

  void _enter() {
    r.enter(now);
    win.passed(r.road);
    _close(away: false);
  }

  void _work() {
    r.work(now);
    win.working(r.road);
    _close(away: false);
  }

  void _say(String s) {
    setState(() => toastText = s);
    Timer(const Duration(seconds: 3), () => mounted && toastText == s ? setState(() => toastText = '') : null);
  }

  // ======================= 画面 =======================

  /// 矮屏幕（1366×768 开缩放）：字和间距收一点
  bool get _short => MediaQuery.sizeOf(context).height < 640;

  bool get _onPaper => screen == 'write' || (screen == 'do' && (_habit.kind == 'read' || _habit.k == 'start'));

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= R.wide;
    final body = switch (screen) {
      'breathe' => _breathe(t),
      'ask' => _askView(t),
      'which' => _which(t),
      'why' => _why(t),
      'do' => _do(t),
      'write' => _write(t),
      'after' => _three(t, '好点了吗？', '按一下就行。', const [('好一点', 2), ('一样', 1), ('更差', 0)], _feel, enter: gate?.enter == 1),
      _ => _three(t, r.mode == 'calm' ? '这段值吗？' : '刚才值吗？', '照实说，它只记账。', const [('值', 2), ('一般', 1), ('不值', 0)], (v) {
          r.price(v);
          _close(away: true);
        }, enter: false),
    };
    return LampSpot(Spot.off, child: Focus(
      focusNode: keys,
      autofocus: true,
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.escape) {
          esc();
          return KeyEventResult.handled;
        }
        final enter = e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter;
        // 写字时 Ctrl+回车 = 写好了
        if (enter && _typing && HardwareKeyboard.instance.isControlPressed) {
          screen == 'write' ? _wrote() : _finish();
          return KeyEventResult.handled;
        }
        // 用 Tab 选中了某个按钮时，回车归那个按钮
        if (node.hasPrimaryFocus && (enter || e.logicalKey == LogicalKeyboardKey.space)) {
          if (screen == 'ask') start();
          if (screen == 'do' && _habit.kind == 'read') _turn();
          if (screen == 'why') _ask();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        onHover: (e) => Tilt.pointer(e.position, size),
        child: Scaffold(
          backgroundColor: t.canvas,
          body: TripStage(
            camera: cam,
            child: Stack(fit: StackFit.expand, children: [
            // 听雨的时候屏幕自己暗下来
            IgnorePointer(child: AnimatedOpacity(opacity: dim && screen == 'do' ? 0.55 : 0, duration: const Duration(seconds: 4), child: const ColoredBox(color: Colors.black))),
            // 字后面一层很淡的暗：亮的云上字也看得清
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: screen == 'breathe' || _onPaper ? 0 : 1,
                duration: const Duration(milliseconds: 600),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: wide ? Alignment.centerLeft : Alignment.topCenter,
                      end: wide ? Alignment.centerRight : Alignment.bottomCenter,
                      stops: const [0.30, 0.44, 0.58, 0.72, 1],
                      colors: [for (final a in const [0.0, 0.16, 0.40, 0.58, 0.68]) const Color(0xFF0B0C0E).withValues(alpha: a)],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 520),
              switchInCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
              switchOutCurve: const Interval(0.6, 1),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.018), end: Offset.zero).animate(a), child: c)),
              child: KeyedSubtree(
                key: ValueKey('$screen${r.road}'),
                child: screen == 'breathe'
                    ? AnimatedOpacity(opacity: quiet ? 0 : 1, duration: const Duration(milliseconds: 500), child: body)
                    : _onPaper
                    ? PaperFill(child: body)
                    : Align(
                        alignment: wide ? const Alignment(0.80, 0.06) : Alignment.bottomCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: wide ? 470 : 560),
                          child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(24, _short ? 28 : 60, 24, _short ? 16 : 40), child: body),
                        ),
                      ),
              ),
            ),
            if (screen == 'ask' && gate != null && !r.oftenWorks(now) && r.mode == 'gate')
              Positioned(left: 28, top: 26, child: Reachable(_work, child: GlassButton('我来做事', expand: false, height: 44, color: t.ink, onPressed: _work))),
            if (screen != 'ask') Positioned(right: 28, top: 26, child: ExcludeFocus(child: RoundGlass(CupertinoIcons.xmark, tip: '离开（Esc）', onTap: esc))), // 键盘用 Esc：第一下 Tab 留给要做的事
            if (screen == 'do' && _raining)
              Positioned(
                left: 28,
                top: 26,
                child: GlassButton(muted ? '开声音' : '静音', expand: false, height: 44, color: t.ink, onPressed: () {
                  setState(() => muted = !muted);
                  win.play(muted ? 'off' : 'rain');
                }),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 40,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: toastText.isEmpty ? 0 : 1,
                  duration: M.normal,
                  child: Center(
                    child: DecoratedBox(
                      decoration: const ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: Color(0x33FFFFFF))), color: Color(0xE615171A)),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Text(toastText, style: Tx.callout.copyWith(color: t.ink))),
                    ),
                  ),
                ),
              ),
            ),
            ]),
          ),
        ),
      ),
    ));
  }

  Widget _title(Bw t, String s, [double size = 44]) => Text(s, style: Tx.largeTitle.copyWith(color: t.ink, fontSize: size, height: 1.22, shadows: kOnScene));
  Widget _sub(Bw t, String s, [double size = 16]) => Text(s, style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.90), fontSize: size, height: 1.6, shadows: kOnScene));
  Widget _low(Bw t, String s, VoidCallback f, [double size = 15]) => TextButton(onPressed: f, style: TextButton.styleFrom(foregroundColor: t.ink.withValues(alpha: 0.92), textStyle: Tx.callout.copyWith(fontSize: size, shadows: kOnScene)), child: Text(s));
  Widget _col(List<Widget> l) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: l);

  Widget _breathe(Bw t) => Align(
        alignment: const Alignment(0, 0.62),
        child: AnimatedBuilder(
          animation: breath,
          builder: (_, _) {
            final v = breath.value;
            final k = v < 0.36 ? Curves.easeInOut.transform(v / 0.36) : 1 - Curves.easeInOut.transform((v - 0.36) / 0.64);
            return Opacity(
              opacity: (0.35 + 0.65 * k).clamp(0.0, 1.0),
              child: Text('呼一口气', style: Tx.title2.copyWith(color: t.ink, fontWeight: FontWeight.w400, fontSize: 24, letterSpacing: 6 + 5 * k, shadows: kOnScene)),
            );
          },
        ),
      );

  Widget _askView(Bw t) {
    final g = gate;
    if (g == null) return const SizedBox();
    final works = r.oftenWorks(now);
    final worth = r.worthLine;
    final task = st.next(now);
    final short = _short;
    return _col([
      _title(t, g.habit.say(g.amount), short ? 36 : 44),
      // 躲事：要做的就是这件事，字放大
      if (task.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('下一件：$task',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: r.road == Roads.AVOID ? Tx.headline.copyWith(color: t.ink, fontSize: 23, height: 1.4, shadows: kOnScene) : Tx.callout.copyWith(color: t.ink.withValues(alpha: 0.90), fontSize: 16, shadows: kOnScene)),
        ),
      // 你改过原因以后，原来那句就不对了
      if (r.why.isNotEmpty && r.road == r.guessed) Padding(padding: const EdgeInsets.only(top: 6), child: _sub(t, '现在出来是因为：${r.why}', 13)),
      if (worth.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _sub(t, worth)),
      if (g.enter == 2) Padding(padding: const EdgeInsets.only(top: 6), child: _sub(t, '这个时候，刷的软件打不开。', 15)),
      SizedBox(height: short ? 18 : 26),
      Reachable(start, child: AnimatedBuilder(animation: auto, builder: (_, _) => PrimaryButton(g.habit.kind == 'app' ? st.habitName(g.habit) : '开始', height: 62, fill: auto.value, onPressed: start))),
      if (works) Padding(padding: const EdgeInsets.only(top: 12), child: Reachable(_work, child: GlassButton('我来做事', color: t.ink, onPressed: _work))),
      const SizedBox(height: 10),
      if (g.enter == 0) Center(child: _low(t, '还是进去', _enter)),
      if (g.enter == 1) Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: _sub(t, '做完才能选「还是进去」', 14))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _low(t, '我猜你${const {'tired': '累了', 'bored': '无聊了', 'avoid': '在躲一件事'}[r.road]} · 改', () => _go('which'), 14),
        const SizedBox(width: 12),
        _low(t, '为什么', () {
          why = st.why(r.road, g.stage, win.tips, win.roadTips);
          _go('why');
        }, 14),
      ]),
      Center(child: _low(t, '离开这里', leave, 14)),
    ]);
  }

  Widget _which(Bw t) => _col([
        _title(t, '现在是哪一种？', 38),
        const SizedBox(height: 8),
        _sub(t, '点一个，它会记住。'),
        const SizedBox(height: 26),
        Row(spacing: 12, children: [for (final id in Roads.ALL) Expanded(child: Reachable(() => _pick(id), child: GlassButton(Roads.NAMES[id]!, height: 60, color: t.ink, onPressed: () => _pick(id))))]),
      ]);

  Widget _why(Bw t) => _col([
        _title(t, why?.title ?? '身体在要一样东西', 32),
        const SizedBox(height: 14),
        _sub(t, why?.why ?? '电脑答应给你，却没有给。换一条路，去真的有的地方。', 18),
        if (why != null) Padding(padding: const EdgeInsets.only(top: 12), child: _sub(t, '可靠程度：${why!.ev}　知识库第 ${why!.index + 1} 条', 13)),
        const SizedBox(height: 26),
        Reachable(_ask, child: PrimaryButton('知道了', onPressed: _ask)),
      ]);

  void _shot() {
    r.achieved(now);
    _after();
  }

  Widget _do(Bw t) {
    final h = _habit;
    if (h.kind == 'read') return _read(t);
    if (h.kind == 'camera') {
      return _col([
        _title(t, '去拍 $_amount 张照片', 38),
        const SizedBox(height: 10),
        _sub(t, '拿上手机，看看周围，找一样平时没注意的东西。拍完回来按一下。'),
        const SizedBox(height: 26),
        Reachable(_shot, child: PrimaryButton('拍好了', onPressed: _shot)),
        const SizedBox(height: 8),
        Center(child: _low(t, '先不拍', leave)),
      ]);
    }
    final clock = Text(_clock, style: Tx.number(108, color: t.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene));
    if (h.kind == 'sound') {
      return _col([
        clock,
        const SizedBox(height: 14),
        SizedBox(width: 280, child: ThinLine(secs / (_amount * 60))),
        const SizedBox(height: 14),
        _sub(t, r.did ? '记上了。想听多久都行' : (muted ? '已经静音。闭眼歇一会儿' : '手离开键盘，闭上眼睛听')),
        const SizedBox(height: 22),
        Reachable(_finish, child: GlassButton('听够了', expand: false, color: t.ink, onPressed: _finish)),
      ]);
    }
    if (h.k == 'start') return _paper(t);
    return _col([
      clock,
      const SizedBox(height: 14),
      SizedBox(width: 280, child: ThinLine(secs / (_amount * 60))),
      const SizedBox(height: 14),
      _sub(t, over && !went ? '到了。继续，还是停？' : (went ? '接着做，时间往上走。' : (r.did ? '记上了。' : const {'eyes': '闭上眼睛，听听周围有几种声音。', 'stretch': '站起来，伸一伸肩膀和腰。', 'desk': '只收眼前这一块。'}[h.k] ?? '写差一点也行，先写第一句。'))),
      const SizedBox(height: 24),
      if (over && !went) Padding(padding: const EdgeInsets.only(bottom: 10), child: Reachable(_more, child: PrimaryButton('继续', onPressed: _more))),
      Reachable(_finish, child: GlassButton('停在这里', color: t.ink, onPressed: _finish)),
    ]);
  }

  void _more() => setState(() => went = true);

  /// 桌上的那张纸：只写 2 分钟
  Widget _paper(Bw t) {
    final task = st.next(now);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(right: 40),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Expanded(child: Text(task.isEmpty ? '先写第一句' : task, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.title2.copyWith(color: kPaperInk))),
          const SizedBox(width: 14),
          Text(_clock, style: Tx.number(34, color: kPaperInk, weight: FontWeight.w300)),
        ]),
      ),
      const SizedBox(height: 16),
      Expanded(
        child: TextField(controller: text, focusNode: paper, maxLines: null, expands: true, textAlignVertical: TextAlignVertical.top, cursorColor: kPaperInk, style: Tx.body.copyWith(fontSize: 19, height: 1.9, color: kPaperInk), decoration: bareField('写差一点也行')),
      ),
      const SizedBox(height: 14),
      Row(spacing: 12, children: [
        Expanded(child: Reachable(_finish, child: InkButton(over || r.did ? '就写到这里' : '停在这里', _finish, solid: !(over && !went)))),
        if (over && !went) Expanded(child: Reachable(_more, child: InkButton('继续写', _more))),
      ]),
    ]);
  }

  Widget _read(Bw t) {
    final p = st.page(win.reads);
    final note = r.did ? (turned < _amount ? '读了 $turned 页' : '够了。想读就接着读') : ' ';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(p.title, style: Tx.title2.copyWith(color: kPaperInk, fontSize: 24)),
      const SizedBox(height: 16),
      Expanded(
        child: AnimatedSwitcher(
          duration: M.slow,
          layoutBuilder: (c, prev) => Stack(fit: StackFit.expand, children: [...prev, ?c]),
          child: SingleChildScrollView(key: ValueKey(pageNo), child: Text(p.text, style: Tx.body.copyWith(fontSize: 19, height: 2.0, color: kPaperInk))),
        ),
      ),
      Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(note, textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: const Color(0xCC1A1C1F)))),
      Row(spacing: 12, children: [Expanded(child: Reachable(_stopReading, child: InkButton('就读到这里', _stopReading, solid: false))), Expanded(child: Reachable(_turn, child: InkButton('下一页', _turn)))]),
    ]);
  }

  Widget _write(Bw t) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('写下第一步', style: Tx.title2.copyWith(color: kPaperInk, fontSize: 26)),
        if (st.next(now).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(st.next(now), style: Tx.callout.copyWith(color: const Color(0xCC1A1C1F)))),
        const SizedBox(height: 16),
        Expanded(
          child: TextField(controller: text, focusNode: paper, maxLines: null, expands: true, textAlignVertical: TextAlignVertical.top, cursorColor: kPaperInk, style: Tx.body.copyWith(fontSize: 21, height: 1.8, color: kPaperInk), decoration: bareField('小到 2 分钟能做完，比如「打开文档」')),
        ),
        const SizedBox(height: 14),
        Row(spacing: 12, children: [Expanded(child: Reachable(leave, child: InkButton('先不写', leave, solid: false))), Expanded(child: Reachable(_wrote, child: InkButton('写好了', _wrote)))]),
      ]);

  Future<void> _openSaved() async {
    // 先收掉自己和刚才那个窗口，写的东西才不会被挡住
    final f = saved;
    await _close(away: true);
    await WinHost.open(f);
  }

  Widget _three(Bw t, String title, String sub, List<(String, int)> l, void Function(int) tap, {required bool enter}) => _col([
        if (r.mode == 'calm') _sub(t, '时间到了。', 17),
        _title(t, title, 40),
        const SizedBox(height: 8),
        _sub(t, sub),
        const SizedBox(height: 26),
        Row(spacing: 12, children: [for (final x in l) Expanded(child: Reachable(() => tap(x.$2), child: GlassButton(x.$1, height: 60, color: t.ink, onPressed: () => tap(x.$2))))]),
        const SizedBox(height: 12),
        if (saved.isNotEmpty && screen == 'after')
          Reachable(_openSaved, child: GlassButton('打开刚才写的，接着写', color: t.ink, onPressed: _openSaved)),
        if (enter) Center(child: _low(t, '还是进去', _enter)),
      ]);
}
