// 首页：中间一颗灯球，四块钛板贴着它。上面换分页，下面四个地方；点灯球就能跟 AI 说话。
// 灯球和板都由 LampStage 画，这里只管字、手指和去哪。
import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/talk.dart';
import '../core/dates.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import '../guard/voice.dart';
import 'common.dart';
import 'doing.dart';
import 'goal_form.dart';
import 'lock_pages.dart';
import 'mine.dart';
import 'now.dart';
import 'practice.dart';
import 'review.dart';
import 'road_page.dart';
import 'roads.dart';
import 'tabs.dart';
import 'urge.dart';

const orbTabs = ['光球', '专注', '拦截', '听雨', '读书', '留白'];
const orbNav = ['主页', '计划', '记录', '自己'];
const _navIcons = [CupertinoIcons.house, CupertinoIcons.calendar, CupertinoIcons.chart_bar, CupertinoIcons.person];

/// 一块板上的字和按了去哪
typedef PadSay = ({String title, String sub, VoidCallback act});

class OrbPage extends StatefulWidget {
  final AppStore store;
  const OrbPage({super.key, required this.store});
  @override
  State<OrbPage> createState() => OrbPageState();
}

class OrbPageState extends State<OrbPage> {
  Map<String, dynamic> data = {};
  bool loaded = false, guardOff = false, hintOff = false, moodSeen = false, sheet = false;
  int tab = 0, nav = 0;

  /// 正在换字的那几块
  final swapping = <int>{};
  late List<PadSay> pads = _sets(0);
  String sound = 'rain', said = '', saidMore = '';
  ({String title, String text}) page = (title: '', text: '');
  Timer? clock, saying;
  final keys = FocusNode();

  // 跟灯球说话
  Spot? talk;
  bool hearing = false, demo = false;
  String able = 'none', ask = '';
  TalkTurn? turn;
  final before = <({bool me, String text})>[];
  final words = TextEditingController();
  final box = FocusNode();
  int round = 0;

