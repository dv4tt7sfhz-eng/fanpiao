// 大五人格测试（50 题，大约 5 分钟）和结果。
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../data/bigfive.dart';
import 'common.dart';

class BigFiveTestPage extends StatefulWidget {
  final AppStore store;
  const BigFiveTestPage({super.key, required this.store});
  @override
  State<BigFiveTestPage> createState() => _BigFiveTestPageState();
}

class _BigFiveTestPageState extends State<BigFiveTestPage> {
  final answers = List<int>.filled(bfItems.length, 0);
  int i = 0;
  bool started = false;

  Future<void> _answer(int v) async {
    setState(() => answers[i] = v);
    await Future.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    if (i < bfItems.length - 1) {
      setState(() => i++);
      return;
    }
    final s = widget.store;
    final r = BigFiveResult(t: DateTime.now().millisecondsSinceEpoch, scores: bfScore(answers));
    s.bigFive.insert(0, r);
    if (s.growthTrait.isEmpty) s.growthTrait = bfWeakest(r.scores);
    await s.save();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BigFiveResultPage(store: s)));
  }

  @override
  Widget build(BuildContext context) {
    if (!started) {
      return ScenePage(
        key: const ValueKey('intro'),
        scene: 'mine',
        title: '大五人格测试',
        line: '先认识自己，再发展自己',
        bottom: PrimaryButton('开始', onPressed: () => setState(() => started = true)),
        children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('大五人格是心理学里研究得最多、最可靠的人格模型。它从五个方面描述一个人：'),
              const SizedBox(height: 8),
              ...bfOrder.map((k) => Text('· ${bfTraits[k]!.name}：${bfTraits[k]!.short}')),
              const SizedBox(height: 12),
              const Text('五个方面没有好坏，只是不同。「本我」会帮你找到最不擅长的那一面，每天用一个小挑战慢慢练，2~3 个月后再测一次，看看变化。'),
            ]),
          ),
          const SizedBox(height: 12),
          const Muted('一共 50 题，大约 5 分钟。按你平时真实的样子选，不要按你希望的样子选。题目来自公开的国际人格题库（IPIP），结果只存在你的手机里。'),
        ],
      );
    }
    final it = bfItems[i];
    return ScenePage(
      key: const ValueKey('question'),
      scene: 'mine',
      title: '第 ${i + 1} / ${bfItems.length} 题',
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: (i + 1) / bfItems.length, minHeight: 6, color: kAccent, backgroundColor: kAccent.withValues(alpha: 0.12)),
        ),
        const SizedBox(height: 20),
        Text(it.text, style: Tx.title2.copyWith(color: Bw.of(context).ink)),
        const SizedBox(height: 18),
        ...List.generate(5, (k) {
          final v = k + 1;
          final sel = answers[i] == v;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: sel ? PrimaryButton(bfAnswers[k], height: 50, onPressed: () => _answer(v)) : GlassButton(bfAnswers[k], onPressed: () => _answer(v)),
          );
        }),
        if (i > 0) TextButton(onPressed: () => setState(() => i--), child: const Text('上一题')),
      ],
    );
  }
}

class BigFiveResultPage extends StatelessWidget {
  final AppStore store;
  const BigFiveResultPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final r = store.lastBigFive;
        if (r == null) return const ScenePage(scene: 'mine', title: '我的大五人格', line: '还没有测过', children: []);
        final prev = store.bigFive.length > 1 ? store.bigFive[1] : null;
        final weak = bfWeakest(r.scores);
        final d = DateTime.fromMillisecondsSinceEpoch(r.t);
        final c = Bw.of(context);
        return ScenePage(
          scene: 'mine',
          title: '我的大五人格',
          line: '${d.year}年${d.month}月${d.day}日测的。',
          children: [
            if (prev != null) ...[const Muted('灰色的小字是上一次的分数。'), const SizedBox(height: 10)],
            Glass(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
              child: Column(children: [
                ...bfOrder.map((k) {
                  final t = bfTraits[k]!;
                  final v = r.scores[k] ?? 50;
                  final p = prev?.scores[k];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${t.name} · ${t.short}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                        Text('$v', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: kAccent)),
                        if (p != null) Text('  上次 $p', style: TextStyle(color: c.ink2, fontSize: 12)),
                      ]),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: v / 100, minHeight: 10, color: k == weak ? kAccent : kNeutral, backgroundColor: kNeutral.withValues(alpha: 0.15)),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(width: double.infinity, child: Muted('${bfLevel(v)}：${v >= 50 ? t.high : t.low}')),
                    ]),
                  );
                }),
              ]),
            ),
            const SectionLabel('你最不擅长的一面'),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${bfTraits[weak]!.name}（${bfTraits[weak]!.short}）', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kAccent)),
                const SizedBox(height: 6),
                Text(bfTraits[weak]!.why),
                const SizedBox(height: 6),
                Text('怎么练：${bfTraits[weak]!.grow}'),
              ]),
            ),
            const SectionLabel('想发展哪一面？'),
            const Muted('默认是分数最低的那一面，你也可以自己选。每天的小挑战会按这一面来出。'),
            const SizedBox(height: 8),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: bfOrder
                    .map((k) => ChoiceChip(
                        label: Text(bfTraits[k]!.short),
                        selected: store.trait == k,
                        onSelected: (_) async {
                          store.growthTrait = k;
                          await store.save();
                        }))
                    .toList()),
            const SectionLabel('什么时候重测'),
            Muted('人格不是固定的，坚持练习几个月会慢慢变化。建议 ${store.retestDays ~/ 30} 个月后重测，也就是 ${mdCn(store.retestDue)} 左右，到时候会提醒你。'),
            const SizedBox(height: 8),
            Wrap(
                spacing: 8,
                children: [60, 90]
                    .map((n) => ChoiceChip(
                        label: Text('${n ~/ 30} 个月后'),
                        selected: store.retestDays == n,
                        onSelected: (_) async {
                          store.retestDays = n;
                          await store.save();
                        }))
                    .toList()),
            const SizedBox(height: 20),
            GlassButton('重新测一次', onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BigFiveTestPage(store: store)))),
          ],
        );
      },
    );
  }
}
