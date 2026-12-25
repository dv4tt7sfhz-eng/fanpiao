// 电脑上的换路页：整屏盖住。先是静水里的月亮，呼一口气，涟漪推开，露出那条路的地方。
// 流程和手机上一样（RoadActivity.kt / RoadView.swift）：呼气 → 一句话一个按钮 → 走新路 → 好点了吗。
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../ui/common.dart';
import 'host.dart';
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
  final pool = SceneControl();
  final lamp = SceneControl();
  final text = TextEditingController();
  final paper = FocusNode();
  late final AnimationController wipe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..addListener(() => pool.set(mix: Curves.easeInOutSine.transform(wipe.value)));
  late final auto = AnimationController(vsync: this, duration: const Duration(milliseconds: Reach.autoStartMs));
  late final breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  Timer? timer;
  String screen = '', toastText = '';
  Why? why;
  Gate? gate;
  DateTime t0 = Win.clock(), shown = Win.clock();
  int secs = 0, turned = 0, pageNo = 0;
  bool over = false, went = false, muted = false, arrived = false, closing = false, dim = false;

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
        arrived = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => start());
        screen = 'do';
      case 'worth' || 'calm':
        arrived = true;
        screen = 'worth';
      default:
        screen = 'breathe';
        breath.forward();
        breath.addStatusListener((s) {
          if (s == AnimationStatus.completed && screen == 'breathe' && r.breatheSeconds > 3 && !arrived && _round++ == 0) breath.forward(from: 0);
        });
        // 呼气的那一下，水面起一圈涟漪
        for (var i = 0; i < r.breatheSeconds ~/ 3; i++) {
          Timer(Duration(milliseconds: RoadFlowPage.fast ? 0 : 1100 + i * 3000), () => mounted ? pool.ripple(_moon, 1.0) : null);
        }
        Timer(Duration(milliseconds: RoadFlowPage.fast ? 0 : r.breatheSeconds * 1000), () {
          if (mounted && screen == 'breathe') _arrive();
        });
    }
    auto.addStatusListener((s) {
      if (s == AnimationStatus.completed && screen == 'ask') start();
    });
  }

  int _round = 0;
  static const _moon = Offset(0.5, 0.472);

  @override
  void dispose() {
    if (RoadFlowPage.current == this) RoadFlowPage.current = null;
    timer?.cancel();
    if (_raining) win.play('off');
    for (final d in [wipe, auto, breath]) {
      d.dispose();
    }
    pool.dispose();
    lamp.dispose();
    text.dispose();
    paper.dispose();
    super.dispose();
  }

  /// 涟漪推开水面，到了那条路的地方
  void _arrive() {
    pool.ripple(_moon, 1.6);
    if (RoadFlowPage.fast || SceneView.still) {
      setState(() => arrived = true);
    } else {
      wipe.forward().then((_) => mounted ? setState(() => arrived = true) : null);
    }
    r.unsure ? _go('which') : _ask();
  }

  void _go(String s) => setState(() {
        auto.reset();
        screen = s;
      });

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
    setState(() => arrived = true);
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
    if (screen == 'do' && r.did) return _after();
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
        await _close(stay: true);
      } else {
        st.edit((s) => Roads.setHabit(s, r.road, 'read'));
        _say('$e先读一页。');
        await start();
      }
      return;
    }
    if (k == 'step') return _go('write');
    if (k == 'sound') {
      _raining = true;
      unawaited(win.play('rain'));
    }
    if (_habit.k == 'start') text.text = '';
    _go('do');
    if (_habit.k == 'start') WidgetsBinding.instance.addPostFrameCallback((_) => paper.requestFocus());
  }

  void _tick() {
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
    if (s > 3600) _close(away: r.mode == 'gate');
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
  String saved = '';
  Future<void> _keep() async {
    try {
      final d = Directory('${(await getApplicationDocumentsDirectory()).path}\\本我');
      await d.create(recursive: true);
      final n = now;
      final f = File('${d.path}\\写的开头 ${n.year}-${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}.txt');
      await f.writeAsString('${f.existsSync() ? '\r\n\r\n' : ''}${n.hour}:${'${n.minute}'.padLeft(2, '0')}  ${st.nextTask}\r\n${text.text.trim()}', mode: FileMode.append, flush: true);
      saved = f.path;
    } catch (_) {}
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
    st.setOpt('firstStep', s);
    r.achieved(now);
    _after();
  }

  void _after() {
    gate = r.mode == 'gate' ? r.gate(now) : null;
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
    return Focus(
      autofocus: true,
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.escape) {
          esc();
          return KeyEventResult.handled;
        }
        if (!paper.hasFocus && screen != 'write' && (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.space)) {
          if (screen == 'ask') start();
          if (screen == 'do' && _habit.kind == 'read') _turn();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        onHover: (e) => Tilt.pointer(e.position, size),
        child: Scaffold(
          backgroundColor: t.canvas,
          body: Stack(fit: StackFit.expand, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchOutCurve: const Interval(0.55, 1),
              layoutBuilder: (c, p) => Stack(fit: StackFit.expand, children: [...p, ?c]),
              child: arrived
                  ? SceneView(r.road, key: ValueKey(r.road), control: lamp, instant: r.mode == 'gate')
                  : Listener(
                      key: const ValueKey('water'),
                      onPointerDown: (e) => pool.ripple(Offset(e.position.dx / size.width, e.position.dy / size.height), 0.8),
                      child: SceneView('water', control: pool, next: r.road)),
            ),
            // 听雨的时候屏幕自己暗下来
            IgnorePointer(child: AnimatedOpacity(opacity: dim && screen == 'do' ? 0.55 : 0, duration: const Duration(seconds: 4), child: const ColoredBox(color: Colors.black))),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 520),
              switchInCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
              switchOutCurve: const Interval(0.6, 1),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.018), end: Offset.zero).animate(a), child: c)),
              child: KeyedSubtree(
                key: ValueKey('$screen${r.road}'),
                child: screen == 'breathe'
                    ? body
                    : Align(
                        alignment: wide ? const Alignment(0.80, 0.06) : Alignment.bottomCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: wide ? 470 : 560),
                          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 60, 24, 40), child: body),
                        ),
                      ),
              ),
            ),
            if (screen == 'ask' && gate != null && !r.oftenWorks(now) && r.mode == 'gate')
              Positioned(left: 28, top: 26, child: GlassButton('我来做事', expand: false, height: 44, color: t.ink, onPressed: _work)),
            if (screen != 'ask') Positioned(right: 28, top: 26, child: RoundGlass(CupertinoIcons.xmark, tip: '离开（Esc）', onTap: esc)),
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
    );
  }

  Widget _title(Bw t, String s, [double size = 44]) => Text(s, style: Tx.largeTitle.copyWith(color: t.ink, fontSize: size, height: 1.22, shadows: kOnScene));
  Widget _sub(Bw t, String s, [double size = 16]) => Text(s, style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.78), fontSize: size, height: 1.6, shadows: kOnScene));
  Widget _low(Bw t, String s, VoidCallback f, [double size = 15]) => TextButton(onPressed: f, style: TextButton.styleFrom(foregroundColor: t.ink.withValues(alpha: 0.72), textStyle: Tx.callout.copyWith(fontSize: size)), child: Text(s));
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
    final task = st.nextTask;
    return _col([
      _title(t, g.habit.say(g.amount)),
      if (r.road == Roads.AVOID && task.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(task, style: Tx.headline.copyWith(color: t.ink, fontSize: 19, shadows: kOnScene))),
      if (worth.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _sub(t, worth)),
      if (g.enter == 2) Padding(padding: const EdgeInsets.only(top: 6), child: _sub(t, '这个时候，刷的软件打不开。', 15)),
      const SizedBox(height: 26),
      AnimatedBuilder(animation: auto, builder: (_, _) => PrimaryButton(g.habit.kind == 'app' ? st.habitName(g.habit) : '开始', height: 62, fill: auto.value, onPressed: start)),
      if (works) Padding(padding: const EdgeInsets.only(top: 12), child: GlassButton('我来做事', color: t.ink, onPressed: _work)),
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
        Row(spacing: 12, children: [for (final id in Roads.ALL) Expanded(child: GlassButton(Roads.NAMES[id]!, height: 60, color: t.ink, onPressed: () => _pick(id)))]),
      ]);

  Widget _why(Bw t) => _col([
        _title(t, why?.title ?? '身体在要一样东西', 32),
        const SizedBox(height: 14),
        _sub(t, why?.why ?? '电脑答应给你，却没有给。换一条路，去真的有的地方。', 18),
        if (why != null) Padding(padding: const EdgeInsets.only(top: 12), child: _sub(t, '可靠程度：${why!.ev}　知识库第 ${why!.index + 1} 条', 13)),
        const SizedBox(height: 26),
        PrimaryButton('知道了', onPressed: _ask),
      ]);

  Widget _do(Bw t) {
    final h = _habit;
    if (h.kind == 'read') return _read(t);
    if (h.kind == 'camera') {
      return _col([
        _title(t, '去拍 $_amount 张照片', 38),
        const SizedBox(height: 10),
        _sub(t, '拿上手机，看看周围，找一样平时没注意的东西。拍完回来按一下。'),
        const SizedBox(height: 26),
        PrimaryButton('拍好了', onPressed: () {
          r.achieved(now);
          _after();
        }),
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
        GlassButton('听够了', expand: false, color: t.ink, onPressed: _finish),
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
      if (over && !went) Padding(padding: const EdgeInsets.only(bottom: 10), child: PrimaryButton('继续', onPressed: () => setState(() => went = true))),
      GlassButton('停在这里', color: t.ink, onPressed: _finish),
    ]);
  }

  /// 灯下的一张纸：只写 2 分钟
  Widget _paper(Bw t) {
    final task = st.nextTask;
    return _col([
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(task.isEmpty ? '写差一点也行，先写第一句' : task, style: Tx.headline.copyWith(color: t.ink, fontSize: 18, shadows: kOnScene))),
        const SizedBox(width: 14),
        Text(_clock, style: Tx.number(38, color: t.ink, weight: FontWeight.w300).copyWith(shadows: kOnScene)),
      ]),
      const SizedBox(height: 14),
      _Sheet(
        child: SizedBox(
          height: math.min(360, MediaQuery.sizeOf(context).height * 0.44),
          child: TextField(
            controller: text,
            focusNode: paper,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            cursorColor: const Color(0xFF3A4651),
            style: Tx.body.copyWith(fontSize: 18, height: 1.8, color: const Color(0xFF23262A)),
            decoration: const InputDecoration(
              filled: false,
              isCollapsed: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: '第一句……',
              hintStyle: TextStyle(color: Color(0x8023262A), fontFamilyFallback: kFontFallback),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      ThinLine(secs / (_amount * 60)),
      const SizedBox(height: 12),
      if (over && !went) ...[
        PrimaryButton('继续写', onPressed: () => setState(() => went = true)),
        const SizedBox(height: 10),
      ],
      GlassButton(over || r.did ? '就写到这里' : '停在这里', color: t.ink, onPressed: _finish),
    ]);
  }

  Widget _read(Bw t) {
    final p = st.page(win.reads);
    final note = r.did ? (turned < _amount ? '读了 $turned 页' : '够了。想读就接着读') : '';
    return _col([
      _sub(t, p.title, 15),
      const SizedBox(height: 14),
      _Sheet(
        child: AnimatedSwitcher(
          duration: M.slow,
          layoutBuilder: (c, prev) => Stack(alignment: Alignment.topLeft, children: [...prev, ?c]),
          child: Text(p.text, key: ValueKey(pageNo), style: Tx.body.copyWith(fontSize: 19, height: 1.95, color: const Color(0xFF23262A))),
        ),
      ),
      SizedBox(height: 34, child: Center(child: _sub(t, note, 14))),
      PrimaryButton('下一页', onPressed: _turn),
      const SizedBox(height: 6),
      Center(child: _low(t, '就读到这里', _stopReading)),
    ]);
  }

  Widget _write(Bw t) => _col([
        _title(t, '写下第一步', 38),
        const SizedBox(height: 10),
        _sub(t, st.nextTask.isEmpty ? '小到 2 分钟能做完，比如「打开文档」。' : st.nextTask),
        const SizedBox(height: 20),
        TextField(controller: text, autofocus: true, style: Tx.headline.copyWith(color: t.ink, fontWeight: FontWeight.w400), onSubmitted: (_) => _wrote(), decoration: const InputDecoration(hintText: '第一步是……')),
        const SizedBox(height: 16),
        PrimaryButton('写好了', onPressed: _wrote),
        const SizedBox(height: 6),
        Center(child: _low(t, '先不写', leave)),
      ]);

  Widget _three(Bw t, String title, String sub, List<(String, int)> l, void Function(int) tap, {required bool enter}) => _col([
        if (r.mode == 'calm') _sub(t, '时间到了。', 17),
        _title(t, title, 40),
        const SizedBox(height: 8),
        _sub(t, sub),
        const SizedBox(height: 26),
        Row(spacing: 12, children: [for (final x in l) Expanded(child: GlassButton(x.$1, height: 60, color: t.ink, onPressed: () => tap(x.$2)))]),
        const SizedBox(height: 12),
        if (saved.isNotEmpty && screen == 'after')
          GlassButton('打开刚才写的，接着写', color: t.ink, onPressed: () async {
            await WinHost.open(saved);
            await _close(away: true);
          }),
        if (enter) Center(child: _low(t, '还是进去', _enter)),
      ]);
}

/// 灯下的纸
class _Sheet extends StatelessWidget {
  final Widget child;
  const _Sheet({required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 20))]),
        child: Metal(
          stuff: Stuff.paper,
          lively: false,
          shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          child: SizedBox(width: double.infinity, child: Padding(padding: const EdgeInsets.fromLTRB(28, 26, 28, 26), child: child)),
        ),
      );
}
