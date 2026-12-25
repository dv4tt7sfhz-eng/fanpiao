// 「现在」页：一张图、一句话、三条路、安心刷、今天放轻、下一件事。
import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'lock_pages.dart';
import 'practice.dart';
import 'road_page.dart';
import 'roads.dart';

/// 现在算不算夜里（睡觉时间前两小时到起床）
bool isNight(Profile? p, DateTime now) {
  int hm(String s, int d) {
    final x = s.split(':');
    final h = int.tryParse(x.first), m = x.length > 1 ? int.tryParse(x[1]) : 0;
    return h == null || m == null ? d : h * 60 + m;
  }

  final from = (hm(p?.sleep ?? '23:00', 23 * 60) - 120 + 1440) % 1440, to = hm(p?.wake ?? '06:30', 390);
  final m = now.hour * 60 + now.minute;
  return from <= to ? m >= from && m < to : m >= from || m < to;
}

/// 连续两周心情很差：最近 14 天写了 7 次以上复盘，而且八成以上的心情在最低两档
bool lowMood(List<DayReview> all, DateTime now) {
  final from = ymd(DateTime(now.year, now.month, now.day - 13));
  final l = all.where((r) => r.date.compareTo(from) >= 0).toList();
  return l.length >= 7 && l.where((r) => r.mood <= 2).length >= l.length * 0.8;
}

/// 「今天」「明天」「周五」
String dayWord(DateTime d, DateTime now) {
  final n = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (n == 0) return '今天';
  if (n == 1) return '明天';
  if (n > 1 && n < 7) return weekdayCn(ymd(d));
  return '${d.month}月${d.day}日';
}

String _clock(DateTime d) => '${pad2(d.hour)}:${pad2(d.minute)}';

class NowPage extends StatefulWidget {
  final AppStore store;
  const NowPage({super.key, required this.store});
  @override
  State<NowPage> createState() => NowPageState();
}

class NowPageState extends State<NowPage> {
  Map<String, dynamic> data = {};
  bool loaded = false, guardOff = false, sheetOpen = false;
  Timer? clock;
  final scroll = ScrollController();
  late final deck = PageController(viewportFraction: 0.84);
  int at = 0;

