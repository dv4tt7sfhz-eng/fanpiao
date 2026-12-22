// 「大五人格和小挑战」页。
// 大五人格找短板 → 每日小挑战 → 2~3 个月重测；再加三项大脑练习：留白（无聊耐受）、阅读阶梯（深度阅读）、见面（线下社交）。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../data/bigfive.dart';
import '../data/challenges.dart';
import 'bigfive_page.dart';
import 'common.dart';
import 'library.dart';
import 'lock_pages.dart';
import 'people.dart';
import 'practice.dart';
import 'urge.dart';

/// 今天的小挑战卡片（成长页用）
class ChallengeCard extends StatefulWidget {
  final AppStore store;
  const ChallengeCard({super.key, required this.store});
  @override
  State<ChallengeCard> createState() => _ChallengeCardState();
}

class _ChallengeCardState extends State<ChallengeCard> {
  int swaps = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final cc = Bw.of(context);
    final t = todayStr();
    if (s.trait.isEmpty) {
      return Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(CupertinoIcons.scope, color: kAccent, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text('每日小挑战', style: Tx.headline.copyWith(color: cc.ink))),
          ]),
          const SizedBox(height: 8),
          Text('先做一次大五人格测试（5 分钟），找到你最不擅长的一面，每天给你一个小挑战。', style: Tx.callout.copyWith(color: cc.ink2)),
          const SizedBox(height: 12),
          PrimaryButton('开始测试', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BigFiveTestPage(store: s)))),
        ]),
      );
    }
    final log = s.challengeLogOf(t);
    final c = log != null ? (challengeById(log.id) ?? s.challengeFor(t)) : s.challengeFor(t);
    if (c == null) return const SizedBox();
    final done = log != null && log.id == c.id && log.done;
    final skipped = log != null && log.id == c.id && log.skip;
    final tr = bfTraits[c.trait]!;
    return Glass(
      tint: done ? kGood : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(CupertinoIcons.scope, color: kAccent, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${tr.short} · 第${c.level}级', style: Tx.footnote.copyWith(color: kAccent, fontWeight: FontWeight.w700)),
            ]),
          ),
          if (done) const Pill('做到了', icon: Icons.check_rounded, color: kGood, filled: true),
        ]),
        const SizedBox(height: 12),
        Text(c.title, style: Tx.title3.copyWith(color: done ? cc.ink2 : cc.ink, fontWeight: FontWeight.w700, decoration: done ? TextDecoration.lineThrough : null)),
        const SizedBox(height: 6),
        Text(c.how, style: Tx.callout.copyWith(color: cc.ink)),
        const SizedBox(height: 6),
        Text('为什么：${c.why}', style: Tx.footnote.copyWith(color: cc.ink2)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: done
                ? GlassButton('已做到（撤销）', color: kGood, onPressed: () => s.setChallenge(t, c, done: false, skip: false))
                : PrimaryButton('做到了', icon: Icons.check_rounded, onPressed: () async {
                    await s.setChallenge(t, c, done: true, skip: false);
                    if (context.mounted) toast(context, '记下了。');
                  }),
          ),
          if (!done) ...[
            const SizedBox(width: 10),
            Expanded(
              child: GlassButton('换一个', onPressed: () async {
                swaps++;
                final n = s.challengeFor(t, skip: swaps);
                if (n != null && n.id != c.id) await s.setChallenge(t, n);
              }),
            ),
          ],
        ]),
        if (!done)
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () => s.setChallenge(t, c, skip: !skipped),
              child: Text(skipped ? '撤销跳过' : '今天跳过', style: TextStyle(color: cc.ink2)),
            ),
          ),
      ]),
    );
  }
}

class GrowthPage extends StatelessWidget {
  final AppStore store;
  const GrowthPage({super.key, required this.store});

