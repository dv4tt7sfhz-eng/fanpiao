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
import '../core/models.dart';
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
import 'save_brain.dart';
import 'tabs.dart';
import 'urge.dart';

const orbTabs = ['光球', '专注', '拦截', '听雨', '读书', '留白'];
const orbNav = ['主页', '计划', '记录', '自己'];
const _navIcons = [CupertinoIcons.house, CupertinoIcons.calendar, CupertinoIcons.chart_bar, CupertinoIcons.person];

/// 一块板上的字和按了去哪。run 是走到哪了（0 到 1），-1 就不画那根线
class PadSay {
  final String title, sub;
  final double run;
  final VoidCallback act;
  const PadSay(this.title, this.sub, this.act, {this.run = -1});
}

class OrbPage extends StatefulWidget {
  final AppStore store;
  const OrbPage({super.key, required this.store});
  @override
  State<OrbPage> createState() => OrbPageState();
}

class OrbPageState extends State<OrbPage> with WidgetsBindingObserver {
  Map<String, dynamic> data = {};
  bool loaded = false, guardOff = false, hintOff = false, moodSeen = false, sheet = false;
  int tab = 0, nav = 0;

  /// 板翻到一半以前，上面还是旧的字
  late List<PadSay> pads = _sets(0), was = [...pads];
  String sound = 'rain', said = '', saidMore = '';
  ({String title, String text}) page = (title: '', text: '');
  Timer? clock, saying, waiting, opening;
  final keys = FocusNode();

  // 跟灯球说话
  Spot? talk;
  bool hearing = false, demo = false;

  /// 点了「说完了」、还在等最后几个字；想得有点久了；卡片按过了
  bool ending = false, late = false, taking = false;
  String able = 'none', ask = '';
  TalkTurn? turn;
  final before = <({bool me, String text})>[];
  final words = TextEditingController();
  final box = FocusNode(), line = ScrollController();
  int round = 0;

  AppStore get s => widget.store;

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
    unawaited(ReadSize.load());
    ReadSize.big.addListener(_fill);
    s.addListener(_fill);
    WidgetsBinding.instance.addObserver(this);
    _clock();
    unawaited(Voice.able().then((v) => mounted ? setState(() => able = v) : null));
    unawaited(SharedPreferences.getInstance().then((p) => mounted ? setState(() => hintOff = p.getBool('hintOff') == true) : null));
    box.addListener(() {
      if (box.hasFocus && talk == Spot.answer) _mode(Spot.listen);
      if (box.hasFocus && hearing) _hush();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final t in [clock, saying, waiting, opening]) {
      t?.cancel();
    }
    ReadSize.big.removeListener(_fill);
    s.removeListener(_fill);
    unawaited(Voice.cancel());
    words.dispose();
    line.dispose();
    box.dispose();
    keys.dispose();
    super.dispose();
  }

