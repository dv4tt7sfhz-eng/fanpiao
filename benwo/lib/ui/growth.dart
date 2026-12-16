// 「成长」页：升维发展不擅长的一面。
// 大五人格找短板 → 每日小挑战 → 2~3 个月重测；再加三项大脑练习：留白（无聊耐受）、阅读阶梯（深度阅读）、见面（线下社交）。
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
import 'share_card.dart';
import 'urge.dart';

/// 今天的小挑战卡片（今天页和成长页都用）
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
    final t = todayStr();
    if (s.trait.isEmpty) {
      return Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('每日小挑战', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('先做一次大五人格测试（5 分钟），找到你最不擅长的一面，每天给你一个小挑战。'),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BigFiveTestPage(store: s))), child: const Text('开始测试')),
        ]),
      );
    }
    final log = s.challengeLogOf(t);
    final c = log != null ? (challengeById(log.id) ?? s.challengeFor(t)) : s.challengeFor(t);
    if (c == null) return const SizedBox();
    final done = log != null && log.id == c.id && log.done;
    final skipped = log != null && log.id == c.id && log.skip;
    final tr = bfTraits[c.trait]!;
    return Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('今天的小挑战 · ${tr.short} · 第${c.level}级', style: const TextStyle(fontWeight: FontWeight.w700))),
          Text('已完成 ${s.challengesDone}', style: const TextStyle(color: kRed, fontSize: 13)),
        ]),
        const SizedBox(height: 6),
        Text(c.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, decoration: done ? TextDecoration.lineThrough : null)),
        const SizedBox(height: 4),
        Text(c.how),
        const SizedBox(height: 4),
        Muted('为什么：${c.why}'),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: done ? kRed : Theme.of(context).colorScheme.onSurface),
            onPressed: () async {
              await s.setChallenge(t, c, done: !done, skip: false);
              if (!done && context.mounted) toast(context, '做到了！每一次小小的主动，都在改变你的大脑。');
            },
            child: Text(done ? '已做到' : '做到了'),
          ),
          if (!done)
            OutlinedButton(
                onPressed: () async {
                  swaps++;
                  final n = s.challengeFor(t, skip: swaps);
                  if (n != null && n.id != c.id) await s.setChallenge(t, n);
                },
                child: const Text('换一个')),
          if (!done) TextButton(onPressed: () => s.setChallenge(t, c, skip: !skipped), child: Text(skipped ? '撤销跳过' : '今天跳过')),
        ]),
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
    final r = s.lastBigFive;
    final w = s.weekStats();
    final readTotal = s.notes.where((n) => n.kind == 'read').fold(0, (a, n) => a + n.minutes);
    final ladder = readTotal < 60 ? 1 : (readTotal < 300 ? 2 : (readTotal < 900 ? 3 : 4));
    final due = s.retestDue;
    return ListView(padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 40), children: [
      const Text('成长', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      const Muted('发展你不擅长的那一面。每天一点点，大脑会慢慢改变。'),
      const H2('我的大五人格'),
      if (r == null)
        Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('还没有测过。50 道题、5 分钟，找到你最不擅长的一面。'),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => _go(context, BigFiveTestPage(store: s)), child: const Text('开始测试')),
          ]),
        )
      else
        InkWell(
          onTap: () => _go(context, BigFiveResultPage(store: s)),
          borderRadius: BorderRadius.circular(16),
          child: Box(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ...bfOrder.map((k) => BarRow(
                  label: bfTraits[k]!.name, ratio: (r.scores[k] ?? 0) / 100, value: '${r.scores[k] ?? 0}', color: k == s.trait ? kRed : kNeutral)),
              const SizedBox(height: 6),
              Text('正在练：${bfTraits[s.trait]?.short ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, color: kRed)),
              Muted(due.isEmpty ? '' : (todayStr().compareTo(due) >= 0 ? '可以重测了！点这里看看。' : '${mdCn(due)} 可以重测，看看有没有变化。')),
            ]),
          ),
        ),
      const H2('每日小挑战'),
      ChallengeCard(store: s),
      const H2('三项大脑练习'),
      _practice(context, '留白时间', '练「无聊耐受」：什么都不做，让大脑自己转一转。', '这周 ${w['blankMin']} 分钟', () => _go(context, PracticePage(store: s, mode: 'blank'))),
      _practice(context, '阅读阶梯', '练「深度阅读」：从短文到整本书，一级一级往上走。现在第 $ladder 级。', '这周 ${w['readMin']} 分钟',
          () => _go(context, PracticePage(store: s, mode: 'read'))),
      _practice(context, '见面模式', '练「线下社交」：和人见面时把手机锁起来。', '这周 ${w['meetMin']} 分钟', () => _go(context, MeetPage(store: s))),
      _practice(context, '找人聊天', '想刷手机的时候，换成联系一个真人。', '这周 ${w['talkCount']} 次', () => _go(context, PeoplePage(store: s))),
      _practice(context, '冲动冲浪', '想看色情内容、想刷手机的冲动上来时：不硬压、不跟着做，看着它 3 分钟退下去。', '这周 ${w['urgeCount']} 次',
          () => _go(context, UrgePage(store: s))),
      _practice(context, '专注分享卡', '把今天和这周的专注做成一张图，存到相册、发给朋友。', '', () => _go(context, ShareCardPage(store: s))),
      const H2('成就'),
      _badges(context),
      const H2('脑科学 1000 条'),
      _practice(context, '脑科学小知识', '注意力、习惯、睡眠、情绪、学习方法……每条都有原理和做法，标了证据强弱。', '', () => _go(context, const LibraryPage())),
    ]);
  }

  Widget _badges(BuildContext context) {
    final s = store;
    final t = todayStr();
    final focusDone = s.focusLogs.where((f) => f.kind == 'focus' && f.completed).length;
    final focusMin = s.focusLogs.where((f) => f.kind == 'focus').fold(0, (a, f) => a + f.minutes);
    final meets = s.focusLogs.where((f) => f.kind == 'meet').length;
    final best = s.habits.fold(0, (a, h) => h.best(t) > a ? h.best(t) : a);
    final most = s.habits.fold(0, (a, h) => h.done.length > a ? h.done.length : a);
    int notes(String k) => s.notes.where((n) => n.kind == k).fold(0, (a, n) => a + n.minutes);
    final list = <(String, String, bool)>[
      ('迈出第一步', '完成第一次专注', focusDone >= 1),
      ('专注达人', '完成 10 次专注', focusDone >= 10),
      ('深度工作者', '专注累计 10 小时', focusMin >= 600),
      ('坚持 7 天', '一个习惯连续 7 天', best >= 7),
      ('21 天自律', '一个习惯连续 21 天', best >= 21),
      ('习惯成自然', '一个习惯打卡满 66 天', most >= 66),
      ('勇敢一点', '完成 10 个小挑战', s.challengesDone >= 10),
      ('升维进行中', '完成 30 个小挑战', s.challengesDone >= 30),
      ('见面的人', '用 3 次见面模式', meets >= 3),
      ('留白者', '留白累计 60 分钟', notes('blank') >= 60),
      ('读书人', '阅读累计 10 小时', notes('read') >= 600),
      ('复盘 7 天', '写了 7 天复盘', s.reviews.length >= 7),
      ('认识自己', '完成大五人格测试', s.bigFive.isNotEmpty),
      ('看见变化', '重测一次大五人格', s.bigFive.length >= 2),
    ];
    final got = list.where((x) => x.$3).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Muted('已经拿到 $got / ${list.length} 个。'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: list
            .map((x) => Container(
                  width: 150,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: x.$3 ? kRed.withValues(alpha: 0.12) : cardColor(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(x.$3 ? Icons.emoji_events : Icons.lock_outline, color: x.$3 ? kRed : kNeutral, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.$1, style: TextStyle(fontWeight: FontWeight.w700, color: x.$3 ? null : kNeutral)),
                        Text(x.$2, style: const TextStyle(fontSize: 11)),
                      ]),
                    ),
                  ]),
                ))
            .toList(),
      ),
    ]);
  }

  Widget _practice(BuildContext context, String title, String desc, String stat, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Box(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Muted(desc),
                ]),
              ),
              if (stat.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: Text(stat, style: const TextStyle(color: kRed, fontSize: 13))),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      );
}
