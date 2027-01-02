// 复盘：每天晚上 2 分钟（今天做成了什么、卡在哪、明天第一件事），每周看一次目标的进度并调整计划。
import 'package:material_ui/material_ui.dart';

import '../ai/planner.dart';
import '../core/care.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import 'care.dart';
import 'common.dart';

const moodNames = ['', '很差', '不太好', '一般', '不错', '很好'];

class DayReviewPage extends StatefulWidget {
  final AppStore store;
  const DayReviewPage({super.key, required this.store});
  @override
  State<DayReviewPage> createState() => _DayReviewPageState();
}

class _DayReviewPageState extends State<DayReviewPage> {
  // 过了半夜还没睡，复盘的是刚过完的这一天
  final t = DateTime.now().hour < 5 ? addDays(todayStr(), -1) : todayStr();
  late final DayReview r = widget.store.reviewOf(t) ?? DayReview(date: t);
  late final did = TextEditingController(text: r.did);
  late final stuck = TextEditingController(text: r.stuck);
  late final next = TextEditingController(text: r.next);
  late int mood = r.mood;

  Future<void> _save() async {
    final s = widget.store;
    r
      ..did = did.text.trim()
      ..stuck = stuck.text.trim()
      ..next = next.text.trim()
      ..mood = mood;
    final put = await s.saveReview(r);
    if (!mounted) return;
    final say = careFor([r.did, r.stuck, r.next].join(' '));
    if (say != null) await showCare(context, say);
    if (!mounted) return;
    if (say != null) return Navigator.of(context).pop();
    toast(context, put != null ? '放进明天了：${put.time} ${put.title}' : '复盘好了。早点睡。');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final g = s.active;
    final tasks = g == null ? <TaskItem>[] : (s.dayOf(g, t)?.tasks ?? []);
    final habitsToday = s.habits.where((h) => !h.archived && h.on(t)).toList();
    final focus = s.focusLogs.where((f) => ymd(DateTime.fromMillisecondsSinceEpoch(f.t)) == t && f.kind == 'focus').fold(0, (a, f) => a + f.minutes);
    final ch = s.challengeLogOf(t);
    final past = s.reviews.where((x) => x.date != t).take(7).toList();
    return AskLeave(
      dirty: () => did.text.trim() != r.did || stuck.text.trim() != r.stuck || next.text.trim() != r.next,
      child: ScenePage(
        title: '今天的复盘',
        bottom: PrimaryButton('保存', onPressed: _save),
        children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('今天的数字', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('任务完成 ${tasks.where((k) => k.done).length}/${tasks.length}'),
              if (habitsToday.isNotEmpty) Text('习惯完成 ${habitsToday.where((h) => h.doneOn(t)).length}/${habitsToday.length}'),
              Text('专注 $focus 分钟'),
              if (ch != null) Text('小挑战：${ch.done ? '做到了' : (ch.skip ? '跳过了' : '还没做')}'),
            ]),
          ),
          const SectionLabel('今天做成了什么'),
          TextField(controller: did, maxLines: 2, decoration: const InputDecoration(hintText: '再小的事也算，比如：背完了 30 个单词')),
          const SectionLabel('卡在哪里'),
          TextField(controller: stuck, maxLines: 2, decoration: const InputDecoration(hintText: '比如：下午刷手机停不下来')),
          const SectionLabel('明天第一件事'),
          TextField(controller: next, decoration: const InputDecoration(hintText: '写具体：几点，做什么')),
          const SectionLabel('今天的心情'),
          Wrap(
              spacing: 8, runSpacing: 8,
              children: [1, 2, 3, 4, 5].map((v) => Pick(height: 44, label: Text(moodNames[v]), selected: mood == v, onSelected: (_) => setState(() => mood = v))).toList()),
          if (past.isNotEmpty) ...[
            const SectionLabel('最近的复盘'),
            GroupList(children: [
              for (final x in past)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: Muted('${mdCn(x.date)} · ${moodNames[x.mood.clamp(1, 5)]}${x.did.isEmpty ? '' : ' · 做成：${x.did}'}${x.stuck.isEmpty ? '' : ' · 卡住：${x.stuck}'}'),
                  ),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// 目标复盘：每周的完成率、最近卡住的地方，写下复盘后让 AI 调整后面的安排
class GoalReviewPage extends StatefulWidget {
  final AppStore store;
  final Goal goal;
  const GoalReviewPage({super.key, required this.store, required this.goal});
  @override
  State<GoalReviewPage> createState() => _GoalReviewPageState();
}

class _GoalReviewPageState extends State<GoalReviewPage> {
  final text = TextEditingController();
  bool busy = false;

  Future<void> _adjust() async {
    final s = widget.store, g = widget.goal;
    if (careFor(text.text) case final say?) return showCare(context, say);
    // 每天复盘里写的「卡在哪」只给他自己看，不发给云端；想让 AI 知道，写在这一页的框里
    final extra = '【目标复盘】${text.text.trim().isEmpty ? '没写' : text.text.trim()}';
    setState(() => busy = true);
    try {
      final r = await Planner.rollNext(s, g, extra);
      if (text.text.trim().isNotEmpty) {
        s.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'goalReview', text: text.text.trim()));
      }
      await s.save();
      if (mounted) toast(context, r.message);
      text.clear();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store, g = widget.goal;
    final t = todayStr();
    final start = g.plan?.start ?? ymd(DateTime.fromMillisecondsSinceEpoch(g.created));
    final weeks = <Widget>[];
    final nWeeks = (daysBetween(start, t) ~/ 7) + 1;
    for (var w = 0; w < nWeeks && w < 26; w++) {
      var total = 0, done = 0;
      for (var i = 0; i < 7; i++) {
        final d = addDays(start, w * 7 + i);
        if (d.compareTo(t) > 0) break;
        final ts = s.dayOf(g, d)?.tasks ?? [];
        total += ts.length;
        done += ts.where((k) => k.done).length;
      }
      final wp = (g.plan?.weeks.length ?? 0) > w ? g.plan!.weeks[w] : null;
      weeks.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          BarRow(label: '第${w + 1}周', ratio: total == 0 ? 0 : done / total, value: total == 0 ? '没任务' : '${(done * 100 / total).round()}%'),
          if (wp != null && wp.target.isNotEmpty) Builder(builder: (c) => Padding(padding: EdgeInsets.only(left: barLabelWidth(c)), child: Muted('目标：${wp.target}'))),
        ]),
      ));
    }
    final past = s.notes.where((n) => n.kind == 'goalReview').take(5).toList();
    return ScenePage(
      title: '目标复盘',
      line: g.title,
      children: [
        const Glass(child: Muted('每周看 5 分钟。卡住的地方：任务变小、换时间或换方法。')),
        const SectionLabel('每周的完成率'),
        Glass(child: Column(children: weeks)),
        if (s.reviews.any((r) => r.stuck.isNotEmpty)) ...[
          const SectionLabel('最近卡住的地方'),
          ...s.reviews.take(7).where((r) => r.stuck.isNotEmpty).map((r) => Muted('${mdCn(r.date)}：${r.stuck}')),
        ],
        const SectionLabel('写下这周的复盘'),
        TextField(controller: text, maxLines: 4, decoration: const InputDecoration(hintText: '比如：晚上太累，想把背单词挪到早上')),
        const SizedBox(height: 12),
        PrimaryButton(busy ? 'AI 正在调整…' : '让 AI 调整安排', onPressed: busy ? null : _adjust),
        if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kAccent)),
        if (past.isNotEmpty) ...[
          const SectionLabel('以前的复盘'),
          ...past.map((n) {
            final d = DateTime.fromMillisecondsSinceEpoch(n.t);
            return Padding(padding: const EdgeInsets.only(bottom: 8), child: Muted('${d.month}月${d.day}日：${n.text}'));
          }),
        ],
      ],
    );
  }
}