  @override
  void initState() {
    super.initState();
    refresh();
    clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    scroll.dispose();
    deck.dispose();
    super.dispose();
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

  Future<String> _do(Map<String, dynamic> op) async {
    final r = await Guard.roadsDo(op);
    await refresh();
    if (r.isNotEmpty && mounted) toast(context, r);
    return r;
  }

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) => refresh());

  /// 三条路的卡片。原生还没给数据时用自带的
  List<Widget> _cards(List<Map> roads, {required bool wide}) {
    if (roads.isEmpty) return loaded ? [for (var i = 0; i < roadIds.length; i++) _fallback(roadIds[i], wide || at == i)] : const [];
    return [for (var i = 0; i < roads.length; i++) _road(roads[i], wide || at == i)];
  }

  /// 该走哪条路：夜里先放「累」，有事先放「躲事」
  void _lead(List<Map> roads, String line) {
    if (led || roads.isEmpty) return;
    led = true;
    final want = isNight(widget.store.profile, DateTime.now()) ? 'tired' : (line.startsWith('有事') ? 'avoid' : '');
    final i = roads.indexWhere((r) => r['id'] == want);
    if (i > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && deck.hasClients) deck.jumpToPage(i);
      });
    }
  }

  bool led = false;

  Widget _time(DateTime now, String line, double size) {
    final t = Bw.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_clock(now), style: Tx.number(size, color: t.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene))),
      const SizedBox(height: 10),
      Text(line, style: Tx.body.copyWith(color: t.ink, fontSize: 17, shadows: kOnScene)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final s = widget.store;
    final now = DateTime.now();
    final line = '${data['line'] ?? ''}';
    final roads = asMaps(data['roads']);
    final notice = '${data['notice'] ?? ''}';
    final pad = MediaQuery.paddingOf(context), size = MediaQuery.sizeOf(context);
    final wide = size.width >= R.wide;
    _lead(roads, line);
    Widget inset(Widget w) => Padding(padding: const EdgeInsets.fromLTRB(R.page, 0, R.page, R.gap), child: w);
    final cards = _cards(roads, wide: wide);
    final alert = guardOff
        ? Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('守护没有打开，它不会出现。', style: Tx.headline.copyWith(color: t.ink)),
              const SizedBox(height: 12),
              PrimaryButton('去打开', height: 46, onPressed: () => Guard.open('accessibility')),
            ]),
          )
        : null;
    final rest = <Widget>[
      if (notice.isNotEmpty)
        Glass(
          tint: kAccent,
          padding: const EdgeInsets.fromLTRB(18, 16, 10, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(notice, style: Tx.callout.copyWith(color: t.ink)),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _do({'op': 'seen'}), child: const Text('知道了'))),
          ]),
        ),
      if (lowMood(s.reviews, now))
        Glass(child: Text('这两周你写下的心情都不太好。找朋友、老师，或者学校的心理中心聊聊，会比一个软件有用。', style: Tx.callout.copyWith(color: t.ink))),
      if (Guard.ios && data['share'] is Map) _share(data['share'] as Map),
      ?_nextCard((w) => w),
      if (roads.isNotEmpty && !guardOff && roads.every((r) => asInt(r['stage']) == 0)) _card([_try()]),
      if (roads.isNotEmpty) _card([_calm(now), _soft()]),
      if (roads.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: Text(_week(), style: Tx.callout.copyWith(color: t.ink2))),
    ];

    // 画面铺满整屏不动，内容在上面滚；滚下去时画面慢慢沉进黑里
    final scene = AnimatedBuilder(
      animation: scroll,
      builder: (_, child) {
        final o = scroll.hasClients && scroll.positions.length == 1 ? scroll.offset : 0.0;
        final k = (o / (size.height * 0.55)).clamp(0.0, 1.0);
        return Stack(fit: StackFit.expand, children: [
          Transform.translate(offset: Offset(0, -math.max(0, o) * 0.18), child: child),
          if (k > 0) IgnorePointer(child: ColoredBox(color: t.canvas.withValues(alpha: k * 0.86))),
        ]);
      },
      child: SceneView('now', hour: SceneClock.fixed == null ? null : now),
    );

    if (wide) {
      return Stack(fit: StackFit.expand, children: [
        scene,
        ListView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(128, 0, 56, 56 + pad.bottom),
          children: [
            SizedBox(
              height: math.max(size.height - 28, 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(height: size.height * 0.12),
                _time(now, line, (size.height * 0.17).clamp(84.0, 150.0)),
                const Spacer(),
                if (alert != null) Padding(padding: const EdgeInsets.only(bottom: 18), child: SizedBox(width: 420, child: alert)),
                SizedBox(
                  height: (size.height * 0.31).clamp(196.0, 280.0),
                  child: Row(spacing: 18, children: [for (final c in cards) Expanded(child: c)]),
                ),
                const SizedBox(height: 26),
              ]),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: LayoutBuilder(builder: (_, box) {
                  final two = box.maxWidth > 700;
                  return Wrap(spacing: 16, runSpacing: 16, children: [for (final w in rest) SizedBox(width: two && w is Glass ? (box.maxWidth - 16) / 2 : box.maxWidth, child: w)]);
                }),
              ),
            ),
          ],
        ),
      ]);
    }

    return Stack(fit: StackFit.expand, children: [
      scene,
      RefreshIndicator(
        onRefresh: refresh,
        color: kAccent,
        edgeOffset: pad.top,
        child: ListView(
          controller: scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: pad.bottom + 24),
          children: [
            // 时间在天上，小屋露在中间，路在脚下
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: math.max(size.height * 0.60, 330)),
              child: Padding(padding: EdgeInsets.fromLTRB(R.page + 6, pad.top + size.height * 0.055, R.page + 4, 20), child: _time(now, line, 96)),
            ),
            if (alert != null) inset(alert),
            if (cards.isNotEmpty) ...[
              SizedBox(
                height: 212 * MediaQuery.textScalerOf(context).scale(16) / 16,
                child: PageView(
                  controller: deck,
                  clipBehavior: Clip.none,
                  onPageChanged: (i) => setState(() => at = i),
                  children: [for (final c in cards) Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: c)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 22),
                child: ExcludeSemantics(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < cards.length; i++)
                      AnimatedContainer(
                        duration: M.normal,
                        curve: M.curve,
                        width: i == at ? 20 : 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: ShapeDecoration(shape: const StadiumBorder(), color: i == at ? Colors.white : const Color(0x59FFFFFF)),
                      ),
                  ]),
                ),
              ),
            ],
            for (final w in rest) inset(w),
          ],
        ),
      ),
    ]);
  }

  /// iPhone：共享屏幕。开着时显示看到了什么，没开时一个「打开」
  Widget _share(Map m) {
    final t = Bw.of(context);
    final on = m['on'] == true;
    final min = asInt(m['minutes']), flips = asInt(m['flips']);
    final sub = on
        ? ['今天看了 $min 分钟', if (flips > 0) '划了 $flips 下'].join('，')
        : (m['ever'] == true ? '没有在看。打开以后，它才知道你在刷什么。' : '让它看懂你在刷什么。只在这台手机里看，不录像。');
    return Glass(
      padding: EdgeInsets.zero,
      child: Press(
        onTap: () => Guard.open('share'),
        scale: 0.99,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          child: Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? const Color(0xFFFF453A) : t.ink3)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(on ? ('${m['last'] ?? ''}'.isEmpty ? '正在看' : '正在看 · ${m['last']}') : '共享屏幕', style: Tx.title3.copyWith(color: t.ink)),
                const SizedBox(height: 2),
                Text(sub, style: Tx.callout.copyWith(color: t.ink2)),
              ]),
            ),
            const SizedBox(width: 10),
            on ? Icon(CupertinoIcons.chevron_right, size: 18, color: t.ink3) : PrimaryButton('打开', expand: false, height: 40, onPressed: () => Guard.open('share')),
          ]),
        ),
      ),
    );
  }

  /// 一张卡里几行，中间细线
  Widget _card(List<Widget> rows) {
    final t = Bw.of(context);
    return Glass(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 18, endIndent: 18, color: t.hairline),
          rows[i],
        ],
      ]),
    );
  }

  Widget _road(Map r, bool live) {
    final id = '${r['id']}';
    final last = [for (final x in (r['last'] is List ? r['last'] as List : const [])) '$x'];
    final observe = asInt(r['stage']) == 0 && r['paused'] != true;
    return RoadCard(
      id: id,
      stage: '${r['stageName'] ?? ''}',
      todo: '${r['do'] ?? ''}',
      last: observe ? const [] : last,
      note: r['swap'] == true ? '这个好像不合适，换一个？' : (observe ? '只看不拦' : ''),
      live: live,
      onStart: () => _do({'op': 'start', 'road': id}),
      onTap: () => _push(RoadPage(store: widget.store, road: id)),
    );
  }

  Widget _fallback(String id, bool live) {
    final s = widget.store;
    final page = switch (id) {
      'tired' => PracticePage(store: s, mode: 'blank'),
      'bored' => PracticePage(store: s, mode: 'read'),
      _ => FocusPage(store: s),
    };
    final todo = switch (id) { 'tired' => '什么都不做，待 1 分钟', 'bored' => '读一会儿书', _ => '只做开头那一点' };
    return RoadCard(id: id, todo: todo, live: live, onStart: () => _push(page));
  }

  Widget _row(String title, String sub, {Widget? trailing, VoidCallback? onTap}) =>
      GroupRow(title: title, subtitle: sub, onTap: onTap, trailing: trailing);

  Widget _calm(DateTime now) {
    final c = data['calm'];
    if (c is! Map) return _row('定一段安心刷', '提前定好的刷，不拦', onTap: openCalm);
    final a = DateTime.fromMillisecondsSinceEpoch(asInt(c['start'])), b = DateTime.fromMillisecondsSinceEpoch(asInt(c['end']));
    final when = '${dayWord(a, now)} ${_clock(a)} 到 ${_clock(b)}';
    if (c['on'] == true) return _row('正在安心刷', when);
    return _row(when, '安心刷，到时候不拦',
        trailing: TextButton(onPressed: () => _do({'op': 'calmCancel', 'start': asInt(c['start'])}), child: const Text('取消')));
  }

  /// 观察期里先看一眼换路页长什么样，也看看这台手机会不会拦住它
  Widget _try() => data['trying'] == true
      ? _row('准备好了', Guard.ios ? '共享屏幕开着，或者设好了快捷指令，现在去打开抖音，它会提醒一次。' : (Guard.win ? '现在打开浏览器，去 B 站或者抖音网页，它会出来一次。' : '现在去打开一个刷的 App，它会出来一次。'))
      : _row('试一次换路页', '头 3 天它不出现。想先看看，点这里。', onTap: () => _do({'op': 'try'}));

  Widget _soft() {
    final on = data['softToday'] == true;
    final left = asInt(data['softLeft']);
    return _row(on ? '今天已经放轻' : '今天放轻', '生病、考试、旅行的时候用。每条路只做最小的。\n这周还能用 $left 次', onTap: on ? null : _askSoft);
  }

  Future<void> _askSoft() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('今天放轻？'),
        content: const Text('今天每条路只做最小的。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('放轻')),
        ],
      ),
    );
    if (ok == true) await _do({'op': 'soft'});
  }

  /// 下一件事（只显示一件）；正在专注时显示它
  Widget? _nextCard(Widget Function(Widget) inset) {
    final s = widget.store;
    final sess = s.session;
    final g = s.active;
    final next = g == null ? null : (s.dayOf(g, todayStr())?.tasks ?? const <TaskItem>[]).where((k) => !k.done && !k.skip).firstOrNull;
    if (sess == null && next == null) return null;
    final title = sess != null ? (sess.kind == 'meet' ? '见面中' : (sess.title.isEmpty ? '专注中' : sess.title)) : next!.title;
    final sub = sess != null ? (sess.over ? '时间到了，点这里记一下' : '点这里看剩余时间') : '下一件事 · ${next!.time} · ${next.min} 分钟';
    return inset(_card([
      GroupRow(
        leading: Icon(sess != null ? CupertinoIcons.timer : CupertinoIcons.play_circle, color: kAccent),
        title: title,
        subtitle: sub,
        onTap: () => _push(sess != null ? SessionPage(store: s) : FocusPage(store: s, task: next)),
      ),
    ]));
  }

  String _week() {
    final before = asInt(data['stepsBefore']);
    final tail = before == 0 && asInt(data['day']) <= 7 ? '' : '，上周 $before 次';
    return '这周你自己走了 ${asInt(data['selfWeek'])} 次。它出手 ${asInt(data['steps'])} 次$tail。';
  }

  /// 定一段安心刷
  Future<void> openCalm() async {
    if (sheetOpen) return;
    final c = data['calm'];
    if (c is Map) return;
    sheetOpen = true;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => const CalmSheet());
    sheetOpen = false;
    await refresh();
  }
}

