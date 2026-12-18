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
      return Tinted(color: Ac.mint, child: Scaffold(
        appBar: AppBar(title: const Text('大五人格测试')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
          const Text('先认识自己，再发展自己', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          const Text('大五人格是心理学里研究得最多、最可靠的人格模型。它从五个方面描述一个人：'),
          const SizedBox(height: 8),
          ...bfOrder.map((k) => Text('· ${bfTraits[k]!.name}：${bfTraits[k]!.short}')),
          const SizedBox(height: 12),
          const Text('五个方面没有好坏，只是不同。「本我」会帮你找到最不擅长的那一面，每天用一个小挑战慢慢练，2~3 个月后再测一次，看看变化。'),
          const SizedBox(height: 12),
          const Muted('一共 50 题，大约 5 分钟。按你平时真实的样子选，不要按你希望的样子选。题目来自公开的国际人格题库（IPIP），结果只存在你的手机里。'),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => setState(() => started = true), child: const Text('开始')),
        ]),
      ));
    }
    final it = bfItems[i];
    return Tinted(color: Ac.mint, child: Scaffold(
      appBar: AppBar(title: Text('第 ${i + 1} / ${bfItems.length} 题')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: (i + 1) / bfItems.length, minHeight: 8, color: Ac.mint, backgroundColor: Ac.mint.withValues(alpha: 0.12)),
        ),
        const SizedBox(height: 40),
        Text(it.text, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 30),
        ...List.generate(5, (k) {
          final v = k + 1;
          final sel = answers[i] == v;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: sel
                ? FilledButton(onPressed: () => _answer(v), child: Text(bfAnswers[k]))
                : OutlinedButton(onPressed: () => _answer(v), child: Text(bfAnswers[k])),
          );
        }),
        const SizedBox(height: 10),
        if (i > 0) TextButton(onPressed: () => setState(() => i--), child: const Text('上一题')),
      ]),
    ));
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
        if (r == null) return Tinted(color: Ac.mint, child: Scaffold(appBar: AppBar(), body: const Center(child: Text('还没有测过'))));
        final prev = store.bigFive.length > 1 ? store.bigFive[1] : null;
        final weak = bfWeakest(r.scores);
        final d = DateTime.fromMillisecondsSinceEpoch(r.t);
        return Tinted(color: Ac.mint, child: Scaffold(
          appBar: AppBar(title: const Text('我的大五人格')),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
            Muted('${d.year}年${d.month}月${d.day}日测的。${prev != null ? '灰色的小字是上一次的分数。' : ''}'),
            const SizedBox(height: 12),
            ...bfOrder.map((k) {
              final t = bfTraits[k]!;
              final v = r.scores[k] ?? 50;
              final p = prev?.scores[k];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${t.name} · ${t.short}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    Text('$v', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Ac.mint)),
                    if (p != null) Text('  上次 $p', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: v / 100, minHeight: 10, color: k == weak ? Ac.mint : kNeutral, backgroundColor: kNeutral.withValues(alpha: 0.15)),
                  ),
                  const SizedBox(height: 4),
                  Muted('${bfLevel(v)}：${v >= 50 ? t.high : t.low}'),
                ]),
              );
            }),
            const H2('你最不擅长的一面'),
            Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${bfTraits[weak]!.name}（${bfTraits[weak]!.short}）', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Ac.mint)),
                const SizedBox(height: 6),
                Text(bfTraits[weak]!.why),
                const SizedBox(height: 6),
                Text('怎么练：${bfTraits[weak]!.grow}'),
              ]),
            ),
            const H2('想发展哪一面？'),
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
            const H2('什么时候重测'),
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
            OutlinedButton(
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BigFiveTestPage(store: store))),
                child: const Text('重新测一次')),
          ]),
        ));
      },
    );
  }
}
