// 首页：一镜到底。六个地方一个镜头连着：现在 → 累 → 无聊 → 躲事 → 专注 → 我 → 现在。
// 往上滑镜头往前走，左右滑绕着看；点「开始」镜头走近，事情就在那个地方做。
import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'lock_pages.dart';
import 'mine.dart';
import 'now.dart';
import 'road_page.dart';
import 'roads.dart';

const placeNames = ['现在', '累', '无聊', '躲事', '专注', '我'];

/// 正在那个地方做什么
enum Doing { none, sound, timer, write, step, read, ask }

class JourneyPage extends StatefulWidget {
  final AppStore store;
  const JourneyPage({super.key, required this.store});
  @override
  State<JourneyPage> createState() => JourneyPageState();
}

class JourneyPageState extends State<JourneyPage> {
  final cam = TripCamera();
  Map<String, dynamic> data = {};
  bool loaded = false, guardOff = false, sheetOpen = false, hint = true, covered = false;
  Timer? clock, hush, ticking;
  int minutes = 25;

  // 做事的时候
  Doing doing = Doing.none;
  bool panel = false, did = false, over = false;
  String road = '';
  int amount = 1, least = 60, secs = 0, turned = 0;
  DateTime t0 = DateTime.now(), shown = DateTime.now();
  ({String title, String text}) page = (title: '', text: '');
  final note = TextEditingController();
  final paper = FocusNode();
  final keys = FocusNode();

