// 「每周报告」页：信息饮食（营养 / 中性 / 垃圾）、屏幕使用时间、这周的练习、本地大脑的判断、每小时 AI 分析、每周体检报告。
import 'package:material_ui/material_ui.dart';

import '../ai/report.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';

class ReportPage extends StatefulWidget {
  final AppStore store;
  const ReportPage({super.key, required this.store});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  Map<String, dynamic> data = {};
  Map<String, dynamic> screen = {};
  bool busy = false, analyzing = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final d = await Guard.data();
    final u = Guard.android || Guard.win ? await Guard.usageDaily(7) : <String, dynamic>{};
    await widget.store.syncSession(d);
    if (mounted) {
      setState(() {
        data = d;
        screen = u;
      });
    }
  }

  Future<void> _weekly() async {
    setState(() => busy = true);
    final (r, msg) = await Reporter.weekly(widget.store, {...data, 'screen': screen});
    widget.store.reports.insert(0, r);
    await widget.store.save();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, msg);
  }

  Future<void> _analyze() async {
    setState(() => analyzing = true);
    if (Guard.ios) {
      final text = '${data['dayText'] ?? ''}';
      final (sum, tip, msg) = await Reporter.today(widget.store, text);
      await Guard.roadsDo({'op': 'analysis', 'summary': sum, 'advice': tip});
      if (mounted && msg.isNotEmpty) toast(context, msg);
    } else {
      await Guard.analyzeNow();
    }
    await refresh();
    if (mounted) setState(() => analyzing = false);
  }

  Widget _diet(String title, DietStat st) {
    final c = Bw.of(context);
    final max = [st.good, st.neutral, st.junk, 1].reduce((a, b) => a > b ? a : b).toDouble();
    Widget bar(String l, int v, Color col) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(l, style: Tx.caption.copyWith(color: c.ink2)),
              const Spacer(),
              Text(
                '$v分',
                style: Tx.caption.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 8,
            decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.fill),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              heightFactor: 1,
              widthFactor: v == 0 ? 0 : (v / max).clamp(0.06, 1.0),
              child: DecoratedBox(
                decoration: ShapeDecoration(shape: const StadiumBorder(), color: col),
              ),
            ),
          ),
        ],
      ),
    );
    return Glass(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Tx.headline.copyWith(color: c.ink)),
          bar('营养', st.good, kGood),
          bar('中性', st.neutral, kNeutral),
          bar('垃圾', st.junk, const Color(0xFF5C6064)),
        ],
      ),
    );
  }

  /// 顶上：今天用了多久手机
  Widget _hero(DietStat today) {
    final c = Bw.of(context);
    final days = (screen['days'] is List ? screen['days'] as List : []).whereType<Map>().toList();
    final total = days.isEmpty ? null : (days.last['total'] is int ? days.last['total'] as int : 0);
    final pickups = days.isEmpty ? null : days.last['pickups'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          total == null ? '今天' : '今天用了${Guard.dev}',
          style: Tx.footnote.copyWith(color: c.ink2, fontWeight: FontWeight.w600),
        ),
        if (total != null) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 4,
            children: [
              Text('${total ~/ 60}', style: Tx.number(44, color: c.ink)),
              Text('小时', style: Tx.callout.copyWith(color: c.ink2)),
              Text('${total % 60}', style: Tx.number(44, color: c.ink)),
              Text('分', style: Tx.callout.copyWith(color: c.ink2)),
            ],
          ),
          if (!Guard.win) Text('拿起手机 ${pickups ?? 0} 次', style: Tx.footnote.copyWith(color: c.ink2)),
        ] else
          Text(Guard.android ? '打开「使用情况访问」后能看到用了多久' : '共享屏幕时看到的', style: Tx.callout.copyWith(color: c.ink)),
        if (!Guard.ios || today.total > 0) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill('营养 ${today.good}分', color: kAccent),
              Pill('垃圾 ${today.junk}分'),
            ],
          ),
        ],
      ],
    );
  }

  /// 近 7 天的立体柱子：今天是亮色，其余是淡色
  Widget _columns() {
    final c = Bw.of(context);
    final days = (screen['days'] is List ? screen['days'] as List : []).whereType<Map>().toList();
    if (days.isEmpty) return const SizedBox();
    final maxDay = days.map((d) => d['total'] is int ? d['total'] as int : 0).fold(1, (a, b) => a > b ? a : b);
    return Glass(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: SizedBox(
        height: 190,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Builder(
                  builder: (_) {
                    final m = days[i]['total'] is int ? days[i]['total'] as int : 0;
                    final isToday = i == days.length - 1;
                    final h = 120.0 * (m / maxDay).clamp(0.04, 1.0);
                    final col = isToday ? kAccent : const Color(0xFF47494C);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(m >= 60 ? '${(m / 60).toStringAsFixed(1)}h' : '${m}m', style: Tx.caption.copyWith(color: isToday ? kAccent : c.ink2, fontSize: 10.5)),
                        const SizedBox(height: 4),
                        Container(
                          width: 22,
                          height: h,
                          decoration: ShapeDecoration(shape: const StadiumBorder(), color: col),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          weekdayCn('${days[i]['date']}').replaceAll('周', ''),
                          style: Tx.caption.copyWith(color: isToday ? c.ink : c.ink2, fontWeight: isToday ? FontWeight.w700 : FontWeight.w500),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Bw.of(context);
    final t = todayStr();
    final today = Reporter.sum(data, t, t), week = Reporter.sum(data, addDays(t, -6), t);
    final analyses = (data['analyses'] is List ? data['analyses'] as List : []).whereType<Map>().toList().reversed.take(8).toList();
    final ev = Reporter.events(data, DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch);
    final r = widget.store.reports.isEmpty ? null : widget.store.reports.first;
    return ScenePage(
      title: '每周报告',
      onRefresh: refresh,
      children: [
        Glass(child: _hero(today)),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text('看的东西像吃的：学习、阅读是营养，短视频和游戏是垃圾。', style: Tx.footnote.copyWith(color: c.ink2)),
        ),
        if (Guard.ios) ..._ios(today, week, analyses),
        if (Guard.android || Guard.win) ...[
          if (screen['granted'] == true) ...[const SectionLabel('近 7 天', top: 22), _columns()],
          const SectionLabel('吃进去的信息'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _diet('今天', today)),
              const SizedBox(width: R.gap),
              Expanded(child: _diet('近7天', week)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              '近7天${Guard.win ? '换路页出来 ${ev.where((e) => e['kind'] == 'road').length}' : '被拦下 ${ev.where((e) => e['kind'] == 'open').length}'} 次，识别到成人内容 ${ev.where((e) => e['kind'] == 'adult').length} 次。'
              '${week.total == 0 ? '\n守护开着用一会儿，上面就有数字了。' : ''}',
              style: Tx.footnote.copyWith(color: c.ink2),
            ),
          ),
          ..._screen(),
          if (Guard.android) ..._brain(),
          if (Guard.android) ...[
            const SectionLabel('每小时分析'),
            const Hint('守护开着时，AI 每小时给一句建议。'),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: More('发给 AI 的只有类别和分钟数，没有屏幕内容。', label: '发了什么')),
            const SizedBox(height: 10),
            GlassButton(analyzing ? '正在分析…' : '现在分析一次', onPressed: analyzing ? null : _analyze),
            ...analyses.map((a) {
              final d = DateTime.fromMillisecondsSinceEpoch(a['t'] is int ? a['t'] as int : 0);
              const tight = {'loose': '放松一点', 'normal': '保持', 'strict': '收紧'};
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Glass(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pad2(d.hour)}:${pad2(d.minute)} · ${tight[a['tighten']] ?? '保持'}',
                        style: Tx.callout.copyWith(color: kAccent, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text('${a['summary'] ?? ''}', style: Tx.callout.copyWith(color: c.ink)),
                      if ('${a['advice'] ?? ''}'.isNotEmpty) Text('建议：${a['advice']}', style: Tx.footnote.copyWith(color: c.ink2)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
        ..._practice(),
        const SectionLabel('每周体检报告'),
        if (r == null) ...[const Hint('点一下，AI 给这一周打分，说三件下周能做的事。'), const SizedBox(height: 10)],
        PrimaryButton(busy ? 'AI 正在写报告…' : '生成本周体检报告', onPressed: busy ? null : _weekly),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(color: kAccent),
          ),
        if (r != null) _reportCard(r),
      ],
    );
  }

  /// iPhone：共享屏幕看到的东西，和「让 AI 看看今天」
  List<Widget> _ios(DietStat today, DietStat week, List<Map> analyses) {
    final c = Bw.of(context);
    final text = '${data['dayText'] ?? ''}';
    return [
      if (week.total == 0)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('还没有记录。打开共享屏幕以后，这里会告诉你看了什么。', style: Tx.callout.copyWith(color: c.ink)),
                const SizedBox(height: 12),
                PrimaryButton('去打开', height: 44, onPressed: () => Guard.open('share')),
              ],
            ),
          ),
        )
      else ...[
        const SectionLabel('吃进去的信息'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _diet('今天', today)),
            const SizedBox(width: R.gap),
            Expanded(child: _diet('近7天', week)),
          ],
        ),
      ],
      if (text.isNotEmpty) ...[
        const SectionLabel('今天，写成一段话'),
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: Tx.callout.copyWith(color: c.ink, height: 1.7)),
              const SizedBox(height: 12),
              GlassButton(analyzing ? '正在看…' : (widget.store.llm.ready ? '让 AI 看看今天' : '看看今天'), onPressed: analyzing ? null : _analyze),
              const SizedBox(height: 8),
              Text(widget.store.llm.ready ? '点了才发给你的 AI：上面这段话和今天的目标。' : '还没填云端 AI，先按规则说一句。', style: Tx.footnote.copyWith(color: c.ink2)),
            ],
          ),
        ),
      ],
      for (final a in analyses)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (_) {
                    final d = DateTime.fromMillisecondsSinceEpoch(a['t'] is int ? a['t'] as int : 0);
                    return Text('${d.month}月${d.day}日 ${pad2(d.hour)}:${pad2(d.minute)}', style: Tx.footnote.copyWith(color: c.ink2));
                  },
                ),
                const SizedBox(height: 4),
                Text('${a['summary'] ?? ''}', style: Tx.callout.copyWith(color: c.ink)),
                if ('${a['advice'] ?? ''}'.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${a['advice']}', style: Tx.callout.copyWith(color: kAccent)),
                  ),
              ],
            ),
          ),
        ),
    ];
  }

  /// 系统记录的屏幕使用时间
  List<Widget> _screen() {
    if (screen['granted'] != true) {
      return [const SectionLabel('屏幕使用时间'), const Hint('打开「使用情况访问」，能看到每天用了多久、哪些 App 最多。'), const SizedBox(height: 10), GlassButton('去打开权限', onPressed: () => Guard.open('usage'))];
    }
    final days = (screen['days'] is List ? screen['days'] as List : []).whereType<Map>().toList();
    if (days.isEmpty) return [];
    final today = days.last;
    final maxDay = days.map((d) => d['total'] is int ? d['total'] as int : 0).fold(1, (a, b) => a > b ? a : b);
    final top = (today['top'] is List ? today['top'] as List : []).whereType<Map>().take(6).toList();
    final maxApp = top.isEmpty ? 1 : (top.first['min'] is int ? top.first['min'] as int : 1).clamp(1, 100000);
    String hm(int m) => m >= 60 ? '${m ~/ 60}小时${m % 60}分' : '$m分钟';
    return [
      const SectionLabel('屏幕使用时间'),
      Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '今天 ${hm(today['total'] is int ? today['total'] as int : 0)}${Guard.win ? '' : '，拿起手机 ${today['pickups'] ?? 0} 次'}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...top.map(
              (a) => BarRow(
                label: '${a['label']}',
                ratio: (a['min'] is int ? a['min'] as int : 0) / maxApp,
                value: '${a['min']}分',
                color: dietOf('${a['cat']}') == 'junk' ? kAccent : kNeutral,
              ),
            ),
            const SizedBox(height: 10),
            const Text('近7天', style: TextStyle(fontWeight: FontWeight.w700)),
            ...days.map((d) => BarRow(label: mdCn('${d['date']}'), ratio: (d['total'] is int ? d['total'] as int : 0) / maxDay, value: hm(d['total'] is int ? d['total'] as int : 0))),
          ],
        ),
      ),
    ];
  }

  /// 本地大脑这周的判断
  List<Widget> _brain() {
    final since = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final log = (data['brainLog'] is List ? data['brainLog'] as List : []).whereType<Map>().where((e) => (e['t'] is int ? e['t'] as int : 0) >= since).toList();
    if (log.isEmpty) return [];
    int n(String a) => log.where((e) => e['action'] == a).length;
    final doing = <String, int>{};
    for (final e in log) {
      final d = '${e['doing'] ?? ''}';
      if (d.isNotEmpty) doing[d] = (doing[d] ?? 0) + 1;
    }
    final topDoing = doing.entries.toList()..sort((a, b) => b.value - a.value);
    return [
      const SectionLabel('本地大脑这周'),
      Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('看了 ${log.length} 次${n('lock') > 0 ? '，看到色情内容 ${n('lock')} 次' : ''}'),
            if (topDoing.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Text('它最常看到你在：', style: TextStyle(fontWeight: FontWeight.w700)),
              ...topDoing.take(5).map((e) => Muted('· ${e.key}（${e.value} 次）')),
            ],
          ],
        ),
      ),
    ];
  }

  /// 这周的练习
  List<Widget> _practice() {
    final w = widget.store.weekStats();
    return [
      const SectionLabel('这周的练习'),
      Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('专注 ${w['focusCount']} 次，一共 ${w['focusMin']} 分钟（完整做完 ${w['focusDone']} 次）'),
            Text('见面 ${w['meetCount']} 次，一共 ${w['meetMin']} 分钟；主动联系别人 ${w['talkCount']} 次'),
            Text('留白 ${w['blankMin']} 分钟，阅读 ${w['readMin']} 分钟'),
            Text('习惯完成率 ${w['habitRate']}%，小挑战做到 ${w['challengeDone']} 次，复盘 ${w['reviewDays']} 天'),
          ],
        ),
      ),
    ];
  }

  Widget _reportCard(WeeklyReport r) {
    final d = DateTime.fromMillisecondsSinceEpoch(r.t);
    Widget list(String title, List<String> xs) => xs.isEmpty
        ? const SizedBox()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                ...xs.map((x) => Text('· $x')),
              ],
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${r.score}',
                  style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: kAccent, height: 1),
                ),
                const SizedBox(width: 8),
                Expanded(child: Muted('${d.month}月${d.day}日生成')),
              ],
            ),
            const SizedBox(height: 6),
            Text(r.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            list('做得好的', r.good),
            list('可以改的', r.bad),
            list('下周试试', r.advice),
          ],
        ),
      ),
    );
  }
}