  AppStore get s => widget.store;

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
    unawaited(ReadSize.load());
    ReadSize.big.addListener(_fill);
    s.addListener(_fill);
    clock = Timer.periodic(const Duration(seconds: 20), (_) => _fill());
    unawaited(Voice.able().then((v) => mounted ? setState(() => able = v) : null));
    unawaited(SharedPreferences.getInstance().then((p) => mounted ? setState(() => hintOff = p.getBool('hintOff') == true) : null));
    box.addListener(() {
      if (box.hasFocus && talk == Spot.answer) _mode(Spot.listen);
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    saying?.cancel();
    ReadSize.big.removeListener(_fill);
    s.removeListener(_fill);
    unawaited(Voice.cancel());
    words.dispose();
    box.dispose();
    keys.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final d = await Guard.roads(), st = Guard.android ? await Guard.status() : const <String, dynamic>{}, p = await Guard.page();
    if (!mounted) return;
    data = d;
    page = p;
    loaded = true;
    guardOff = Guard.android && st.isNotEmpty && st['accessibility'] != true;
    _fill();
  }

  void _fill() {
    if (mounted) setState(() => pads = _sets(tab));
  }

  // ======================= 四块板 =======================

  Future<void> _go(Widget p) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => p));
    if (mounted) await refresh();
  }

  Future<void> _focus(int min, {String title = '', String task = ''}) async {
    if (s.session == null && !await startFocus(context, s, minutes: min, title: title, taskId: task)) return;
    if (mounted) await _go(SessionPage(store: s));
  }

  /// 今天拦下几次
  int get _caught {
    final t = todayStr();
    return [for (final r in asMaps(data['roads'])) ...asMaps(r['hits'])].where((h) => const {'new', 'left', 'old'}.contains(h['r']) && ymd(DateTime.fromMillisecondsSinceEpoch(asInt(h['t']))) == t).length;
  }

  PadSay get _guard {
    final off = guardOff, sub = off ? '没打开\n点这里去开' : '开着\n今天拦下 $_caught 次';
    return (title: '守护', sub: sub, act: () => off ? unawaited(Guard.open('accessibility')) : unawaited(_go(WatchPage(store: s))));
  }

  PadSay _road(String id) {
    final r = roadOf(data, id) ?? const {}, w = asMap(r['week']), n = asInt(w['self']) + asInt(w['new']), d = '${r['do'] ?? ''}';
    final more = r['swap'] == true ? '可以换一个' : (r.isNotEmpty && asInt(r['stage']) == 0 && r['paused'] != true ? '只看不拦' : '这周走了 $n 次');
    return (title: roadNames[id]!, sub: '${d.isEmpty ? habitsOf(data, id).first['tiny'] : d}\n$more', act: () => unawaited(_go(RoadPage(store: s, road: id))));
  }

  static const _sounds = {'rain': '雨声', 'brown': '海浪', 'white': '白噪音'};

  List<PadSay> _sets(int i) {
    final now = DateTime.now(), next = todoToday(s).firstOrNull, on = s.session, calm = data['calm'];
    final start = calm is Map ? DateTime.fromMillisecondsSinceEpoch(asInt(calm['start'])) : null;
    PadSay focus(int m, String sub) => on != null ? (title: '专注中', sub: on.title.isEmpty ? '看剩余时间' : on.title, act: () => _go(SessionPage(store: s))) : (title: '$m 分钟', sub: sub, act: () => _focus(m));
    PadSay rain(int m, String sub) => (title: m == 0 ? '一直放' : '$m 分钟', sub: sub, act: () => _go(RunPage(title: _sounds[sound]!, say: Guard.win ? '手离开键盘，闭上眼睛听。' : '闭上眼睛听，手机放着就好。', minutes: m, rain: true, sound: sound)));
    PadSay still(String t, String sub, Widget p) => (title: t, sub: sub, act: () => _go(p));
    return switch (i) {
      0 => [
          next == null
              ? (title: '今天', sub: s.active == null ? '还空着\n说一句就排上' : '都做完了', act: () => s.active == null ? open() : go(1))
              : (title: '今天', sub: '${next.time}\n${next.title}', act: () => _focus(next.min, title: next.title, task: next.id)),
          on != null ? focus(25, '') : (title: '专注', sub: '25 分钟', act: () => _focus(25)),
          _guard,
          (title: '安心刷', sub: start == null ? '定一段时间' : (asMap(calm)['on'] == true ? '正在安心刷' : '${dayWord(start, now)} ${clockText(start)}'), act: openCalm),
        ],
      1 => [focus(15, '先热热身'), focus(25, '平常用这个'), focus(45, '一整块时间'), still('见面', '手机放下\n看着对面的人', MeetPage(store: s))],
      2 => [for (final id in roadIds) _road(id), _guard],
      3 => [rain(1, '听完就停'), rain(5, '慢慢听'), rain(0, '想停再停'), Guard.ios ? still('闭眼', '1 分钟', RunPage.of('eyes')) : (title: '声音', sub: _sounds[sound]!, act: () => setState(() {
            sound = _sounds.keys.elementAt((_sounds.keys.toList().indexOf(sound) + 1) % _sounds.length);
            pads = _sets(tab);
          }))],
      4 => [
          still('读 1 页', page.title.isEmpty ? '读完就停' : page.title, const ReadPage()),
          (title: '换一篇', sub: '下一篇', act: () async {
            await Guard.roadsDo({'op': 'turn'});
            await refresh();
          }),
          (title: '字', sub: ReadSize.big.value ? '大' : '平常', act: () => unawaited(ReadSize.flip())),
          (title: '我的书', sub: '${data['book'] ?? ''}'.isEmpty ? '放进自己的 txt' : '${data['book']}', act: _book),
        ],
      _ => [
          still('留白', '什么都不做', PracticePage(store: s, mode: 'blank')),
          still('冲浪', '3 分钟\n等那股劲过去', UrgePage(store: s)),
          still('闭眼', '1 分钟', RunPage.of('eyes')),
          still('拉伸', '1 分钟', RunPage.of('stretch')),
        ],
    };
  }

  Future<void> _book() async {
    final old = '${data['book'] ?? ''}', e = await Guard.pickBook();
    await refresh();
    if (!mounted) return;
    if (e.isNotEmpty) return toast(context, e);
    if ('${data['book'] ?? ''}' != old) _say('放好了', '${data['book']}');
  }

  /// 换分页：灯球不动，四块挨个换字，反光扫过去
  void turnTo(int i) {
    i = (i + orbTabs.length) % orbTabs.length;
    if (i == tab) return;
    final d = i > tab ? 1 : -1;
    HapticFeedback.selectionClick();
    Lamp.me.turn(d);
    tab = i;
    final to = _sets(i);
    if (SceneView.still) return setState(() => pads = to);
    for (var k = 0; k < 4; k++) {
      final n = const [0, 1, 3, 2][k];
      Timer(Duration(milliseconds: k * 75), () {
        if (!mounted || tab != i) return;
        Lamp.me.tap(n);
        setState(() => swapping.add(n));
        Timer(const Duration(milliseconds: 170), () {
          if (!mounted) return;
          setState(() {
            swapping.remove(n);
            pads = [for (var q = 0; q < 4; q++) q == n && tab == i ? _sets(i)[q] : pads[q]];
          });
        });
      });
    }
    setState(() {});
  }

  /// 底栏：主页、计划、记录、自己
  void go(int i) {
    if (talk != null) _shut();
    if (i == nav) return;
    HapticFeedback.selectionClick();
    Lamp.me.kick(0.4);
    setState(() => nav = i);
    if (i == 0) unawaited(refresh());
  }

  /// 回到首页（从通知、小组件跳过来时）
  void home() {
    if (talk != null) _shut();
    setState(() {
      nav = 0;
      tab = 0;
      swapping.clear();
      pads = _sets(0);
    });
  }

  Future<void> openCalm() async {
    if (sheet) return;
    sheet = true;
    if (data['calm'] is Map) {
      await _go(WatchPage(store: s));
    } else {
      await showCalm(context);
    }
    sheet = false;
    if (mounted) await refresh();
  }

  /// 小提示那一条：做完一件事，告诉你记上了
  void _say(String a, [String b = '']) {
    saying?.cancel();
    setState(() {
      said = a;
      saidMore = b;
    });
    saying = Timer(const Duration(milliseconds: 2800), () => mounted ? setState(() => said = '') : null);
  }

  // ======================= 跟灯球说话 =======================

  void _mode(Spot m) => setState(() => talk = m);

  /// 点灯球。没在说话：开始听；正在听：说完了
  Future<void> open() async {
    if (talk == Spot.think) return;
    HapticFeedback.lightImpact();
    Lamp.me.kick(1);
    if (talk == null) {
      before.clear();
      turn = null;
      words.clear();
      demo = false;
    }
    if (hearing) return Voice.stop();
    if (talk == Spot.listen && words.text.trim().isNotEmpty) return _send();
    _mode(Spot.listen);
    if (able == 'none') {
      _type();
    } else {
      await _hear();
    }
  }

  /// 打字：输入框要先露出来，下一帧才接得住光标
  void _type() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && talk == Spot.listen) box.requestFocus();
      });

  Future<void> _hear() async {
    final p = await SharedPreferences.getInstance(), kept = words.text.trim();
    void onText(String t) {
      if (!mounted || talk != Spot.listen) return;
      words.text = kept + t;
      Lamp.me.speak(0.9);
    }

    void onEnd(String t) {
      if (!mounted) return;
      setState(() => hearing = false);
      if (talk != Spot.listen) return;
      if (t.trim().isNotEmpty) words.text = kept + t;
      if (words.text.trim().isNotEmpty) unawaited(_send());
    }

    Future<String> start(bool online) => Voice.start(online: online, onText: onText, onLevel: (v) => Lamp.me.speak(v), onEnd: onEnd);
    setState(() => hearing = true);
    var r = await start(p.getBool('voiceOnline') == true);
    if (r == 'online' && mounted) {
      setState(() => hearing = false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('要联网才听得懂'),
          content: const Text('这台手机自己认不了中文，要把你说话的声音传给系统的识别服务。本我不留录音。'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('我打字')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('可以'))],
        ),
      );
      if (!mounted || talk != Spot.listen) return;
      if (ok != true) return _type();
      await p.setBool('voiceOnline', true);
      setState(() => hearing = true);
      r = await start(true);
    }
    if (r.isEmpty || !mounted) return;
    setState(() {
      hearing = false;
      if (r == 'none') able = 'none';
    });
    if (r == 'denied') toast(context, '话筒没有打开，先打字。');
    if (talk == Spot.listen) _type();
  }

  Future<void> _send() async {
    final q = words.text.trim();
    if (q.isEmpty || talk == Spot.think) return;
    if (hearing) await Voice.cancel();
    if (!mounted) return;
    keys.requestFocus();
    words.clear();
    final me = ++round, t0 = DateTime.now();
    Lamp.me.kick(0.5);
    setState(() {
      hearing = false;
      ask = q;
      turn = null;
      talk = Spot.think;
    });
    final r = await Talk.ask(s, data, [...before], q);
    // 至少想一小会儿：灯球要来得及走到那里
    final left = 900 - DateTime.now().difference(t0).inMilliseconds;
    if (left > 0 && !SceneView.still) await Future<void>.delayed(Duration(milliseconds: left));
    if (!mounted || me != round || talk != Spot.think) return;
    before
      ..add((me: true, text: q))
      ..add((me: false, text: r.say));
    HapticFeedback.lightImpact();
    Lamp.me.kick(0.8);
    setState(() {
      turn = r;
      talk = Spot.answer;
    });
  }

  void _shut() {
    round++;
    unawaited(Voice.cancel());
    keys.requestFocus();
    setState(() {
      talk = null;
      hearing = false;
      demo = false;
    });
    _fill();
  }

  /// 按了卡片上的按钮
  Future<void> _take(TalkCard c) async {
    if (demo) return _shut();
    Lamp.me.kick(0.9);
    switch (c.kind) {
      case CardKind.plan:
        await addSmall(s, title: c.title, at: c.at, min: c.min, day: c.day, cue: c.cue);
        _shut();
        _say('放进去了', c.title);
      case CardKind.trim:
        for (final k in sameName(s, c.title)) {
          k.min = c.min;
        }
        await s.save();
        _shut();
        _say('改短了', '${c.title}，${c.min} 分钟');
      case CardKind.goal:
        _shut();
        await _go(GoalFormPage(store: s, title: c.title));
      case CardKind.habit:
        final e = await Guard.roadsDo({'op': 'habit', 'road': c.road, 'k': c.key});
        if (!mounted) return;
        if (e.isNotEmpty) return toast(context, e);
        _shut();
        await refresh();
        _say('换好了', c.title);
      case CardKind.review:
        _shut();
        await _go(DayReviewPage(store: s));
      case CardKind.record:
        _shut();
        go(2);
      case CardKind.log:
        final k = todoToday(s).where((x) => x.title == c.title).firstOrNull;
        if (k != null) {
          k
            ..done = true
            ..doneAt = DateTime.now().millisecondsSinceEpoch;
          await s.save();
        }
        _shut();
        _say('记上了', c.title);
      case CardKind.start:
        final k = todoToday(s).firstOrNull;
        _shut();
        if (k != null) await _focus(k.min, title: k.title, task: k.id);
      case CardKind.focus:
        _shut();
        await _focus(c.min, title: c.title);
      case CardKind.rain:
        _shut();
        await _go(RunPage.of('rain', minutes: c.min));
      case CardKind.read:
        _shut();
        await _go(const ReadPage());
      case CardKind.write:
        _shut();
        await _go(WritePage(store: s));
      case CardKind.calm:
        final d = parseYmd(c.day), h = c.at.split(':').map(int.parse).toList(), a = DateTime(d.year, d.month, d.day, h[0], h[1]);
        final e = await Guard.roadsDo({'op': 'calm', 'start': a.millisecondsSinceEpoch, 'end': a.add(Duration(minutes: c.min)).millisecondsSinceEpoch});
        if (!mounted) return;
        if (e.isNotEmpty) return toast(context, e);
        _shut();
        await refresh();
        _say('定好了', '${dayWord(a, DateTime.now())} ${c.at}');
      case CardKind.why:
        _shut();
        await _go(c.road.isEmpty ? WatchPage(store: s) : RoadPage(store: s, road: c.road));
      case CardKind.call:
        if (!await Guard.dial('12356') && mounted) toast(context, '用手机打 12356。');
    }
  }

  /// 看看演示：自己走一遍，不动你的计划
  Future<void> play() async {
    Future<bool> wait(int ms) async {
      await Future<void>.delayed(Duration(milliseconds: ms));
      return mounted && demo && talk != null;
    }

    Lamp.me.kick(1);
    setState(() {
      demo = true;
      turn = null;
      words.clear();
      talk = Spot.listen;
    });
    if (!await wait(1300)) return;
    const q = '我想过英语四级，每天都没时间背单词';
    for (var i = 1; i <= q.length; i++) {
      words.text = q.substring(0, i);
      Lamp.me.speak(0.8);
      if (!await wait(70)) return;
    }
    if (!await wait(500)) return;
    words.clear();
    setState(() {
      ask = q;
      talk = Spot.think;
    });
    if (!await wait(1500)) return;
    Lamp.me.kick(0.8);
    setState(() {
      turn = const TalkTurn('先从小的开始，一天 10 个。放在晚上 7 点半，可以吗？', card: TalkCard(CardKind.plan, title: '背 10 个单词', at: '19:30', day: '每天', min: 10));
      talk = Spot.answer;
    });
  }

  // ======================= 手指、键盘 =======================

  double _drag = 0;
  int _held = -1;

  void _down(Offset o) {
    if (nav != 0 || talk != null) return;
    final f = Lamp.me.fit;
    _held = f.pad(o);
    if (_held >= 0) {
      final r = f.rect(Lamp.me.pads[_held]);
      Lamp.me.press(_held, Offset((o.dx - r.left) / r.width - 0.5, (o.dy - r.top) / r.height - 0.5));
    } else if ((o - Lamp.me.ball).distance < Lamp.me.radius) {
      Lamp.me.kick(0.4);
    }
  }

  void _up(Offset o) {
    Lamp.me.release();
    if ((o - Lamp.me.ball).distance < Lamp.me.radius * 1.04 && (nav == 0 || talk != null)) {
      unawaited(open());
    } else if (nav == 0 && talk == null && _held >= 0 && Lamp.me.fit.pad(o) == _held) {
      HapticFeedback.lightImpact();
      Lamp.me.kick(0.6);
      pads[_held].act();
    } else if (talk != null && box.hasFocus) {
      keys.requestFocus();
    }
    _held = -1;
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape && (talk != null || nav != 0)) {
      talk != null ? _shut() : go(0);
      return KeyEventResult.handled;
    }
    if (box.hasFocus || talk != null || nav != 0) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.arrowRight) {
      turnTo(tab + 1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      turnTo(tab - 1);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      unawaited(open());
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ======================= 画面 =======================

  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context), size = m.size, top = m.padding.top + 12, foot = m.padding.bottom + 12;
    final at = talk ?? (nav == 0 ? Spot.home : Spot.page), atHome = at == Spot.home;
    // 分页 48 高，底栏 64，小提示 38，中间都留一点
    Lamp.me.place(LampFit.of(size, top + 48 + 12, size.height - foot - 64 - 10 - 38 - 10), m.padding.top);
    return PopScope(
      canPop: atHome,
      onPopInvokedWithResult: (done, _) {
        if (!done) talk != null ? _shut() : go(0);
      },
      child: Focus(
        focusNode: keys,
        autofocus: true,
        onKeyEvent: _key,
        child: LampSpot(
          at,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _down(d.localPosition),
            onTapUp: (d) => _up(d.localPosition),
            onTapCancel: () {
              Lamp.me.release();
              _held = -1;
            },
            onHorizontalDragStart: !atHome ? null : (_) => _drag = 0,
            onHorizontalDragUpdate: !atHome
                ? null
                : (d) {
                    _drag += d.delta.dx;
                    Lamp.me.drag = (_drag * 0.006).clamp(-0.5, 0.5);
                    Lamp.me.kick(0.02);
                  },
            onHorizontalDragEnd: !atHome
                ? null
                : (d) {
                    Lamp.me.drag = 0;
                    final v = d.primaryVelocity ?? 0;
                    if (_drag.abs() > 56 || v.abs() > 500) turnTo(tab + ((_drag.abs() > 56 ? _drag : v) < 0 ? 1 : -1));
                  },
            child: Stack(fit: StackFit.expand, children: [
              if (nav == 0) ...[_padTexts(), _ballText()],
              _tabPage(),
              _bar(orbTabs, tab, turnTo, atHome, top: top, size: size),
              _bar(orbNav, nav, go, talk == null, bottom: foot, size: size, icons: _navIcons),
              _hint(size, foot, atHome),
              if (atHome) _notice(size, foot),
              ..._talking(size, m),
            ]),
          ),
        ),
      ),
    );
  }

  /// 板上的字跟着板一起歪、一起陷、一起从身边擦过去
  Widget _padTexts() => AnimatedBuilder(
        animation: Lamp.me.frame,
        builder: (context, _) {
          final l = Lamp.me, f = l.fit, o = l.board;
          if (o <= 0.01) return const SizedBox.expand();
          return Stack(children: [
            for (var i = 0; i < 4; i++)
              () {
                final p = l.pads[i], r = f.rect(p), right = p.sx > 0;
                final edge = (f.wide ? 24.0 : 20.0) * f.z.clamp(0.8, 1.4), t = pads[i];
                return Positioned.fromRect(
                  rect: r,
                  child: Transform(
                    transform: p.at,
                    origin: f.c - r.topLeft,
                    child: Opacity(
                      opacity: o,
                      child: Semantics(
                        button: true,
                        label: '${t.title}，${t.sub.replaceAll('\n', '，')}',
                        onTap: t.act,
                        excludeSemantics: true,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: edge, vertical: edge * 0.92),
                          child: Align(
                            alignment: Alignment(right ? 1 : -1, p.sy < 0 ? -1 : 1),
                            child: AnimatedOpacity(
                              opacity: swapping.contains(i) ? 0 : 1,
                              duration: const Duration(milliseconds: 150),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: r.width * (f.wide ? 0.5 : 1)),
                                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.title3.copyWith(color: const Color(0xFFF4F5F6), fontSize: 20, fontWeight: FontWeight.w500, height: 1.25, shadows: _etched)),
                                  const SizedBox(height: 4),
                                  Text(t.sub, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: right ? TextAlign.right : TextAlign.left, style: Tx.footnote.copyWith(color: const Color(0xFFC9CDD0), fontSize: 13.5, height: 1.45, shadows: _etched)),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }(),
          ]);
        },
      );

  static const _etched = [Shadow(color: Color(0x99000000), offset: Offset(0, 1), blurRadius: 1)];

  Widget _ballText() => AnimatedBuilder(
        animation: Lamp.me.frame,
        builder: (context, _) {
          final l = Lamp.me, o = (0.8 - l.through * 5).clamp(0.0, 1.0), r = l.radius;
          if (o <= 0) return const SizedBox.expand();
          return Stack(children: [
            Positioned(
              left: l.ball.dx - r,
              top: l.ball.dy - r,
              width: r * 2,
              height: r * 2,
              child: Semantics(
                button: true,
                label: '跟 AI 说话',
                onTap: open,
                excludeSemantics: true,
                child: Opacity(opacity: o, child: Center(child: Text('AI', style: Tx.title2.copyWith(color: const Color(0xFF2A2D31), fontWeight: FontWeight.w500, letterSpacing: 3)))),
              ),
            ),
          ]);
        },
      );

  /// 计划、记录、自己
  Widget _tabPage() => IgnorePointer(
        ignoring: nav == 0 || talk != null,
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: SceneView.still ? 0 : 560),
          reverseDuration: Duration(milliseconds: SceneView.still ? 0 : 200),
          switchInCurve: const Interval(0.35, 1, curve: Curves.easeOut),
          layoutBuilder: (c, p) => Stack(fit: StackFit.expand, children: [...p, ?c]),
          child: talk != null || nav == 0
              ? const SizedBox.expand()
              : KeyedSubtree(
                  key: ValueKey(nav),
                  child: switch (nav) { 1 => PlanTab(store: s, onTalk: open), 2 => RecordPage(store: s, root: true), _ => MinePage(store: s, root: true) },
                ),
        ),
      );

  /// 上面的分页和下面的底栏：一整条暗的钛，选中的那格是一块拉丝银滑过去
  Widget _bar(List<String> names, int now, void Function(int) tap, bool on, {double? top, double? bottom, required Size size, List<IconData>? icons}) {
    final nav = icons != null, h = nav ? 64.0 : 48.0, w = math.min(size.width - 28, nav ? 440.0 : 560.0), cell = (w - 10) / names.length;
    return Positioned(
      top: top,
      bottom: bottom,
      left: (size.width - w) / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        ignoring: !on,
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: Duration(milliseconds: SceneView.still ? 0 : 420),
          child: Metal(
            stuff: Stuff.dark,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Stack(children: [
                AnimatedPositioned(
                  duration: Duration(milliseconds: SceneView.still ? 0 : 480),
                  curve: const Cubic(0.25, 1.15, 0.35, 1),
                  left: cell * now,
                  width: cell,
                  top: 0,
                  bottom: 0,
                  child: const Metal(child: SizedBox.expand()),
                ),
                Row(children: [
                  for (var i = 0; i < names.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == now,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => tap(i),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              if (icons != null) ...[Icon(icons[i], size: 21, color: i == now ? kOnAccent : const Color(0xFFC6CACD)), const SizedBox(height: 3)],
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(names[i],
                                    maxLines: 1,
                                    style: Tx.footnote.copyWith(fontSize: nav ? 11.5 : 14.5, height: 1.2, color: i == now ? kOnAccent : const Color(0xFFC6CACD), fontWeight: i == now ? FontWeight.w600 : FontWeight.w500)),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// 小提示：平常是「看看演示」，做完一件事告诉你记上了
  Widget _hint(Size size, double foot, bool atHome) {
    final t = Bw.of(context), talkNow = said.isNotEmpty, on = atHome && (talkNow || !hintOff);
    return Positioned(
      left: 20,
      right: 20,
      bottom: foot + 64 + 10,
      height: 38,
      child: IgnorePointer(
        ignoring: !on,
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: Duration(milliseconds: SceneView.still ? 0 : 320),
          child: Center(
            child: Metal(
              stuff: Stuff.dark,
              child: _Grow(
                child: talkNow
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const SizedBox(height: 38),
                          Text(said, style: Tx.footnote.copyWith(color: t.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                          if (saidMore.isNotEmpty) Flexible(child: Padding(padding: const EdgeInsets.only(left: 8), child: Text(saidMore, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.footnote.copyWith(color: t.ink2, fontSize: 14)))),
                        ]),
                      )
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        Press(
                          onTap: play,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 9),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const SizedBox(height: 38),
                              const Metal(child: SizedBox(width: 22, height: 22, child: Icon(Icons.play_arrow_rounded, size: 16, color: kOnAccent))),
                              const SizedBox(width: 8),
                              Text('看看演示', style: Tx.footnote.copyWith(color: t.ink, fontSize: 14, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Text('光球怎么用', style: Tx.footnote.copyWith(color: t.ink2, fontSize: 14)),
                            ]),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: '关掉提示',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () async {
                              setState(() => hintOff = true);
                              await (await SharedPreferences.getInstance()).setBool('hintOff', true);
                            },
                            child: SizedBox(width: 40, height: 38, child: Icon(CupertinoIcons.xmark, size: 13, color: t.ink2)),
                          ),
                        ),
                      ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 有话要跟你说的时候：一张卡片盖在下面，看过就收走
  Widget _notice(Size size, double foot) {
    final n = '${data['notice'] ?? ''}', low = !moodSeen && lowMood(s.reviews, DateTime.now());
    if (n.isEmpty && !low) return const SizedBox.shrink();
    return Positioned(
      left: 0,
      right: 0,
      bottom: foot + 64 + 10,
      child: Center(
        child: SizedBox(
          width: math.min(size.width - 36, 520),
          child: Glass(
            padding: const EdgeInsets.fromLTRB(20, 16, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(n.isNotEmpty ? n : '这两周你写下的心情都不太好。找朋友、老师，或者学校的心理中心聊聊，会比一个软件有用。', style: Tx.callout.copyWith(color: Bw.of(context).ink)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: GlassButton('知道了', expand: false, height: 40, onPressed: () async {
                  if (n.isEmpty) return setState(() => moodSeen = true);
                  await Guard.roadsDo({'op': 'seen'});
                  await refresh();
                }),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------------- 说话的时候 ----------------

  List<Widget> _talking(Size size, MediaQueryData m) {
    final t = Bw.of(context), on = talk != null, answer = talk == Spot.answer, h = size.height, top = m.padding.top, keyboard = m.viewInsets.bottom;
    final still = SceneView.still, slow = Duration(milliseconds: still ? 0 : 420), side = math.max(16.0, (size.width - 560) / 2);
    // 输入那一条：听的时候在灯球下面，回答的时候在最底下；键盘出来就让开
    final low = h - 56 - m.padding.bottom - 22, up = h * 0.225 + top * 0.5 + math.min(size.width * 0.33, h * 0.165) + 92;
    final y = math.min(answer ? low : up, keyboard > 0 ? h - keyboard - 56 - 10 : low);
    final l = Lamp.me, r = l.restRadius * 1.6;
    final head = talk == Spot.think ? '在想' : (hearing ? '在听' : '说说看'), sub = talk == Spot.think ? '' : (demo ? '这是演示' : (hearing ? '说完点一下光球' : (able == 'none' ? '写一句就行' : '点话筒说，或者打字')));
    return [
      // 印在灯球上的字
      if (on && !answer)
        Positioned(
          left: l.rest.dx - r / 2,
          top: l.rest.dy - 60,
          width: r,
          height: 120,
          child: IgnorePointer(
            child: _Late(
              key: ValueKey(talk),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(head, style: Tx.title2.copyWith(color: const Color(0xFF202327), fontSize: 23, fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(sub, textAlign: TextAlign.center, style: Tx.callout.copyWith(color: const Color(0xFF4A4F55), fontSize: 14.5))),
              ]),
            ),
          ),
        ),
      if (answer && turn != null)
        Positioned(
          left: side + 8,
          right: side + 8,
          top: top + h * 0.095 + math.min(size.width * 0.125, h * 0.06) + 30,
          bottom: h - y + 10,
          child: _Late(
            key: ValueKey(round + (demo ? 1000 : 0)),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ask, style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene)),
                const SizedBox(height: 14),
                Text(turn!.say, style: Tx.title3.copyWith(color: t.ink, fontSize: 21, height: 1.55, fontWeight: FontWeight.w600, shadows: kOnScene)),
                if (turn!.card != null) Padding(padding: const EdgeInsets.only(top: 18), child: _card(turn!.card!)),
                if (turn!.trouble.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text('AI 没连上：${turn!.trouble}。先用固定的话回你。', style: Tx.footnote.copyWith(color: t.ink2))),
                if (turn!.trouble.isEmpty && !demo && !s.llm.ready && !s.llm.local) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text('在「自己」里填好云端 AI，它能听懂更多。', style: Tx.footnote.copyWith(color: t.ink2))),
              ]),
            ),
          ),
        ),
      AnimatedPositioned(
        duration: Duration(milliseconds: still ? 0 : 620),
        curve: const Cubic(0.2, 0.85, 0.25, 1),
        left: side,
        right: side,
        top: on ? y : h * 0.62,
        height: 56,
        child: IgnorePointer(
          ignoring: !on || talk == Spot.think || demo,
          child: AnimatedOpacity(
            opacity: on && talk != Spot.think ? 1 : 0,
            duration: slow,
            child: Metal(
              stuff: Stuff.dark,
              child: Padding(
                padding: const EdgeInsets.only(left: 22, right: 6),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: words,
                      focusNode: box,
                      enabled: on,
                      textInputAction: TextInputAction.send,
                      onChanged: (_) => Lamp.me.speak(0.45),
                      onSubmitted: (_) => _send(),
                      cursorColor: t.ink,
                      style: Tx.body.copyWith(color: t.ink, height: 1.3),
                      decoration: bareField(answer ? '接着说' : '想到什么就写什么', color: t.ink3),
                    ),
                  ),
                  if (able != 'none')
                    IconButton(
                      tooltip: hearing ? '说完了' : '说话',
                      icon: Icon(hearing ? CupertinoIcons.stop_fill : CupertinoIcons.mic, size: 21, color: t.ink),
                      onPressed: () {
                        if (hearing) return unawaited(Voice.stop());
                        _mode(Spot.listen);
                        unawaited(_hear());
                      },
                    ),
                  const SizedBox(width: 4),
                  Tooltip(message: '发出去', child: Press(onTap: _send, child: const Metal(child: SizedBox(width: 44, height: 44, child: Icon(CupertinoIcons.arrow_up, size: 20, color: kOnAccent))))),
                ]),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 14,
        top: top + 12,
        child: IgnorePointer(
          ignoring: !on,
          child: AnimatedOpacity(opacity: on ? 1 : 0, duration: slow, child: RoundGlass(CupertinoIcons.back, tip: '返回', onTap: _shut)),
        ),
      ),
    ];
  }

  Widget _card(TalkCard c) {
    final t = Bw.of(context);
    String day(String d) => planDays.contains(d) || d == '每天' ? d : dayWord(parseYmd(d), DateTime.now());
    final (small, title, more, yes) = switch (c.kind) {
      CardKind.plan => ('放进计划', c.title, '${c.cue.isEmpty ? '' : '${c.cue}就做，'}${day(c.day)} ${c.at}，${c.min} 分钟', '放进去'),
      CardKind.trim => ('改短一点', c.title, '以后每次 ${c.min} 分钟', '就这样'),
      CardKind.goal => ('一个大目标', c.title, '拆成每天能做完的小事', '去拆开'),
      CardKind.habit => ('${roadNames[c.road] ?? ''}的时候', c.title, '以后拦下来，先走这条', '换成它'),
      CardKind.review => ('今天', '回头看看', '写两句就行', '去写'),
      CardKind.record => ('这周的账', '一天里什么时候伸手', '', '去看看'),
      CardKind.log => ('做完了', c.title, '', '记上'),
      CardKind.start => ('现在开始', c.title, '${c.min} 分钟', '开始'),
      CardKind.focus => ('专注', c.title.isEmpty ? '只做这一件' : c.title, '${c.min} 分钟', '开始'),
      CardKind.rain => ('休息', '听雨声', '${c.min} 分钟', '去听'),
      CardKind.read => ('投入一会儿', '读 1 页', page.title, '去读'),
      CardKind.write => ('开个头', '只写 2 分钟', '写差一点也行', '去写'),
      CardKind.calm => ('安心刷', '${day(c.day)} ${c.at}', '${c.min} 分钟，到时候它不出来', '定下来'),
      CardKind.why => ('那一次', '拦错了可以改', '', '去看看'),
      CardKind.call => ('有人听你说', '12356', '全国心理援助热线', '打过去'),
    };
    return Glass(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(small, style: Tx.callout.copyWith(color: t.ink2)),
        const SizedBox(height: 4),
        Text(title, style: Tx.title3.copyWith(color: t.ink, fontSize: 20)),
        if (more.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(more, style: Tx.callout.copyWith(color: t.ink2))),
        const SizedBox(height: 16),
        Row(spacing: 10, children: [
          Expanded(flex: 4, child: GlassButton('先不用', height: 54, onPressed: _shut)),
          Expanded(flex: 5, child: PrimaryButton(demo ? '知道了' : yes, onPressed: () => _take(c))),
        ]),
      ]),
    );
  }
}

/// 字晚一点出来：先等灯球走到
class _Late extends StatelessWidget {
  final Widget child;
  const _Late({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: SceneView.still ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 620),
        curve: const Interval(0.45, 1, curve: Curves.easeOut),
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: c)),
        child: child,
      );
}

/// 里面的字换了，外面慢慢变宽。画面不动的时候直接换
class _Grow extends StatelessWidget {
  final Widget child;
  const _Grow({required this.child});
  @override
  Widget build(BuildContext context) => SceneView.still ? child : AnimatedSize(duration: const Duration(milliseconds: 260), curve: M.curve, child: child);
}
