// 「报告」页：信息饮食（营养 / 中性 / 垃圾）、每小时 AI 分析、每周体检报告。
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
  State<ReportPage> createState() => ReportPageState();
}

class ReportPageState extends State<ReportPage> {
  Map<String, dynamic> data = {};
  bool busy = false, analyzing = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final d = await Guard.data();
    if (mounted) setState(() => data = d);
  }

  Future<void> _weekly() async {
    setState(() => busy = true);
    final (r, msg) = await Reporter.weekly(widget.store, data);
    widget.store.reports.insert(0, r);
    await widget.store.save();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, msg);
  }

  Future<void> _analyze() async {
    setState(() => analyzing = true);
    await Guard.analyzeNow();
    await refresh();
    if (mounted) setState(() => analyzing = false);
  }

  Widget _diet(String title, DietStat st) {
    final max = [st.good, st.neutral, st.junk, 1].reduce((a, b) => a > b ? a : b).toDouble();
    return Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        BarRow(label: '营养', ratio: st.good / max, value: '${st.good}分', color: kGood),
        BarRow(label: '中性', ratio: st.neutral / max, value: '${st.neutral}分', color: kNeutral),
        BarRow(label: '垃圾', ratio: st.junk / max, value: '${st.junk}分', color: kRed),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final today = Reporter.sum(data, t, t), week = Reporter.sum(data, addDays(t, -6), t);
    final analyses = (data['analyses'] is List ? data['analyses'] as List : []).whereType<Map>().toList().reversed.take(8).toList();
    final ev = Reporter.events(data, DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch);
    final r = widget.store.reports.isEmpty ? null : widget.store.reports.first;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 40), children: [
        const Text('信息饮食', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        const Muted('把手机上看的内容当成吃的东西：学习、阅读是营养；短视频、刷信息流、游戏是垃圾食品。'),
        if (!Guard.android) const Padding(padding: EdgeInsets.only(top: 10), child: Muted('iPhone 不允许 App 读取用量，所以这里只根据你的任务完成情况来写报告。')),
        if (Guard.android) ...[
          const SizedBox(height: 14),
          _diet('今天', today),
          const SizedBox(height: 10),
          _diet('近7天', week),
          const SizedBox(height: 10),
          Muted('近7天被拦下 ${ev.where((e) => e['kind'] == 'open').length} 次，识别到成人内容 ${ev.where((e) => e['kind'] == 'adult').length} 次。'),
          const H2('每小时分析'),
          const Muted('守护服务开着时，每小时会把这一小时的汇总（只有类别和分钟数，没有屏幕内容）发给 AI，AI 给一句建议，并决定接下来松一点还是紧一点。'),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: analyzing ? null : _analyze, child: Text(analyzing ? '正在分析…' : '现在分析一次')),
          ...analyses.map((a) {
            final d = DateTime.fromMillisecondsSinceEpoch(a['t'] is int ? a['t'] as int : 0);
            const tight = {'loose': '放松一点', 'normal': '保持', 'strict': '收紧'};
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Box(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${pad2(d.hour)}:${pad2(d.minute)} · ${tight[a['tighten']] ?? '保持'}', style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                  Text('${a['summary'] ?? ''}'),
                  if ('${a['advice'] ?? ''}'.isNotEmpty) Muted('建议：${a['advice']}'),
                ]),
              ),
            );
          }),
        ],
        const H2('每周体检报告'),
        FilledButton(onPressed: busy ? null : _weekly, child: Text(busy ? 'AI 正在写报告…' : '生成本周体检报告')),
        if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kRed)),
        if (r != null) _reportCard(r),
      ]),
    );
  }

  Widget _reportCard(WeeklyReport r) {
    final d = DateTime.fromMillisecondsSinceEpoch(r.t);
    Widget list(String title, List<String> xs) => xs.isEmpty
        ? const SizedBox()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              ...xs.map((x) => Text('· $x')),
            ]),
          );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${r.score}', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: kRed, height: 1)),
            const SizedBox(width: 8),
            Expanded(child: Muted('${d.month}月${d.day}日生成')),
          ]),
          const SizedBox(height: 6),
          Text(r.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          list('做得好的', r.good),
          list('要注意的', r.bad),
          list('下周试试', r.advice),
        ]),
      ),
    );
  }
}