  /// 有东西在倒数就一秒走一下，平常 20 秒看一次
  void _clock() {
    var n = 0;
    clock?.cancel();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now(), c = _calm;
      if (c != null && !now.isBefore(c.b)) {
        data['calm'] = null; // 到点了：先收掉，再问一次原生
        unawaited(refresh());
      } else if (++n % 20 == 0 || nav == 0 && talk == null && tab < 2 && (s.session != null || c != null && !now.isBefore(c.a))) {
        _fill();
      }
    });
  }

  /// 切到后台、来电话：话筒马上放掉，听到的字留在框里
  @override
  void didChangeAppLifecycleState(AppLifecycleState a) {
    if (a == AppLifecycleState.resumed) {
      _clock();
      _fill();
    } else if (a == AppLifecycleState.hidden || a == AppLifecycleState.paused) {
      clock?.cancel();
      if (hearing) _hush();
    }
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
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // 连点两下只开一页
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => p));
    if (mounted) await refresh();
  }

  bool _starting = false;
  Future<void> _focus(int min, {String title = '', String task = ''}) async {
    if (_starting) return;
    _starting = true;
    try {
      if (s.session == null && !await startFocus(context, s, minutes: min, title: title, taskId: task)) return;
    } finally {
      _starting = false;
    }
    if (mounted) await _go(sessionPage(s));
  }

  /// 今天拦下几次
  int get _caught {
    final t = todayStr();
    return [for (final r in asMaps(data['roads'])) ...asMaps(r['hits'])].where((h) => const {'new', 'left', 'old'}.contains(h['r']) && ymd(DateTime.fromMillisecondsSinceEpoch(asInt(h['t']))) == t).length;
  }

  PadSay get _guard {
    final off = guardOff, sub = off ? '没打开\n点这里去开' : '开着\n今天拦下 $_caught 次';
    return PadSay('守护', sub, () => off ? unawaited(Guard.open('accessibility')) : unawaited(_go(WatchPage(store: s))));
  }

  PadSay _road(String id) {
    final r = roadOf(data, id) ?? const {}, w = asMap(r['week']), n = asInt(w['self']) + asInt(w['new']), d = '${r['do'] ?? ''}';
    final more = r['swap'] == true ? '可以换一个' : (r.isNotEmpty && asInt(r['stage']) == 0 && r['paused'] != true ? '只看不拦' : '这周走了 $n 次');
    return PadSay(roadNames[id]!, '${d.isEmpty ? habitsOf(data, id).first['tiny'] : d}\n$more', () => unawaited(_go(RoadPage(store: s, road: id))));
  }

  static const _sounds = {'rain': '雨声', 'brown': '海浪', 'white': '白噪音'};

  /// 定好的安心刷：从几点到几点
  ({DateTime a, DateTime b})? get _calm {
    final c = data['calm'];
    return c is Map ? (a: DateTime.fromMillisecondsSinceEpoch(asInt(c['start'])), b: DateTime.fromMillisecondsSinceEpoch(asInt(c['end']))) : null;
  }

  static String _left(Duration d) {
    final n = (d.inMilliseconds / 1000).ceil(), h = n ~/ 3600;
    return '${h > 0 ? '$h:' : ''}${h > 0 ? pad2(n % 3600 ~/ 60) : n ~/ 60}:${pad2(n % 60)}';
  }

  static String _until(int min) => min >= 60 ? '还有 ${min ~/ 60} 小时' : '还有 $min 分钟';

  /// 下一件事：几点、还有多久。没写时间的、过了点的，现在就能做
  static String _when(String hm, DateTime now) {
    final x = [for (final v in hm.split(':')) int.tryParse(v)];
    if (x.length != 2 || x.contains(null)) return '现在就能做';
    final d = x[0]! * 60 + x[1]! - now.hour * 60 - now.minute;
    return '$hm，${d > 0 ? _until(d) : (d > -30 ? '到时间了' : '现在就能做')}';
  }

  /// 正在专注：板上直接看得到剩多久
  PadSay? _running(DateTime now) {
    final on = s.session, ms = now.millisecondsSinceEpoch;
    if (on == null) return null;
    void go() => unawaited(_go(sessionPage(s)));
    if (on.kind == 'save') return PadSay(ms >= on.end ? '好了' : '救大脑', ms >= on.end ? '挑一件慢的事' : '还剩 ${_left(Duration(milliseconds: on.end - ms))}', go, run: ms >= on.end ? 1 : (ms - on.start) / (on.end - on.start));
    if (ms >= on.end) return PadSay('时间到', '${on.title.isEmpty ? '' : '${on.title}\n'}点这里记下来', go, run: 1);
    final ph = on.cycle ? on.phase(ms) : null, left = ph?.leftMs ?? on.end - ms, all = ph == null ? on.end - on.start : (ph.resting ? on.rest : on.work) * 60000;
    return PadSay(on.kind == 'meet' ? '见面中' : (ph?.resting == true ? '休息中' : '专注中'), '还剩 ${_left(Duration(milliseconds: left))}${on.title.isEmpty ? '' : '\n${on.title}'}', go, run: all <= 0 ? 0 : 1 - left / all);
  }

  PadSay _calmPad(DateTime now) {
    final c = _calm;
    // 没定安心刷的时候，这一块是「救大脑」；定安心刷在「守护」里
    if (c == null || !now.isBefore(c.b)) return PadSay('救大脑', '停不下来就点它\n先断开 3 分钟', () => unawaited(openSave(context, s).then((_) => mounted ? refresh() : null)));
    if (now.isBefore(c.a)) {
      final m = c.a.difference(now).inMinutes + 1;
      return PadSay('安心刷', '${dayWord(c.a, now)} ${clockText(c.a)}${m < 24 * 60 ? '\n${_until(m)}' : ''}', openCalm);
    }
    return PadSay('安心刷', '还剩 ${_left(c.b.difference(now))}\n到 ${clockText(c.b)}', openCalm, run: now.difference(c.a).inSeconds / math.max(1, c.b.difference(c.a).inSeconds));
  }

  List<PadSay> _sets(int i) {
    final now = DateTime.now(), next = todoToday(s).firstOrNull, on = s.session, run = _running(now);
    // 正在救大脑：倒数就写在「救大脑」那一块上。那一块给了安心刷，才写到「专注」上
    final saving = run != null && on?.kind == 'save' && !(_calm != null && now.isBefore(_calm!.b));
    PadSay focus(int m, String sub) => PadSay('$m 分钟', sub, () => _focus(m));
    PadSay rain(int m, String sub) => PadSay(m == 0 ? '一直放' : '$m 分钟', sub, () => _go(RunPage(title: _sounds[sound]!, say: Guard.win ? '手离开键盘，闭上眼睛听。' : '闭上眼睛听，手机放着就好。', minutes: m, rain: true, sound: sound)));
    PadSay still(String t, String sub, Widget p) => PadSay(t, sub, () => _go(p));
    return switch (i) {
      0 => [
          next == null
              ? PadSay('今天', s.active == null ? '还空着\n说一句就排上' : '都做完了', () => s.active == null ? open() : go(1))
              : PadSay('今天', '${_when(next.time, now)}\n${next.title}', () => _focus(next.min, title: next.title, task: next.id)),
          run == null || saving ? PadSay('专注', '25 分钟', () => _focus(25)) : run,
          _guard,
          saving ? run : _calmPad(now),
        ],
      1 => [
          // 已经在专注了：三块说的是这一次
          if (run != null && on != null) ...[
            run,
            PadSay('这一件', on.title.isEmpty ? '只做这一件' : on.title, run.act),
            PadSay('到点', '${clockText(DateTime.fromMillisecondsSinceEpoch(on.end))} 结束', run.act),
          ] else ...[
            focus(15, '先热热身'),
            focus(25, '平常用这个'),
            focus(45, '一整块时间'),
          ],
          still('见面', '手机放下\n看着对面的人', MeetPage(store: s)),
        ],
      2 => [for (final id in roadIds) _road(id), _guard],
      3 => [rain(1, '听完就停'), rain(5, '慢慢听'), rain(0, '想停再停'), Guard.ios ? still('闭眼', '1 分钟', RunPage.of('eyes')) : PadSay('声音', _sounds[sound]!, () => setState(() {
            sound = _sounds.keys.elementAt((_sounds.keys.toList().indexOf(sound) + 1) % _sounds.length);
            pads = _sets(tab);
          }))],
      4 => [
          still('读 1 页', page.title.isEmpty ? '读完就停' : page.title, const ReadPage()),
          PadSay('换一篇', '下一篇', () async {
            await Guard.roadsDo({'op': 'turn'});
            await refresh();
          }),
          PadSay('字', ReadSize.big.value ? '大' : '平常', () => unawaited(ReadSize.flip())),
          PadSay('我的书', '${data['book'] ?? ''}'.isEmpty ? '放进自己的 txt' : '${data['book']}', _book),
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

  /// 换分页：灯球不动，四块板挨个翻过去，翻过去就是新的字。way 是往哪边翻（两头接起来的时候要说一声）
  void turnTo(int i, [int? way]) {
    i = (i + orbTabs.length) % orbTabs.length;
    if (i == tab) return;
    final d = way ?? (i > tab ? 1 : -1), l = Lamp.me;
    HapticFeedback.selectionClick();
    was = [for (var k = 0; k < 4; k++) _shown(k)];
    SceneView.still ? l.turn(d) : l.flip(d);
    setState(() {
      tab = i;
      pads = _sets(i);
    });
  }

  /// 现在看得见的那块字
  PadSay _shown(int k) => Lamp.me.pads[k].before ? was[k] : pads[k];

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
      pads = _sets(0);
      was = [...pads];
    });
  }

  Future<void> openCalm() async {
    if (sheet) return;
    sheet = true;
    try {
      _calm != null ? await _go(WatchPage(store: s)) : await showCalm(context);
    } finally {
      sheet = false;
    }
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
    if (talk == Spot.think || opening?.isActive == true) return;
    HapticFeedback.lightImpact();
    Lamp.me
      ..kick(1)
      ..ripple(0.5);
    // 看演示看到一半点了灯球：演示收掉，真的开始说（演示里的字不能发出去）
    if (demo) {
      round++;
      demo = false;
      turn = null;
      words.clear();
    }
    if (talk == null) {
      before.clear();
      turn = null;
      words.clear();
      // 连点两下还是开始听，不算「说完了」
      opening = Timer(const Duration(milliseconds: 350), () {});
    }
    if (hearing) {
      setState(() => ending = true);
      return Voice.stop();
    }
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

  /// 不听了，听到的字留着：开始打字、切到别的软件
  void _hush() {
    unawaited(Voice.cancel());
    setState(() => hearing = ending = false);
  }

  /// 听到的字放进框里，光标跟到最后：说得长了，看得见的是刚说的这几个字
  void _put(String t) {
    words.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && line.hasClients) line.jumpTo(line.position.maxScrollExtent);
    });
  }

  Future<void> _hear() async {
    if (hearing) return;
    keys.requestFocus(); // 键盘收起来，灯球露出来
    setState(() {
      hearing = true;
      ending = false;
    });
    final p = await SharedPreferences.getInstance(), kept = words.text.trim();
    if (!mounted || talk != Spot.listen || !hearing) return;
    void onText(String t) {
      if (!mounted || talk != Spot.listen) return;
      _put(kept + t);
      Lamp.me.speak(0.7);
    }

    void onEnd(String t) {
      if (!mounted) return;
      setState(() => hearing = ending = false);
      if (talk != Spot.listen) return;
      if (t.trim().isNotEmpty) _put(kept + t);
      if (words.text.trim().isNotEmpty) return unawaited(_send());
      if (able == 'device') unawaited(_again());
    }

    Future<String> start(bool online) => Voice.start(online: online, onText: onText, onLevel: (v) => Lamp.me.speak(v), onEnd: onEnd);
    var r = await start(p.getBool('voiceOnline') == true);
    if (r == 'online' && mounted) {
      setState(() => hearing = false);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => MetalDialog(
          title: const Text('要联网才听得懂'),
          content: const Text('这台手机自己认不了中文，要把你说话的声音传给系统的识别服务。本我不留录音。'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('我打字')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('可以'))],
        ),
      );
      if (!mounted || talk != Spot.listen) return;
      if (ok != true) return _type();
      await p.setBool('voiceOnline', true);
      if (!mounted || talk != Spot.listen) return;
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

  /// 什么都没听到：可能是手机自带的认不了中文（原生刚记下来）。是的话接着走要联网的那条，不用再点一次
  Future<void> _again() async {
    final v = await Voice.able();
    if (!mounted || v == able) return;
    setState(() => able = v);
    if (v == 'online' && talk == Spot.listen && !hearing) await _hear();
  }

  Future<void> _send() async {
    final q = words.text.trim();
    if (q.isEmpty || talk == Spot.think) return;
    if (hearing) unawaited(Voice.cancel());
    keys.requestFocus();
    words.clear();
    final me = ++round, t0 = DateTime.now();
    Lamp.me.kick(0.5);
    waiting?.cancel();
    waiting = Timer(const Duration(seconds: 7), () => mounted && me == round ? setState(() => late = true) : null);
    setState(() {
      hearing = ending = late = false;
      ask = q;
      turn = null;
      talk = Spot.think;
    });
    TalkTurn r;
    try {
      r = await Talk.ask(s, data, [...before], q);
    } catch (e) {
      r = TalkTurn('刚才没接上，再说一次。', trouble: '$e'); // 不能一直停在「在想」
    }
    // 至少想一小会儿：灯球要来得及走到那里
    final left = 900 - DateTime.now().difference(t0).inMilliseconds;
    if (left > 0 && !SceneView.still) await Future<void>.delayed(Duration(milliseconds: left));
    if (!mounted || me != round || talk != Spot.think) return;
    waiting?.cancel();
    before
      ..add((me: true, text: q))
      ..add((me: false, text: r.say));
    HapticFeedback.lightImpact();
    Lamp.me.bloom();
    setState(() {
      turn = r;
      talk = Spot.answer;
      taking = false;
    });
  }

  void _shut() {
    round++;
    waiting?.cancel();
    opening?.cancel();
    unawaited(Voice.cancel());
    keys.requestFocus();
    setState(() {
      talk = null;
      hearing = ending = late = demo = false;
    });
    _fill();
  }

  /// 按了卡片上的按钮
  Future<void> _take(TalkCard c) async {
    if (demo) return _shut();
    if (taking) return; // 连点两下，计划里只放一件
    taking = true;
    try {
      await _doCard(c);
    } finally {
      taking = false;
    }
  }

  Future<void> _doCard(TalkCard c) async {
    Lamp.me.kick(0.9);
    switch (c.kind) {
      case CardKind.plan:
        await addSmall(s, title: c.title, at: c.at, min: c.min, day: c.day, cue: c.cue);
        if (!mounted) return;
        _shut();
        _say('放进去了', c.title);
      case CardKind.trim:
        for (final k in sameName(s, c.title)) {
          k.min = c.min;
        }
        // 每天固定的那件也改，不然三天以后又变回去
        for (final x in s.active?.daily ?? const <Daily>[]) {
          if (x.title == c.title) x.min = c.min;
        }
        await s.save();
        if (!mounted) return;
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
        if (!mounted) return;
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
      case CardKind.save:
        _shut();
        await openSave(context, s);
        if (mounted) await refresh();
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
    final me = ++round;
    Future<bool> wait(int ms) async {
      await Future<void>.delayed(Duration(milliseconds: ms));
      return mounted && demo && talk != null && me == round;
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
      _put(q.substring(0, i));
      Lamp.me.speak(0.45 + 0.4 * math.sin(i * 0.9).abs());
      if (!await wait(70)) return;
    }
    if (!await wait(500)) return;
    words.clear();
    setState(() {
      ask = q;
      talk = Spot.think;
    });
    if (!await wait(1500)) return;
    Lamp.me.bloom();
    setState(() {
      turn = const TalkTurn('先从小的开始，一天 10 个。放在晚上 7 点半，可以吗？', card: TalkCard(CardKind.plan, title: '背 10 个单词', at: '19:30', day: '每天', min: 10));
      talk = Spot.answer;
    });
  }

  // ======================= 手指、键盘 =======================

  double _drag = 0;
  int _held = -1;
  int? _finger;

  bool _onBall(Offset o) => (nav == 0 || talk != null) && (o - Lamp.me.ball).distance < Lamp.me.radius * 1.04;

  /// 手指一碰到就陷下去，不等系统认出是点还是滑
  void _down(PointerDownEvent e) {
    if (_finger != null) return;
    _finger = e.pointer;
    _held = -1;
    final o = e.localPosition, l = Lamp.me, f = l.fit;
    if (_onBall(o)) return l.pressBall();
    if (nav != 0 || talk != null) return;
    _held = f.pad(o);
    if (_held < 0) return;
    final r = f.rect(l.pads[_held]);
    l.press(_held, Offset((o.dx - r.left) / r.width - 0.5, (o.dy - r.top) / r.height - 0.5));
  }

  /// 滑出这块板：马上弹回来
  void _slide(PointerMoveEvent e) {
    if (e.pointer == _finger && (_held >= 0 ? Lamp.me.fit.pad(e.localPosition) != _held : !_onBall(e.localPosition))) Lamp.me.release();
  }

  void _lift(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    Lamp.me.release();
  }

  void _tap(Offset o) {
    if (_onBall(o)) {
      unawaited(open());
    } else if (nav == 0 && talk == null && _held >= 0 && Lamp.me.fit.pad(o) == _held) {
      _hit(_held);
    } else if (talk != null && box.hasFocus) {
      keys.requestFocus();
    }
    _held = -1;
  }

  /// 按了哪块就去哪（手指、键盘、读屏都走这里）
  void _hit(int i) {
    HapticFeedback.lightImpact();
    Lamp.me
      ..tap(i)
      ..kick(0.6);
    _shown(i).act();
  }

  void _dragged(double v) {
    Lamp.me.drag = 0;
    // 往回甩了一下就是不换了
    final far = _drag.abs() > 56, fast = v.abs() > 500;
    if ((far || fast) && !(far && fast && v.sign != _drag.sign)) turnTo(tab + ((far ? _drag : v) < 0 ? 1 : -1), (far ? _drag : v) < 0 ? 1 : -1);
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
      turnTo(tab + 1, 1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      turnTo(tab - 1, -1);
    } else if (keys.hasPrimaryFocus && (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space)) {
      // 没用 Tab 选过东西：回车就是点灯球
      unawaited(open());
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ======================= 画面 =======================

  @override
  Widget build(BuildContext context) {
    // 用 viewPadding：键盘出来时 padding 的下边会变成 0，板和条会跟着跳
    final m = MediaQuery.of(context), size = m.size, up = LampFit.up(size), pad = m.viewPadding, top = pad.top + (up > 1 ? 18 : 12), foot = pad.bottom + (up > 1 ? 18 : 12);
    final at = talk ?? (nav == 0 ? Spot.home : Spot.page), atHome = at == Spot.home;
    // 分页 48 高，底栏 64，小提示 38（平板上都大一级），中间都留一点
    Lamp.me.place(LampFit.of(size, top + 48 * up + 12, size.height - foot - (64 + 38) * up - 20), pad.top, keys: talk == null ? 0 : m.viewInsets.bottom);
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
          child: Stack(fit: StackFit.expand, children: [
            Listener(
              onPointerDown: _down,
              onPointerMove: _slide,
              onPointerUp: _lift,
              onPointerCancel: _lift,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true, // 不然读屏会念到一整屏大的一个空按钮
                onTapUp: (d) => _tap(d.localPosition),
                onHorizontalDragStart: !atHome ? null : (_) => _drag = 0,
                onHorizontalDragUpdate: !atHome
                    ? null
                    : (d) {
                        _drag += d.delta.dx;
                        Lamp.me.drag = (_drag * 0.006).clamp(-0.5, 0.5);
                        Lamp.me.kick(0.02);
                      },
                onHorizontalDragEnd: !atHome ? null : (d) => _dragged(d.primaryVelocity ?? 0),
                child: Stack(fit: StackFit.expand, children: [if (nav == 0) _padTexts(), if (nav == 0 || talk != null) _ballText()]),
              ),
            ),
            _tabPage(),
            _bar(orbTabs, tab, turnTo, atHome, top: top, size: size, up: up),
            _bar(orbNav, nav, go, talk == null, bottom: foot, size: size, up: up, icons: _navIcons),
            _hint(foot, up, atHome),
            if (atHome) _notice(size, foot, up),
            ..._talking(size, m, up),
          ]),
        ),
      ),
    );
  }

  /// 板上的字跟着板一起歪、一起陷、一起翻、一起从身边擦过去
  Widget _padTexts() => AnimatedBuilder(
        animation: Lamp.me.frame,
        builder: (context, _) {
          final l = Lamp.me, f = l.fit, o = l.board;
          if (o <= 0.01) return const SizedBox.expand();
          return Stack(children: [
            for (var i = 0; i < 4; i++)
              () {
                final p = l.pads[i], r = f.rect(p), right = p.sx > 0, k = f.say;
                final edge = (f.wide ? 24.0 : 20.0) * math.max(f.z.clamp(0.8, 1.4), k * 0.94), t = _shown(i);
                return Positioned.fromRect(
                  key: ValueKey(i),
                  rect: r,
                  child: Transform(
                    transform: p.at,
                    origin: f.c - r.topLeft,
                    child: Opacity(
                      opacity: o,
                      child: KeyTap(
                        onTap: () => _hit(i),
                        onReach: (v) => l.focus(v ? i : -1),
                        child: Semantics(
                          button: true,
                          label: '${t.title}，${t.sub.replaceAll('\n', '，')}',
                          onTap: () => _hit(i),
                          excludeSemantics: true,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: edge, vertical: edge * 0.92),
                            child: Align(
                              alignment: Alignment(right ? 1 : -1, p.sy < 0 ? -1 : 1),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: r.width * (f.wide ? 0.5 : 1)),
                                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.title3.copyWith(color: const Color(0xFFF4F5F6), fontSize: 20 * k, fontWeight: FontWeight.w500, height: 1.25, shadows: _etched)),
                                  SizedBox(height: 4 * k),
                                  Text(t.sub,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: right ? TextAlign.right : TextAlign.left,
                                      style: Tx.footnote.copyWith(color: const Color(0xFFC9CDD0), fontSize: 13.5 * k, height: 1.45, shadows: _etched, fontFeatures: const [FontFeature.tabularFigures()])),
                                  if (t.run >= 0) Padding(padding: EdgeInsets.only(top: 6 * k), child: SizedBox(width: 118 * k, child: ThinLine(t.run))),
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

  /// 印在灯球上的字：跟着灯球走、跟着它一起喘气
  Widget _ballText() {
    final l = Lamp.me, on = talk != null, answer = talk == Spot.answer;
    final head = talk == Spot.think ? '在想' : (ending ? '听到了' : (hearing ? '在听' : '说说看'));
    final sub = talk == Spot.think ? (late ? '网有点慢，再等一下' : '') : (demo ? '这是演示' : (ending ? '' : (hearing ? '说完点一下光球' : (able == 'none' ? '写一句就行' : '点话筒说，或者打字'))));
    final big = l.at(talk ?? Spot.home).r, k = (big / 140).clamp(0.62, 1.55);
    return AnimatedBuilder(
      animation: l.frame,
      builder: (context, words) {
        final o = on ? 0.0 : (0.8 - l.through * 5).clamp(0.0, 1.0), r = l.radius;
        if (o <= 0 && (!on || answer)) return const SizedBox.expand();
        return Stack(children: [
          Positioned(
            left: l.ball.dx - r,
            top: l.ball.dy - r,
            width: r * 2,
            height: r * 2,
            child: on
                ? words!
                : Semantics(
                    button: true,
                    label: '跟 AI 说话',
                    onTap: open,
                    excludeSemantics: true,
                    child: Opacity(opacity: o, child: Center(child: Text('AI', style: Tx.title2.copyWith(color: const Color(0xFF2A2D31), fontSize: 22 * l.fit.say, fontWeight: FontWeight.w500, letterSpacing: 3 * l.fit.say)))),
                  ),
          ),
        ]);
      },
      child: !on || answer
          ? null
          : Semantics(
              button: talk == Spot.listen,
              liveRegion: true,
              label: sub.isEmpty ? head : '$head，$sub',
              onTap: talk == Spot.listen ? open : null,
              excludeSemantics: true,
              child: _Late(
                key: ValueKey(talk),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: big * 0.2),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(head, maxLines: 1, style: Tx.title2.copyWith(color: const Color(0xFF202327), fontSize: 23 * k, fontWeight: FontWeight.w600)),
                    // 键盘把灯球挤小了：只留大字
                    if (sub.isNotEmpty && big > 74) Padding(padding: EdgeInsets.only(top: 6 * k), child: Text(sub, textAlign: TextAlign.center, style: Tx.callout.copyWith(color: const Color(0xFF4A4F55), fontSize: 14.5 * k))),
                  ]),
                ),
              ),
            ),
    );
  }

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
  Widget _bar(List<String> names, int now, void Function(int) tap, bool on, {double? top, double? bottom, required Size size, required double up, List<IconData>? icons}) {
    final nav = icons != null, h = (nav ? 64.0 : 48.0) * up, w = math.min(size.width - 28, (nav ? 440.0 : 560.0) * up), cell = (w - 10) / names.length;
    return Positioned(
      top: top,
      bottom: bottom,
      left: (size.width - w) / 2,
      width: w,
      height: h,
      child: _Shown(
        on,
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
                        child: KeyTap(
                          onTap: () => tap(i),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => tap(i),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              if (icons != null) ...[Icon(icons[i], size: 21 * up, color: i == now ? kOnAccent : const Color(0xFFC6CACD)), SizedBox(height: 3 * up)],
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(names[i],
                                    maxLines: 1,
                                    style: Tx.footnote.copyWith(fontSize: (nav ? 11.5 : 14.5) * up, height: 1.2, color: i == now ? kOnAccent : const Color(0xFFC6CACD), fontWeight: i == now ? FontWeight.w600 : FontWeight.w500)),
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
  Widget _hint(double foot, double up, bool atHome) {
    final h = 38 * up, t = Bw.of(context), talkNow = said.isNotEmpty, on = atHome && (talkNow || !hintOff) && _news.isEmpty;
    return Positioned(
      left: 20,
      right: 20,
      bottom: foot + 64 * up + 10,
      height: h,
      child: _Shown(
        on,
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
                          SizedBox(height: h),
                          Text(said, style: Tx.footnote.copyWith(color: t.ink, fontSize: 14 * up, fontWeight: FontWeight.w600)),
                          if (saidMore.isNotEmpty) Flexible(child: Padding(padding: const EdgeInsets.only(left: 8), child: Text(saidMore, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.footnote.copyWith(color: t.ink2, fontSize: 14 * up)))),
                        ]),
                      )
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        Press(
                          onTap: play,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 9),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(height: h),
                              Metal(child: SizedBox(width: 22 * up, height: 22 * up, child: Icon(Icons.play_arrow_rounded, size: 16 * up, color: kOnAccent))),
                              const SizedBox(width: 8),
                              Text('看看演示', style: Tx.footnote.copyWith(color: t.ink, fontSize: 14 * up, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Text('光球怎么用', style: Tx.footnote.copyWith(color: t.ink2, fontSize: 14 * up)),
                            ]),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: '关掉提示',
                          child: KeyTap(
                            onTap: _noHint,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _noHint,
                              child: SizedBox(width: 40 * up, height: h, child: Icon(CupertinoIcons.xmark, size: 13 * up, color: t.ink2)),
                            ),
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

  Future<void> _noHint() async {
    setState(() => hintOff = true);
    await (await SharedPreferences.getInstance()).setBool('hintOff', true);
  }

  String get _news {
    final n = '${data['notice'] ?? ''}';
    if (n.isNotEmpty) return n;
    return !moodSeen && lowMood(s.reviews, DateTime.now()) ? '这两周你写下的心情都不太好。找朋友、老师，或者学校的心理中心聊聊，会比一个软件有用。' : '';
  }

  /// 有话要跟你说的时候：一张卡片盖在下面，看过就收走。宽的屏幕摊成一条，不压住下面两块板
  Widget _notice(Size size, double foot, double up) {
    final n = '${data['notice'] ?? ''}', text = _news, flat = size.width > 620;
    if (text.isEmpty) return const SizedBox.shrink();
    final say = Text(text, style: Tx.callout.copyWith(color: Bw.of(context).ink));
    final got = GlassButton('知道了', expand: false, height: flat ? 36 : 40, onPressed: () async {
      if (n.isEmpty) return setState(() => moodSeen = true);
      await Guard.roadsDo({'op': 'seen'});
      await refresh();
    });
    return Positioned(
      left: 0,
      right: 0,
      bottom: foot + 64 * up + (flat ? 6 : 10),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.min(size.width - 36, flat ? 760 : 520)),
          child: flat
              ? Metal(
                  stuff: Stuff.dark,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 5, 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: say), const SizedBox(width: 14), got]),
                  ),
                )
              : Glass(
                  padding: const EdgeInsets.fromLTRB(20, 16, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    say,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: got),
                  ]),
                ),
        ),
      ),
    );
  }

  // ---------------- 说话的时候 ----------------

  List<Widget> _talking(Size size, MediaQueryData m, double up) {
    final t = Bw.of(context), on = talk != null, answer = talk == Spot.answer, h = size.height, pad = m.viewPadding, keyboard = m.viewInsets.bottom, box56 = 56 * up;
    final still = SceneView.still, slow = Duration(milliseconds: still ? 0 : 420), side = math.max(16.0, (size.width - (h > size.width ? 600 : 560) * up) / 2), can = on && talk != Spot.think && !demo;
    // 输入那一条：听的时候在灯球下面，回答的时候在最底下；键盘出来就让开
    final a = Lamp.me.at(Spot.answer), b = Lamp.me.at(Spot.listen), low = h - box56 - pad.bottom - 22;
    final y = math.min(answer ? low : b.c.dy + b.r + 92, keyboard > 0 ? h - keyboard - box56 - 10 : low);
    return [
      if (answer && turn != null)
        Positioned(
          left: side + 8,
          right: side + 8,
          top: a.c.dy + a.r * (up > 1 && h > size.width ? 1.4 : 1) + 30, // 大屏上倒影亮，字往下让开它
          bottom: h - y + 10,
          child: _Late(
            key: ValueKey(round + (demo ? 1000 : 0)),
            // 平板上整块大一级：字、按钮、留白一起
            child: MediaQuery(
              data: m.copyWith(textScaler: up == 1 ? m.textScaler : TextScaler.linear(m.textScaler.scale(1) * up * (size.height > size.width ? 1.08 : 1))),
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ask, style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene)),
                  SizedBox(height: 14 * up),
                  Semantics(liveRegion: true, child: Text(turn!.say, style: Tx.title3.copyWith(color: t.ink, fontSize: 21, height: 1.55, fontWeight: FontWeight.w600, shadows: kOnScene))),
                  if (turn!.card != null) Padding(padding: EdgeInsets.only(top: 18 * up), child: _card(turn!.card!, up)),
                  if (turn!.trouble.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text('AI 没连上：${turn!.trouble}。先用固定的话回你。', style: Tx.footnote.copyWith(color: t.ink2))),
                  if (turn!.trouble.isEmpty && !demo && !s.llm.ready && !s.llm.local) Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text('在「自己」里填好云端 AI，它能听懂更多。', style: Tx.footnote.copyWith(color: t.ink2))),
                ]),
              ),
            ),
          ),
        ),
      AnimatedPositioned(
        duration: Duration(milliseconds: still ? 0 : 620),
        curve: const Cubic(0.2, 0.85, 0.25, 1),
        left: side,
        right: side,
        top: on ? y : h * 0.62,
        height: box56,
        child: _Shown(
          can,
          child: AnimatedOpacity(
            opacity: on && talk != Spot.think ? 1 : 0,
            duration: slow,
            child: Metal(
              stuff: Stuff.dark,
              child: Padding(
                padding: EdgeInsets.only(left: 22 * up, right: 6 * up),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: words,
                      focusNode: box,
                      scrollController: line,
                      enabled: on,
                      textInputAction: TextInputAction.send,
                      onChanged: (_) {
                        if (hearing) _hush(); // 说到一半打起字来：听的先停，不把打的字冲掉
                        Lamp.me.speak(0.45);
                      },
                      onSubmitted: (_) => _send(),
                      cursorColor: t.ink,
                      style: Tx.body.copyWith(color: t.ink, fontSize: 16 * up, height: 1.3),
                      decoration: bareField(answer ? '接着说' : '想到什么就写什么', color: t.ink3),
                    ),
                  ),
                  if (able != 'none')
                    IconButton(
                      tooltip: hearing ? '说完了' : '说话',
                      icon: Icon(hearing ? CupertinoIcons.stop_fill : CupertinoIcons.mic, size: 21 * up, color: t.ink),
                      onPressed: () {
                        if (hearing) return unawaited(open());
                        _mode(Spot.listen);
                        unawaited(_hear());
                      },
                    ),
                  SizedBox(width: 4 * up),
                  Tooltip(message: '发出去', child: Press(onTap: _send, child: Metal(child: SizedBox(width: 44 * up, height: 44 * up, child: Icon(CupertinoIcons.arrow_up, size: 20 * up, color: kOnAccent))))),
                ]),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 14,
        top: pad.top + 12,
        child: _Shown(on, child: AnimatedOpacity(opacity: on ? 1 : 0, duration: slow, child: RoundGlass(CupertinoIcons.back, tip: '返回', onTap: _shut))),
      ),
    ];
  }

  Widget _card(TalkCard c, double up) {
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
      CardKind.save => ('救大脑', '先断开 3 分钟', '什么都不用做', '断开'),
      CardKind.calm => ('安心刷', '${day(c.day)} ${c.at}', '${c.min} 分钟，到时候它不出来', '定下来'),
      CardKind.why => ('那一次', '拦错了可以改', '', '去看看'),
      CardKind.call => ('有人听你说', '12356', '全国心理援助热线', '打过去'),
    };
    return Glass(
      padding: EdgeInsets.fromLTRB(20 * up, 18 * up, 20 * up, 18 * up),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(small, style: Tx.callout.copyWith(color: t.ink2)),
        const SizedBox(height: 4),
        Text(title, style: Tx.title3.copyWith(color: t.ink, fontSize: 20)),
        if (more.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(more, style: Tx.callout.copyWith(color: t.ink2))),
        SizedBox(height: 16 * up),
        Row(spacing: 10, children: [
          Expanded(flex: 4, child: GlassButton('先不用', height: 54 * up, onPressed: _shut)),
          Expanded(flex: 5, child: PrimaryButton(demo ? '知道了' : yes, height: 54 * up, onPressed: () => _take(c))),
        ]),
      ]),
    );
  }
}

/// 看不见的时候：手指点不到，键盘也走不到
class _Shown extends StatelessWidget {
  final bool on;
  final Widget child;
  const _Shown(this.on, {required this.child});
  @override
  Widget build(BuildContext context) => IgnorePointer(ignoring: !on, child: ExcludeFocus(excluding: !on, child: child));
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
