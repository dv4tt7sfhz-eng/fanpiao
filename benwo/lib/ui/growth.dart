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
    final cc = Bw.of(context);
    final t = todayStr();
    if (s.trait.isEmpty) {
      return Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon3D('icon_target', fallback: Icons.track_changes_rounded, size: 44),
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
          const Icon3D('icon_target', fallback: Icons.track_changes_rounded, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${tr.short} · 第${c.level}级', style: Tx.footnote.copyWith(color: kRed, fontWeight: FontWeight.w700)),
              Text('已完成 ${s.challengesDone} 个', style: Tx.caption.copyWith(color: cc.ink3)),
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
                    if (context.mounted) toast(context, '做到了！每一次小小的主动，都在改变你的大脑。');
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

  /// 14 个成就：(名字, 怎么拿, 拿到没有, 3D 徽章图, 图没到时的图标)
  List<(String, String, bool, String, IconData)> _achievements() {
    final s = store;
    final t = todayStr();
    final focusDone = s.focusLogs.where((f) => f.kind == 'focus' && f.completed).length;
    final focusMin = s.focusLogs.where((f) => f.kind == 'focus').fold(0, (a, f) => a + f.minutes);
    final meets = s.focusLogs.where((f) => f.kind == 'meet').length;
    final best = s.habits.fold(0, (a, h) => h.best(t) > a ? h.best(t) : a);
    final most = s.habits.fold(0, (a, h) => h.done.length > a ? h.done.length : a);
    int notes(String k) => s.notes.where((n) => n.kind == k).fold(0, (a, n) => a + n.minutes);
    return [
      ('迈出第一步', '完成第一次专注', focusDone >= 1, 'badge_first_step', Icons.arrow_forward_rounded),
      ('专注达人', '完成 10 次专注', focusDone >= 10, 'badge_focus_10', Icons.blur_on_rounded),
      ('深度工作者', '专注累计 10 小时', focusMin >= 600, 'badge_deep_work', Icons.layers_rounded),
      ('坚持 7 天', '一个习惯连续 7 天', best >= 7, 'badge_habit_7', Icons.local_fire_department_rounded),
      ('21 天自律', '一个习惯连续 21 天', best >= 21, 'badge_habit_21', Icons.eco_rounded),
      ('习惯成自然', '一个习惯打卡满 66 天', most >= 66, 'badge_habit_66', Icons.all_inclusive_rounded),
      ('勇敢一点', '完成 10 个小挑战', s.challengesDone >= 10, 'badge_brave', Icons.landscape_rounded),
      ('升维进行中', '完成 30 个小挑战', s.challengesDone >= 30, 'badge_levelup', Icons.stairs_rounded),
      ('见面的人', '用 3 次见面模式', meets >= 3, 'badge_meet', Icons.coffee_rounded),
      ('留白者', '留白累计 60 分钟', notes('blank') >= 60, 'badge_blank', Icons.spa_rounded),
      ('读书人', '阅读累计 10 小时', notes('read') >= 600, 'badge_reader', Icons.menu_book_rounded),
      ('复盘 7 天', '写了 7 天复盘', s.reviews.length >= 7, 'badge_review', Icons.edit_rounded),
      ('认识自己', '完成大五人格测试', s.bigFive.isNotEmpty, 'badge_know_self', Icons.face_rounded),
      ('看见变化', '重测一次大五人格', s.bigFive.length >= 2, 'badge_change', Icons.trending_up_rounded),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    final c = Bw.of(context);
    final r = s.lastBigFive;
    final w = s.weekStats();
    final readTotal = s.notes.where((n) => n.kind == 'read').fold(0, (a, n) => a + n.minutes);
    final ladder = readTotal < 60 ? 1 : (readTotal < 300 ? 2 : (readTotal < 900 ? 3 : 4));
    final due = s.retestDue;
    final list = _achievements();
    final got = list.where((x) => x.$3).length;
    final stage = got >= 9 ? 3 : (got >= 4 ? 2 : 1);
    Widget practice(String icon, IconData fb, String title, String sub, String stat, Widget page) => Expanded(
          child: Glass(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            onTap: () => _go(context, page),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon3D(icon, fallback: fb, size: 44),
                const SizedBox(width: 6),
                Expanded(child: Text(stat, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: kRed))),
              ]),
              const SizedBox(height: 10),
              Text(title, style: Tx.headline.copyWith(color: c.ink)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: c.ink2, height: 1.35)),
            ]),
          ),
        );
    return TabPage(
      overline: '发展你不擅长的那一面',
      title: '成长',
      hero: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Hero3D('growth_$stage', size: 160, glow: kGood, fallback: const GlassToken(icon: Icons.spa_rounded, size: 100, color: kGood)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('每天一点点，\n大脑会慢慢改变。', style: Tx.title3.copyWith(color: c.ink, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('成就 $got/${list.length}', icon: Icons.emoji_events_rounded, color: kRed, filled: true),
                Pill('小挑战 ${s.challengesDone}', icon: Icons.bolt_rounded),
              ]),
            ]),
          ),
        ]),
      ),
      children: [
        const SectionLabel('我的大五人格', top: 22),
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
                  label: bfTraits[k]!.name, ratio: (r.scores[k] ?? 0) / 100, value: '${r.scores[k] ?? 0}', color: k == s.trait ? kRed : kNeutral)),
              const SizedBox(height: 10),
              Row(children: [
                Pill('正在练：${bfTraits[s.trait]?.short ?? ''}', icon: Icons.fitness_center_rounded, color: kRed, filled: true),
                const Spacer(),
                Icon(Icons.chevron_right_rounded, color: c.ink3),
              ]),
              if (due.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(todayStr().compareTo(due) >= 0 ? '可以重测了！点这里看看。' : '${mdCn(due)} 可以重测，看看有没有变化。',
                      style: Tx.footnote.copyWith(color: c.ink2)),
                ),
            ]),
          ),
        const SectionLabel('每日小挑战'),
        ChallengeCard(store: s),
        const SectionLabel('大脑练习'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          practice('icon_stones', Icons.spa_rounded, '留白时间', '练「无聊耐受」：什么都不做，让大脑自己转一转。', '这周 ${w['blankMin']} 分', PracticePage(store: s, mode: 'blank')),
          const SizedBox(width: R.gap),
          practice('icon_book', Icons.menu_book_rounded, '阅读阶梯', '练「深度阅读」：从短文到整本书。现在第 $ladder 级。', '这周 ${w['readMin']} 分', PracticePage(store: s, mode: 'read')),
        ]),
        const SizedBox(height: R.gap),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          practice('icon_cups', Icons.coffee_rounded, '见面模式', '练「线下社交」：和人见面时把手机锁起来。', '这周 ${w['meetMin']} 分', MeetPage(store: s)),
          const SizedBox(width: R.gap),
          practice('icon_bubbles', Icons.forum_rounded, '找人聊天', '想刷手机的时候，换成联系一个真人。', '这周 ${w['talkCount']} 次', PeoplePage(store: s)),
        ]),
        const SizedBox(height: R.gap),
        GroupList(children: [
          GroupRow(
            leading: const Icon3D('icon_wave', fallback: Icons.waves_rounded, size: 38),
            title: '冲动冲浪',
            subtitle: '冲动上来时：不硬压、不跟着做，看着它 3 分钟退下去。',
            value: '这周 ${w['urgeCount']} 次',
            onTap: () => _go(context, UrgePage(store: s)),
          ),
          GroupRow(
            leading: const Icon3D('icon_share', fallback: Icons.ios_share_rounded, size: 38),
            title: '专注分享卡',
            subtitle: '把今天和这周的专注做成一张图，存到相册、发给朋友。',
            onTap: () => _go(context, ShareCardPage(store: s)),
          ),
        ]),
        SectionLabel('成就', action: '$got / ${list.length}'),
        _badges(context, list),
        const SectionLabel('脑科学 1000 条'),
        GroupList(children: [
          GroupRow(
            leading: const Icon3D('icon_brain', fallback: Icons.psychology_rounded, size: 38),
            title: '脑科学小知识',
            subtitle: '注意力、习惯、睡眠、情绪、学习方法……每条都有原理和做法，标了证据强弱。',
            onTap: () => _go(context, const LibraryPage()),
          ),
        ]),
      ],
    );
  }

  Widget _badges(BuildContext context, List<(String, String, bool, String, IconData)> list) {
    final c = Bw.of(context);
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - R.gap * 2) / 3;
      return Wrap(
        spacing: R.gap,
        runSpacing: R.gap,
        children: list.map((x) {
          Widget img = Image.asset(
            'assets/3d/icons/${x.$4}.webp',
            width: 72,
            height: 72,
            errorBuilder: (_, _, _) => GlassToken(icon: x.$5, size: 62, color: x.$3 ? kRed : kNeutral),
          );
          if (!x.$3) {
            img = Opacity(
              opacity: 0.45,
              child: ColorFiltered(
                colorFilter: const ColorFilter.matrix([
                  0.33, 0.33, 0.33, 0, 0, //
                  0.33, 0.33, 0.33, 0, 0, //
                  0.33, 0.33, 0.33, 0, 0, //
                  0, 0, 0, 1, 0,
                ]),
                child: img,
              ),
            );
          }
          return SizedBox(
            width: w,
            child: Glass(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
              child: Column(children: [
                Stack(clipBehavior: Clip.none, children: [
                  img,
                  if (!x.$3) Positioned(right: -2, bottom: -2, child: Icon(Icons.lock_rounded, size: 18, color: c.ink3)),
                ]),
                const SizedBox(height: 8),
                Text(x.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tx.footnote.copyWith(color: x.$3 ? c.ink : c.ink2, fontWeight: FontWeight.w700)),
                Text(x.$2, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: c.ink3, fontSize: 11)),
              ]),
            ),
          );
        }).toList(),
      );
    });
  }
}