  @override
  void initState() {
    super.initState();
    cam.addListener(_moved);
    refresh();
    clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && doing == Doing.none) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    hush?.cancel();
    ticking?.cancel();
    if (doing == Doing.sound) Guard.noise('off');
    cam.dispose();
    note.dispose();
    paper.dispose();
    keys.dispose();
    super.dispose();
  }

  int _place = 0;
  void _moved() {
    if (cam.travelling && hint) setState(() => hint = false);
    if (cam.place != _place) setState(() => _place = cam.place);
  }

  Future<void> refresh() async {
    final d = await Guard.roads();
    final st = Guard.android ? await Guard.status() : <String, dynamic>{};
    if (!mounted) return;
    setState(() {
      data = d;
      loaded = true;
      guardOff = Guard.android && st.isNotEmpty && st['accessibility'] != true;
    });
  }

  /// 回到小屋（从通知、小组件跳过来时）
  void home() {
    if (doing != Doing.none) _back();
    cam.put(0);
  }

  Future<void> openCalm() async {
    if (sheetOpen || data['calm'] is Map) return;
    sheetOpen = true;
    await showCalm(context);
    sheetOpen = false;
    await refresh();
  }

  Future<String> _do(Map<String, dynamic> op) async {
    final r = await Guard.roadsDo(op);
    await refresh();
    if (r.isNotEmpty && mounted) toast(context, r);
    return r;
  }

  /// 打开一页：镜头走近，那一页停在前面。回来时镜头退回去
  Future<void> _open(Widget p) async {
    if (cam.travelling || cam.busy) return;
    setState(() => covered = true);
    cam.busy = true;
    cam.nearer(true);
    await Navigator.of(context).push(tripRoute<void>(p));
    cam.busy = false;
    if (!mounted) return;
    setState(() => covered = false);
    cam.nearer(false);
    await refresh();
  }

  // ======================= 在那个地方做事 =======================

  Map _roadData(String id) => roadOf(data, id) ?? const {};
  Map _habit(String id) {
    final h = habitsOf(data, id), k = _roadData(id)['habit'];
    return h.where((x) => x['k'] == k).firstOrNull ?? h.first;
  }

  String _todo(String id) {
    final d = '${_roadData(id)['do'] ?? ''}';
    return d.isEmpty ? '${_habit(id)['tiny']}' : d;
  }

  Future<void> _begin(String id) async {
    if (doing != Doing.none || cam.busy || cam.travelling) return;
    final h = _habit(id), kind = '${h['kind']}';
    if (kind == 'camera' || kind == 'app') {
      await _do({'op': 'start', 'road': id});
      return;
    }
    final tiny = int.tryParse(RegExp(r'\d+').firstMatch('${h['tiny']}')?.group(0) ?? '') ?? 1;
    road = id;
    amount = math.max(tiny, asInt(_roadData(id)['amount'], tiny));
    least = tiny * 60;
    did = over = panel = false;
    secs = turned = 0;
    note.clear();
    cam.busy = true;
    final i = tripPlaces.indexOf(id);
    switch (kind) {
      case 'read':
        // 镜头一直推到白页占满：那一页就是要读的
        setState(() => doing = Doing.read);
        page = await Guard.page();
        if (!mounted || doing != Doing.read) return;
        cam.ride(i + 0.47, done: _ready);
      case 'step' || 'timer' when kind == 'step' || h['k'] == 'start':
        setState(() => doing = kind == 'step' ? Doing.step : Doing.write);
        cam.ride(i - 0.47, done: _ready);
      default:
        setState(() => doing = kind == 'sound' ? Doing.sound : Doing.timer);
        cam.nearer(true);
        if (doing == Doing.sound) unawaited(Guard.noise('rain'));
        Timer(Duration(milliseconds: SceneView.still ? 0 : 800), _ready);
    }
  }

  void _ready() {
    if (!mounted || doing == Doing.none || doing == Doing.ask) return;
    t0 = shown = DateTime.now();
    setState(() => panel = true);
    if (doing == Doing.write || doing == Doing.step) paper.requestFocus();
    ticking?.cancel();
    ticking = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final s = DateTime.now().difference(t0).inSeconds;
    if (s == secs || doing == Doing.read || doing == Doing.step) return;
    setState(() {
      secs = s;
      if (s >= amount * 60) over = true;
    });
    if (s >= least) _done();
    if (s > amount * 60 + 1800) _finish();
  }

  /// 做到最小的那一点就记上，只记一次
  void _done() {
    if (did) return;
    did = true;
    HapticFeedback.lightImpact();
    unawaited(Guard.roadsDo({'op': 'did', 'road': road}));
    if (mounted) setState(() {});
  }

  void _turn() {
    if (DateTime.now().difference(shown).inSeconds >= 4) {
      turned++;
      _done();
    }
    shown = DateTime.now();
    unawaited(Guard.roadsDo({'op': 'turn'}).then((_) async {
      final p = await Guard.page();
      if (mounted) setState(() => page = p);
    }));
  }

  /// 停下。做到了就问一句好点了吗，没做到就直接回去
  Future<void> _finish() async {
    final was = doing;
    ticking?.cancel();
    paper.unfocus();
    if (was == Doing.sound) unawaited(Guard.noise('off'));
    if (was == Doing.read && DateTime.now().difference(shown).inSeconds >= 8) _done();
    final text = note.text.trim();
    if (was == Doing.step) {
      if (text.length < 2) {
        toast(context, '写几个字就行。');
        return;
      }
      unawaited(Guard.roadsDo({'op': 'first', 'text': text}));
      _done();
    }
    if ((was == Doing.write || was == Doing.step) && text.isNotEmpty) {
      final s = widget.store;
      s.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'write', text: text, minutes: math.max(1, secs ~/ 60)));
      await s.save();
    }
    if (!mounted) return;
    if (!did) return _back();
    setState(() => panel = false);
    void ask() {
      if (mounted) {
        setState(() {
          doing = Doing.ask;
          panel = true;
        });
      }
    }

    final i = tripPlaces.indexOf(road);
    cam.nearer(true);
    cam.s == i ? ask() : cam.ride(i * 1.0, done: ask);
  }

  void _feel(int v) {
    unawaited(Guard.roadsDo({'op': 'feel', 'road': road, 'v': v}).then((_) => refresh()));
    _back();
  }

  void _back() {
    ticking?.cancel();
    paper.unfocus();
    if (doing == Doing.sound) unawaited(Guard.noise('off'));
    void end() {
      if (!mounted) return;
      cam.busy = false;
      cam.nearer(false);
      setState(() => doing = Doing.none);
      unawaited(refresh());
    }

    setState(() => panel = false);
    final i = tripPlaces.indexOf(road);
    if (cam.s == i || i < 0) return end();
    cam.nearer(true); // 字先不回来，等镜头退到原处
    cam.ride(i * 1.0, done: end);
  }

  // ======================= 专注 =======================

  TaskItem? get _next {
    final g = widget.store.active;
    return g == null ? null : (widget.store.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]).where((k) => !k.done && !k.skip).firstOrNull;
  }

  Future<void> _focus() async {
    final s = widget.store;
    if (s.session == null && !await startFocus(context, s, minutes: minutes)) return;
    if (mounted) await _open(SessionPage(store: s));
  }

  // ======================= 手指、滚轮、键盘 =======================

  Offset _from = Offset.zero;
  bool _side = false;

  void _wheel(double d) {
    if (cam.travelling || cam.busy || d.abs() < 12) return;
    _step(d > 0 ? 1 : -1);
  }

  void _step(int d) => cam.goTo((cam.place + d + 6) % 6, seconds: 2.4);

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent || paper.hasFocus) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape && doing != Doing.none) {
      doing == Doing.ask ? _back() : _finish();
    } else if (doing != Doing.none) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.pageDown) {
      _step(1);
    } else if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.pageUp) {
      _step(-1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ======================= 画面 =======================

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), wide = size.width > size.height * 1.1;
    return PopScope(
      canPop: doing == Doing.none && _place == 0,
      onPopInvokedWithResult: (done, _) {
        if (done) return;
        doing == Doing.none ? cam.goTo(0) : (doing == Doing.ask ? _back() : _finish());
      },
      child: Focus(
        focusNode: keys,
        autofocus: true,
        onKeyEvent: _key,
        child: MouseRegion(
          onHover: (e) => Tilt.pointer(e.position, size),
          child: Listener(
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) _wheel(e.scrollDelta.dy);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) {
                _from = d.globalPosition;
                _side = false;
                cam.grab();
              },
              onPanUpdate: (d) {
                final o = d.globalPosition - _from;
                if (!_side && o.dx.abs() > 14 && o.dx.abs() > o.dy.abs() * 1.6) _side = true;
                cam.pull(_side ? 0 : -o.dy / size.height, o.dx / size.width);
              },
              onPanEnd: (_) => cam.release(turn: !_side),
              onPanCancel: () => cam.release(turn: false),
              child: TripStage(
                camera: cam,
                child: Stack(fit: StackFit.expand, children: [
                  _now(size, wide),
                  for (final id in roadIds) _road(id, size, wide),
                  _focusStop(size, wide),
                  _mine(size, wide),
                  _rail(wide),
                  if (hint && loaded && doing == Doing.none && !covered) _tip(),
                  _activity(size, wide),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 一个地方的字和按钮：手机在底下，宽屏在右边
  Widget _foot(int at, Size size, bool wide, List<(double, Widget)> l) {
    final pad = MediaQuery.paddingOf(context);
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: wide ? MainAxisAlignment.center : MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final x in l) Fly(at: at, depth: x.$1, child: x.$2)],
    );
    if (wide) {
      final w = math.min(470.0, size.width * 0.42);
      return Positioned(right: math.max(84, size.width * 0.09), top: 24, bottom: 24, width: w, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w, child: col))));
    }
    return Positioned(left: 24, right: 24, bottom: pad.bottom + 34, child: col);
  }

  Widget _title(String s, bool wide) => Text(s, style: Tx.largeTitle.copyWith(color: Colors.white, fontSize: wide ? 60 : 42, height: 1.12, fontWeight: FontWeight.w600, letterSpacing: 1, shadows: kOnScene));
  Widget _line(String s, bool wide, {double right = 40}) =>
      Padding(padding: EdgeInsets.only(top: 6, right: right), child: Text(s, maxLines: 3, overflow: TextOverflow.ellipsis, style: Tx.body.copyWith(color: const Color(0xFFC9CFD6), fontSize: wide ? 19 : 17, shadows: kOnScene)));

  Widget _now(Size size, bool wide) {
    final t = Bw.of(context), now = DateTime.now(), pad = MediaQuery.paddingOf(context);
    final line = '${data['line'] ?? ''}', notice = '${data['notice'] ?? ''}';
    final time = FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(clockText(now), style: Tx.number(wide ? 120 : 82, color: Colors.white, weight: FontWeight.w200).copyWith(shadows: kOnScene)));
    // 该走哪条路：夜里先「累」，有事先「躲事」。那一块是亮的钛，另外两块是暗的
    final lead = isNight(widget.store.profile, now) ? 'tired' : (line.startsWith('有事') ? 'avoid' : '');
    final next = widget.store.session != null ? '正在专注' : (_next == null ? '今天' : '下一件事：${_next!.title}');
    Widget? card;
    if (guardOff) {
      card = Glass(
        child: Row(children: [
          Expanded(child: Text('守护没有打开，它不会出现。', style: Tx.callout.copyWith(color: t.ink))),
          const SizedBox(width: 12),
          PrimaryButton('去打开', expand: false, height: 42, onPressed: () => Guard.open('accessibility')),
        ]),
      );
    } else if (notice.isNotEmpty) {
      card = Glass(
        tint: kAccent,
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(notice, style: Tx.callout.copyWith(color: t.ink)),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _do({'op': 'seen'}), child: const Text('知道了'))),
        ]),
      );
    } else if (lowMood(widget.store.reviews, now)) {
      card = Glass(child: Text('这两周你写下的心情都不太好。找朋友、老师，或者学校的心理中心聊聊，会比一个软件有用。', style: Tx.callout.copyWith(color: t.ink)));
    }
    final foot = <(double, Widget)>[
      if (wide) ...[(1.5, time), (1.15, _line(line, wide)), (1.0, const SizedBox(height: 34))],
      if (card != null) (0.95, Padding(padding: const EdgeInsets.only(bottom: 12), child: card)),
      (
        0.8,
        Row(spacing: 10, children: [
          for (final id in roadIds) Expanded(child: _Tile(name: roadNames[id]!, todo: _todo(id), bright: lead.isEmpty || lead == id, onTap: () => cam.goTo(tripPlaces.indexOf(id)))),
        ])
      ),
      (
        0.66,
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: GlassButton(next, height: 46, color: t.ink, onPressed: () => _open(TodayPage(store: widget.store))),
        )
      ),
    ];
    return Stack(fit: StackFit.expand, children: [
      if (!wide) ...[
        Positioned(left: 26, right: 60, top: pad.top + size.height * 0.055, child: Fly(at: 0, depth: 1.5, child: time)),
        Positioned(left: 26, right: 40, top: pad.top + size.height * 0.055 + 92, child: Fly(at: 0, depth: 1.15, child: _line(line, wide, right: 0))),
      ],
      _foot(0, size, wide, foot),
    ]);
  }

  Widget _road(String id, Size size, bool wide) {
    final i = tripPlaces.indexOf(id), r = _roadData(id), t = Bw.of(context);
    final last = [for (final x in (r['last'] is List ? r['last'] as List : const [])) '$x'];
    final observe = r.isNotEmpty && asInt(r['stage']) == 0 && r['paused'] != true;
    final say = r['swap'] == true ? '这个好像不合适，换一个？' : (observe ? '只看不拦' : '');
    return _foot(i, size, wide, [
      (1.35, _title(roadNames[id]!, wide)),
      (
        1.1,
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: _line(_todo(id), wide, right: 12)),
          if (say.isEmpty && last.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: SizedBox(width: math.min(last.length, 10) * 13.0, child: ResultDots(last))),
        ])
      ),
      if (say.isNotEmpty) (1.0, Padding(padding: const EdgeInsets.only(top: 6), child: Text(say, style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene)))),
      (
        0.8,
        Padding(
          padding: EdgeInsets.only(top: wide ? 30 : 20),
          child: Row(children: [
            Expanded(child: PrimaryButton('开始', height: 56, onPressed: () => _begin(id))),
            const SizedBox(width: 10),
            _Round(CupertinoIcons.slider_horizontal_3, '这条路', () => _open(RoadPage(store: widget.store, road: id))),
          ]),
        )
      ),
    ]);
  }

  Widget _focusStop(Size size, bool wide) {
    final s = widget.store, on = s.session != null;
    return _foot(4, size, wide, [
      (1.35, _title('专注', wide)),
      (1.1, _line(on ? (s.session!.title.isEmpty ? '灯还亮着。' : s.session!.title) : '定一段时间，只做一件事。', wide)),
      if (!on)
        (
          0.95,
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(spacing: 8, children: [
              for (final m in const [15, 25, 45, 60]) Expanded(child: _Choice('$m 分', minutes == m, () => setState(() => minutes = m))),
            ]),
          )
        ),
      (
        0.8,
        Padding(
          padding: EdgeInsets.only(top: wide ? 26 : 18),
          child: Row(children: [
            Expanded(child: PrimaryButton(on ? '看剩余时间' : '开始', height: 56, onPressed: _focus)),
            const SizedBox(width: 10),
            _Round(CupertinoIcons.slider_horizontal_3, '更多', () => _open(on ? SessionPage(store: s) : FocusPage(store: s, task: _next))),
          ]),
        )
      ),
    ]);
  }

  Widget _mine(Size size, bool wide) => _foot(5, size, wide, [
        (1.35, _title('我', wide)),
        (1.1, _line(rhythmFinding(rhythmOf(data['rhythm'])), wide, right: 20)),
        (0.8, Padding(padding: EdgeInsets.only(top: wide ? 30 : 20), child: PrimaryButton('规律、工具和设置', height: 56, onPressed: () => _open(MinePage(store: widget.store))))),
      ]);

  /// 右边的刻度：六个地方，点一下直接飞过去
  Widget _rail(bool wide) {
    final off = doing != Doing.none || covered;
    return Positioned(
      right: wide ? 10 : 0,
      top: 0,
      bottom: wide ? 0 : MediaQuery.sizeOf(context).height * 0.12,
      child: IgnorePointer(
        ignoring: off,
        child: AnimatedOpacity(
          opacity: off ? 0 : 1,
          duration: M.slow,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 6; i++)
              Semantics(
                button: true,
                selected: i == _place,
                label: placeNames[i],
                child: ExcludeSemantics(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => cam.goTo(i),
                      child: SizedBox(
                        height: 44,
                        width: wide ? 84 : 46,
                        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (wide) Text(placeNames[i], style: Tx.footnote.copyWith(color: Colors.white.withValues(alpha: i == _place ? 0.95 : 0.5), shadows: kOnScene)),
                          const SizedBox(width: 8),
                          AnimatedContainer(
                            duration: M.normal,
                            curve: M.curve,
                            width: i == _place ? 24 : 12,
                            height: 2,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(color: i == _place ? Colors.white : const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(1), boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 6)]),
                          ),
                        ]),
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

  Widget _tip() => Positioned(
        left: 0,
        right: 0,
        bottom: MediaQuery.paddingOf(context).bottom + 9,
        child: IgnorePointer(child: Text(Guard.win ? '滚轮往下，镜头往前走' : '往上滑，镜头往前走', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: const Color(0x99FFFFFF)))),
      );

  // ---------------- 做事的时候 ----------------

  Widget _activity(Size size, bool wide) {
    final on = doing != Doing.none && panel;
    return IgnorePointer(
      ignoring: !on,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        reverseDuration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOut,
        layoutBuilder: (c, p) => Stack(fit: StackFit.expand, children: [...p, ?c]),
        child: !on
            ? const SizedBox.expand()
            : KeyedSubtree(
                key: ValueKey(doing),
                child: switch (doing) {
                  Doing.read => _paper(size, wide, _reading()),
                  Doing.write || Doing.step => _paper(size, wide, _writing()),
                  Doing.ask => _side3(size, wide, [
                      Text('好点了吗？', textAlign: wide ? TextAlign.left : TextAlign.center, style: Tx.title1.copyWith(color: Colors.white, fontSize: 32, shadows: kOnScene)),
                      const SizedBox(height: 24),
                      Row(spacing: 10, children: [for (final x in const [('好一点', 2), ('一样', 1), ('更差', 0)]) Expanded(child: PrimaryButton(x.$1, height: 60, onPressed: () => _feel(x.$2)))]),
                    ]),
                  _ => _side3(size, wide, _counting(wide)),
                },
              ),
      ),
    );
  }

  /// 安静的几样，放在画面空的地方
  Widget _side3(Size size, bool wide, List<Widget> l) {
    final col = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: l);
    if (wide) return Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: math.max(84, size.width * 0.09)), child: SizedBox(width: math.min(470, size.width * 0.42), child: col)));
    return Align(alignment: Alignment(0, road == 'tired' ? -0.12 : 0.62), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: col)));
  }

  String get _left {
    final total = amount * 60, v = secs < total ? total - secs : secs;
    return '${v ~/ 60}:${pad2(v % 60)}';
  }

  List<Widget> _counting(bool wide) {
    final a = wide ? TextAlign.left : TextAlign.center;
    final say = doing == Doing.sound
        ? (did ? '记上了。想听多久都行。' : '闭上眼睛听。手机放着就好。')
        : (over ? '到了。继续，还是停？' : (const {'eyes': '闭上眼睛，听听周围有几种声音。', 'stretch': '站起来，伸一伸肩膀和腰。', 'desk': '只收眼前这一块。'}[_habit(road)['k']] ?? '慢慢来。'));
    return [
      FittedBox(fit: BoxFit.scaleDown, alignment: wide ? Alignment.centerLeft : Alignment.center, child: Text(_left, style: Tx.number(wide ? 120 : 96, color: Colors.white, weight: FontWeight.w200).copyWith(shadows: kOnScene))),
      const SizedBox(height: 16),
      Text(Guard.win && doing == Doing.sound && !did ? '手离开键盘，闭上眼睛听。' : say, textAlign: a, style: Tx.body.copyWith(color: Colors.white, shadows: kOnScene)),
      const SizedBox(height: 18),
      Center(widthFactor: 1, child: SizedBox(width: 280, child: ThinLine(secs / (amount * 60)))),
      const SizedBox(height: 24),
      Center(child: GlassButton(doing == Doing.sound ? '听够了' : '停在这里', expand: false, color: Colors.white, onPressed: _finish)),
    ];
  }

  /// 纸占满了整个屏幕：深色的字直接印在上面
  static const _ink = Color(0xFF1A1C1F);
  Widget _paper(Size size, bool wide, Widget child) {
    final pad = MediaQuery.paddingOf(context), keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(padding: EdgeInsets.fromLTRB(30, pad.top + (wide ? 56 : 28), 30, math.max(pad.bottom + 26, keyboard + 14)), child: child),
      ),
    );
  }

  Widget _reading() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(page.title, style: Tx.title2.copyWith(color: _ink, fontSize: 24)),
        const SizedBox(height: 14),
        Expanded(
          child: AnimatedSwitcher(
            duration: M.slow,
            layoutBuilder: (c, p) => Stack(fit: StackFit.expand, children: [...p, ?c]),
            child: SingleChildScrollView(key: ValueKey(page.text), child: Text(page.text, style: Tx.body.copyWith(fontSize: 18, height: 1.95, color: _ink))),
          ),
        ),
        Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(did ? (turned < amount ? '读了 $turned 页' : '够了。想读就接着读') : ' ', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: const Color(0xCC1A1C1F)))),
        Row(spacing: 10, children: [
          Expanded(child: _InkButton('就读到这里', _finish, solid: false)),
          Expanded(child: _InkButton('下一页', _turn)),
        ]),
      ]);

  Widget _writing() {
    final step = doing == Doing.step, task = _next?.title ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(task.isEmpty ? (step ? '写下第一步' : '先写第一句') : task, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.title2.copyWith(color: _ink))),
        if (!step) Padding(padding: const EdgeInsets.only(left: 14), child: Text(_left, style: Tx.number(30, color: _ink, weight: FontWeight.w300))),
      ]),
      const SizedBox(height: 12),
      Expanded(
        child: TextField(
          controller: note,
          focusNode: paper,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          cursorColor: _ink,
          style: Tx.body.copyWith(fontSize: 19, height: 1.9, color: _ink),
          decoration: InputDecoration(
            filled: false,
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintText: step ? '小到 2 分钟能做完，比如「打开文档」' : '写差一点也行',
            hintStyle: const TextStyle(color: Color(0x991A1C1F), fontFamilyFallback: kFontFallback),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(spacing: 10, children: [
        if (!step)
          Expanded(
            child: _InkButton('复制', () async {
              final s = note.text.trim();
              if (s.isEmpty) return toast(context, '还没有写。');
              await Clipboard.setData(ClipboardData(text: s));
              if (mounted) toast(context, '复制好了，可以贴到你的文档里接着写。');
            }, solid: false),
          ),
        Expanded(child: _InkButton(step ? '写好了' : (did ? '就写到这里' : '停在这里'), _finish)),
      ]),
    ]);
  }
}

