// 「现在」页：一张图、一句话、三条路、安心刷、今天放轻、下一件事。
import 'dart:async';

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

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final s = widget.store;
    final now = DateTime.now();
    final line = '${data['line'] ?? ''}';
    final picture = isNight(s.profile, now) ? 'tired' : (line.startsWith('有事') ? 'avoid' : 'bored');
    final roads = asMaps(data['roads']);
    final notice = '${data['notice'] ?? ''}';
    final pad = MediaQuery.paddingOf(context);
    Widget inset(Widget w) => Padding(padding: const EdgeInsets.fromLTRB(R.page, 0, R.page, R.gap), child: w);
    return RefreshIndicator(
      onRefresh: refresh,
      color: kAccent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: pad.bottom + 24),
        children: [
          RoadPicture(
            name: picture,
            height: MediaQuery.sizeOf(context).height * 0.46,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(_clock(now), style: Tx.number(88, color: t.ink, weight: FontWeight.w200))),
              const SizedBox(height: 8),
              Text(line, style: Tx.body.copyWith(color: t.ink, fontSize: 17)),
              const SizedBox(height: 16),
            ]),
          ),
          if (guardOff)
            inset(Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('守护没有打开，它不会出现。', style: Tx.headline.copyWith(color: t.ink)),
                const SizedBox(height: 12),
                PrimaryButton('去打开', height: 44, onPressed: () => Guard.open('accessibility')),
              ]),
            )),
          if (notice.isNotEmpty)
            inset(Glass(
              tint: kAccent,
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(notice, style: Tx.callout.copyWith(color: t.ink)),
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _do({'op': 'seen'}), child: const Text('知道了'))),
              ]),
            )),
          if (lowMood(s.reviews, now))
            inset(Glass(
              child: Text('这两周你写下的心情都不太好。找朋友、老师，或者学校的心理中心聊聊，会比一个软件有用。', style: Tx.callout.copyWith(color: t.ink)),
            )),
          if (Guard.ios && data['share'] is Map) inset(_share(data['share'] as Map)),
          if (roads.isNotEmpty) inset(_card([for (final r in roads) _road(r)])),
          if (loaded && roads.isEmpty) ...[
            inset(_card([for (final id in roadIds) _fallback(id)])),
          ],
          if (roads.isNotEmpty && !guardOff && roads.every((r) => asInt(r['stage']) == 0)) inset(_card([_try()])),
          if (roads.isNotEmpty) inset(_card([_calm(now), _soft()])),
          ?_nextCard(inset),
          if (roads.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(R.page + 4, 6, R.page + 4, 0), child: Text(_week(), style: Tx.callout.copyWith(color: t.ink2))),
        ],
      ),
    );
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

  Widget _roadRow(String name, String stage, String todo, Widget? extra, VoidCallback onStart, VoidCallback? onTap) {
    final t = Bw.of(context);
    Widget row = Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Text(name, style: Tx.title3.copyWith(color: t.ink)),
              if (stage.isNotEmpty) Text(stage, style: Tx.caption.copyWith(color: t.ink2)),
            ]),
            const SizedBox(height: 2),
            Text(todo, style: Tx.callout.copyWith(color: t.ink2)),
            if (extra != null) Padding(padding: const EdgeInsets.only(top: 8), child: extra),
          ]),
        ),
        const SizedBox(width: 10),
        PrimaryButton('开始', expand: false, height: 40, onPressed: onStart),
      ]),
    );
    if (onTap != null) row = Press(onTap: onTap, scale: 0.99, child: row);
    return row;
  }

  Widget _road(Map r) {
    final t = Bw.of(context);
    final id = '${r['id']}';
    final last = [for (final x in (r['last'] is List ? r['last'] as List : const [])) '$x'];
    final observe = asInt(r['stage']) == 0 && r['paused'] != true;
    final extra = <Widget>[
      if (observe) Text('只看不拦', style: Tx.footnote.copyWith(color: t.ink3)) else if (last.isNotEmpty) ResultDots(last),
      if (r['swap'] == true) Text('这个好像不合适，换一个？', style: Tx.footnote.copyWith(color: kAccent)),
    ];
    return _roadRow(
      '${r['name'] ?? roadNames[id] ?? ''}',
      '${r['stageName'] ?? ''}',
      '${r['do'] ?? ''}',
      extra.isEmpty ? null : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: extra),
      () => _do({'op': 'start', 'road': id}),
      () => _push(RoadPage(store: widget.store, road: id)),
    );
  }

  Widget _fallback(String id) {
    final s = widget.store;
    final page = switch (id) {
      'tired' => PracticePage(store: s, mode: 'blank'),
      'bored' => PracticePage(store: s, mode: 'read'),
      _ => FocusPage(store: s),
    };
    final todo = switch (id) { 'tired' => '什么都不做，待 1 分钟', 'bored' => '读一会儿书', _ => '只做开头那一点' };
    return _roadRow(roadNames[id]!, '', todo, null, () => _push(page), null);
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
      ? _row('准备好了', Guard.ios ? '共享屏幕开着，或者设好了快捷指令，现在去打开抖音，它会提醒一次。' : '现在去打开一个刷的 App，它会出来一次。')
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