  void _go(BuildContext c, Widget p) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => p));

  @override
  Widget build(BuildContext context) {
    final s = store;
    final c = Bw.of(context);
    final r = s.lastBigFive;
    final w = s.weekStats();
    final readTotal = s.notes.where((n) => n.kind == 'read').fold(0, (a, n) => a + n.minutes);
    final ladder = readTotal < 60 ? 1 : (readTotal < 300 ? 2 : (readTotal < 900 ? 3 : 4));
    final due = s.retestDue;
    Widget practice(IconData icon, String title, String sub, String stat, Widget page) => Expanded(
          child: Glass(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            onTap: () => _go(context, page),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: kAccent, size: 26),
                const SizedBox(width: 6),
                Expanded(child: Text(stat, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: kAccent))),
              ]),
              const SizedBox(height: 10),
              Text(title, style: Tx.headline.copyWith(color: c.ink)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: c.ink2, height: 1.35)),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('大五人格和小挑战')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        const SectionLabel('我的大五人格', top: 10),
        if (r == null)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('还没有测过。50 道题、5 分钟，找到你最不擅长的一面。', style: Tx.callout.copyWith(color: c.ink)),
              const SizedBox(height: 12),
              PrimaryButton('开始测试', onPressed: () => _go(context, BigFiveTestPage(store: s))),
            ]),
          )
        else
          Glass(
            onTap: () => _go(context, BigFiveResultPage(store: s)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ...bfOrder.map((k) => BarRow(
                  label: bfTraits[k]!.name, ratio: (r.scores[k] ?? 0) / 100, value: '${r.scores[k] ?? 0}', color: k == s.trait ? kAccent : kNeutral)),
              const SizedBox(height: 10),
              Row(children: [
                Pill('正在练：${bfTraits[s.trait]?.short ?? ''}', icon: Icons.fitness_center_rounded, color: kAccent, filled: true),
                const Spacer(),
                Icon(Icons.chevron_right_rounded, color: c.ink3),
              ]),
              if (due.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(todayStr().compareTo(due) >= 0 ? '可以重测了，点这里看看。' : '${mdCn(due)} 可以重测，看看有没有变化。',
                      style: Tx.footnote.copyWith(color: c.ink2)),
                ),
            ]),
          ),
        const SectionLabel('每日小挑战'),
        ChallengeCard(store: s),
        const SectionLabel('大脑练习'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          practice(CupertinoIcons.circle, '留白时间', '练「无聊耐受」：什么都不做，让大脑自己转一转。', '这周 ${w['blankMin']} 分', PracticePage(store: s, mode: 'blank')),
          const SizedBox(width: R.gap),
          practice(CupertinoIcons.book, '阅读阶梯', '练「深度阅读」：从短文到整本书。现在第 $ladder 级。', '这周 ${w['readMin']} 分', PracticePage(store: s, mode: 'read')),
        ]),
        const SizedBox(height: R.gap),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          practice(CupertinoIcons.person_2, '见面模式', '练「线下社交」：和人见面时把手机锁起来。', '这周 ${w['meetMin']} 分', MeetPage(store: s)),
          const SizedBox(width: R.gap),
          practice(CupertinoIcons.chat_bubble_2, '找人聊天', '想刷手机的时候，换成联系一个真人。', '这周 ${w['talkCount']} 次', PeoplePage(store: s)),
        ]),
        const SizedBox(height: R.gap),
        GroupList(children: [
          GroupRow(
            leading: const Icon(CupertinoIcons.wind, color: kAccent),
            title: '冲动冲浪',
            subtitle: '冲动上来时：不硬压、不跟着做，看着它 3 分钟退下去。',
            value: '这周 ${w['urgeCount']} 次',
            onTap: () => _go(context, UrgePage(store: s)),
          ),
        ]),
        const SectionLabel('脑科学 1000 条'),
        GroupList(children: [
          GroupRow(
            leading: const Icon(CupertinoIcons.lightbulb, color: kAccent),
            title: '脑科学小知识',
            subtitle: '注意力、习惯、睡眠、情绪、学习方法……每条都有原理和做法，标了证据强弱。',
            onTap: () => _go(context, const LibraryPage()),
          ),
        ]),
        ]),
      ),
    );
  }
}