/// 三条路的三块钛
class _Tile extends StatelessWidget {
  final String name, todo;
  final bool bright;
  final VoidCallback onTap;
  const _Tile({required this.name, required this.todo, required this.bright, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = bright ? kOnAccent : Colors.white;
    return Press(
      onTap: onTap,
      child: Metal(
        stuff: bright ? Stuff.titanium : Stuff.dark,
        opacity: bright ? 1 : 0.88,
        shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(26))),
        child: SizedBox(
          height: 96,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: Tx.title2.copyWith(color: c, fontSize: 23, fontWeight: FontWeight.w600))),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, child: Text(todo, maxLines: 1, style: Tx.caption.copyWith(color: c.withValues(alpha: 0.76), fontSize: 12.5))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _Round(this.icon, this.tip, this.onTap);
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Press(onTap: onTap, child: Metal(stuff: Stuff.dark, opacity: 0.88, shape: const CircleBorder(), child: SizedBox(width: 56, height: 56, child: Icon(icon, size: 21, color: Colors.white, semanticLabel: tip)))),
      );
}

class _Choice extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onTap;
  const _Choice(this.text, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Semantics(
        selected: on,
        child: Press(
          onTap: onTap,
          child: DecoratedBox(
            decoration: ShapeDecoration(color: on ? const Color(0x2EFFFFFF) : const Color(0x8015181C), shape: StadiumBorder(side: BorderSide(color: on ? const Color(0xCCDFF1FB) : const Color(0x29FFFFFF)))),
            child: SizedBox(height: 44, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: Tx.callout.copyWith(color: on ? Colors.white : const Color(0xFFC9CFD6)))))),
          ),
        ),
      );
}

/// 纸上的按钮：墨色
class _InkButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool solid;
  const _InkButton(this.text, this.onTap, {this.solid = true});
  @override
  Widget build(BuildContext context) => Press(
        onTap: onTap,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: solid ? const Color(0xFF1A1C1F) : const Color(0x141A1C1F), shape: StadiumBorder(side: BorderSide(color: solid ? const Color(0xFF1A1C1F) : const Color(0x661A1C1F)))),
          child: SizedBox(height: 54, child: Center(child: Text(text, style: Tx.headline.copyWith(color: solid ? const Color(0xFFEEF0F2) : const Color(0xFF1A1C1F))))),
        ),
      );
}
