// 「守护」：现在开没开、三条路各走了几次、安心刷、今天放轻。还有几个别处也用的小函数。

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'guard_page.dart';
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

String clockText(DateTime d) => '${pad2(d.hour)}:${pad2(d.minute)}';
String _clock(DateTime d) => clockText(d);

/// 「守护」这一页
class WatchPage extends StatefulWidget {
  final AppStore store;
  const WatchPage({super.key, required this.store});
  @override
  State<WatchPage> createState() => WatchPageState();
}

class WatchPageState extends State<WatchPage> with WidgetsBindingObserver {
  Map<String, dynamic> data = {};
  bool sheetOpen = false, off = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final d = await Guard.roads(), st = Guard.android ? await Guard.status() : const <String, dynamic>{};
    if (!mounted) return;
    setState(() {
      data = d;
      off = Guard.android && st.isNotEmpty && st['accessibility'] != true;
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
    final t = Bw.of(context), now = DateTime.now();
    final roads = asMaps(data['roads']);
    Widget gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: R.gap), child: w);
    return ScenePage(
      title: '守护',
      line: '${data['line'] ?? ''}',
      onRefresh: refresh,
      children: [
        if (off)
          gap(Glass(
            child: Row(children: [
              Expanded(child: Text('打开守护，换路页才会出现。', style: Tx.callout.copyWith(color: t.ink))),
              const SizedBox(width: 12),
              PrimaryButton('去打开', expand: false, height: 44, onPressed: () => Guard.open('accessibility')),
            ]),
          )),
        if (Guard.ios && data['share'] is Map) gap(_share(data['share'] as Map)),
        if (roads.isNotEmpty && roads.every((r) => asInt(r['stage']) == 0)) gap(_card([_try()])),
        if (roads.isNotEmpty) ...[
          gap(_card([
            for (final r in roads)
              GroupRow(
                title: '${r['name'] ?? ''}',
                subtitle: r['swap'] == true ? '这个好像不合适，换一个' : '${r['do'] ?? ''}',
                value: '${asInt(asMap(r['week'])['self']) + asInt(asMap(r['week'])['new'])} 次',
                onTap: () => _push(RoadPage(store: widget.store, road: '${r['id']}')),
              ),
          ])),
          gap(_card([_calm(now), _soft()])),
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text(_week(), style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene))),
        ],
        GroupList(children: [GroupRow(leading: const Icon(CupertinoIcons.shield, color: kAccent, size: 22), title: '守护和权限', onTap: () => _push(GuardPage(store: widget.store)))]),
      ],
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
            on ? Icon(CupertinoIcons.chevron_right, size: 18, color: t.ink3) : PrimaryButton('打开', expand: false, height: 44, onPressed: () => Guard.open('share')),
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

  Widget _row(String title, String sub, {Widget? trailing, VoidCallback? onTap}) =>
      GroupRow(title: title, subtitle: sub, onTap: onTap, trailing: trailing);

  Future<void> _plan() async {
    if (sheetOpen) return;
    sheetOpen = true;
    await showCalm(context);
    sheetOpen = false;
    await refresh();
  }

  Widget _calm(DateTime now) {
    final c = data['calm'];
    if (c is! Map) return _row('定一段安心刷', '提前定好的刷，不拦', onTap: _plan);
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
      builder: (c) => MetalDialog(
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

  String _week() {
    final before = asInt(data['stepsBefore']), n = widget.store.savesWeek(DateTime.now()), saved = n > 0 ? '按「救大脑」$n 次。' : '';
    final tail = before == 0 && asInt(data['day']) <= 7 ? '' : '，上周 $before 次';
    return '这周你自己走了 ${asInt(data['selfWeek'])} 次。它出手 ${asInt(data['steps'])} 次$tail。$saved';
  }

}

/// 定一段安心刷的小页
Future<void> showCalm(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => const CalmSheet());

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
            Pick(height: 44, label: Text(dayWord(DateTime(now.year, now.month, now.day + i), now)), selected: day == i, onSelected: (_) => setState(() => day = i)),
        ]),
        label('几点开始'),
        GlassButton('${pad2(time.hour)}:${pad2(time.minute)}', expand: false, icon: CupertinoIcons.clock, onPressed: () async {
          final r = await showTimePicker(context: context, initialTime: time);
          if (r != null && mounted) setState(() => time = r);
        }),
        label('多久'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in const [30, 60, 120])
            Pick(height: 44, label: Text(m < 60 ? '$m 分钟' : '${m ~/ 60} 小时'), selected: minutes == m, onSelected: (_) => setState(() => minutes = m)),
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