class CalmSheet extends StatefulWidget {
  const CalmSheet({super.key});
  @override
  State<CalmSheet> createState() => _CalmSheetState();
}

class _CalmSheetState extends State<CalmSheet> {
  late int day;
  late TimeOfDay time;
  int minutes = 60;
  String error = '';

  @override
  void initState() {
    super.initState();
    // 默认两小时以后的整点
    final d = DateTime.now().add(const Duration(hours: 2));
    day = d.day == DateTime.now().day ? 0 : 1;
    time = TimeOfDay(hour: d.hour, minute: 0);
  }

  Future<void> _ok() async {
    final n = DateTime.now();
    final a = DateTime(n.year, n.month, n.day + day, time.hour, time.minute);
    final r = await Guard.roadsDo({'op': 'calm', 'start': a.millisecondsSinceEpoch, 'end': a.add(Duration(minutes: minutes)).millisecondsSinceEpoch});
    if (!mounted) return;
    if (r.isEmpty) {
      Navigator.of(context).pop();
    } else {
      setState(() => error = r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final now = DateTime.now();
    Widget label(String s) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(s, style: Tx.footnote.copyWith(color: t.ink2)));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('定一段安心刷', style: Tx.title2.copyWith(color: t.ink)),
        label('哪天'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < 7; i++)
            ChoiceChip(label: Text(dayWord(DateTime(now.year, now.month, now.day + i), now)), selected: day == i, showCheckmark: false, onSelected: (_) => setState(() => day = i)),
        ]),
        label('几点开始'),
        GlassButton('${pad2(time.hour)}:${pad2(time.minute)}', expand: false, icon: CupertinoIcons.clock, onPressed: () async {
          final r = await showTimePicker(context: context, initialTime: time);
          if (r != null && mounted) setState(() => time = r);
        }),
        label('多久'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in const [30, 60, 120])
            ChoiceChip(label: Text(m < 60 ? '$m 分钟' : '${m ~/ 60} 小时'), selected: minutes == m, showCheckmark: false, onSelected: (_) => setState(() => minutes = m)),
        ]),
        const SizedBox(height: 16),
        Text('至少提前 1 小时。一天一段。', style: Tx.footnote.copyWith(color: t.ink2)),
        if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error, style: Tx.callout.copyWith(color: kAccent))),
        const SizedBox(height: 14),
        PrimaryButton('定下来', onPressed: _ok),
      ]),
    );
  }
}
