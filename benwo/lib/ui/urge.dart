// 冲动冲浪（脑科学 1000 条 #124）：冲动像海浪，会升起来，也会自己退下去。
// 不硬压、不跟着做，只是看着它、跟着呼吸，3 分钟。识别到色情内容被拦下时，这是第一个去处。
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import 'common.dart';
import 'library.dart';

class UrgePage extends StatefulWidget {
  final AppStore store;
  const UrgePage({super.key, required this.store});
  @override
  State<UrgePage> createState() => _UrgePageState();
}

class _UrgePageState extends State<UrgePage> with SingleTickerProviderStateMixin {
  static const total = 180;
  int? before, after;
  int left = total;
  Timer? timer;
  bool done = false;
  late final AnimationController breath = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  Tip? tip;

  @override
  void initState() {
    super.initState();
    breath.addListener(_swell);
    Future.wait([Tips.all(), RuleBook.all()]).then((_) async {
      final a = await Tips.all();
      if (mounted && a.length > 123) setState(() => tip = a[123]);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    breath.dispose();
    super.dispose();
  }

  /// 吸气放大，呼气收小
  double get _k => breath.value < 0.4 ? Curves.easeInOut.transform(breath.value / 0.4) : 1 - Curves.easeInOut.transform((breath.value - 0.4) / 0.6);

  /// 灯球就是那股劲：先涨起来，中间最亮，后面自己退下去；每口气再起伏一点
  void _swell() {
    final s = (total - left) / total;
    final big = s < 0.45 ? Curves.easeInOut.transform(s / 0.45) : 1 - Curves.easeInOut.transform((s - 0.45) / 0.55);
    Lamp.me.breathe = (big - 0.5) * 0.7 + (_k - 0.5) * 1.5;
  }

  bool get running => timer?.isActive == true;

  void _start() {
    setState(() => left = total);
    breath.repeat();
    final end = DateTime.now().add(const Duration(seconds: total));
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      // 按钟算，不按跳了几下算：熄了屏、切走了，跳的次数会少
      setState(() => left = math.max(0, math.min(left - 1, (end.difference(DateTime.now()).inMilliseconds / 1000).round())));
      if (left <= 0) {
        t.cancel();
        breath.stop();
        setState(() => done = true);
      }
    });
  }

  void _stopEarly() {
    timer?.cancel();
    breath.stop();
    setState(() => done = true);
  }

  /// 3 分钟里每一段做什么
  String get step {
    final s = total - left;
    if (s < 30) return '找到它：冲动在身体哪里？胸口、肚子还是手？看着它就好。';
    if (s < 120) return '跟着光球呼吸：变大时吸气，变小时呼气。冲动像海浪，会自己退下去。';
    if (s < 160) return '现在比刚才强还是弱？最强的时候通常只有几分钟。';
    return '准备离开：站起来，喝口水，或者出去走两分钟。';
  }

  Future<void> _save() async {
    final a = after ?? before ?? 0, b = before ?? 0;
    final used = ((total - left) / 60).ceil().clamp(1, 3);
    widget.store.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'urge', text: '$b→$a', minutes: used));
    await widget.store.save();
    if (!mounted) return;
    toast(context, a < b ? '冲动从 $b 降到了 $a。每过一次浪，下次就更容易。' : '记下了。先去走一走。');
    Navigator.of(context).pop();
  }

  /// 放得下就一排 10 个，放不下两排各 5 个
  Widget _scale(int? value, void Function(int) pick) => LayoutBuilder(builder: (context, box) {
        Widget one(int n) => Pick(height: 44, label: Text('$n'), selected: value == n, onSelected: (_) => setState(() => pick(n)));
        Widget row(int from, int count) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var n = from; n < from + count; n++) one(n)]);
        final each = MediaQuery.textScalerOf(context).scale(15) * 1.25 + 26;
        return box.maxWidth >= each * 10 + 54 ? row(1, 10) : Column(spacing: 8, children: [row(1, 5), row(6, 5)]);
      });

  @override
  Widget build(BuildContext context) {
    final c = Bw.of(context);
    final past = widget.store.notes.where((n) => n.kind == 'urge').toList();
    final mm = (left ~/ 60).toString(), ss = (left % 60).toString().padLeft(2, '0');
    if (running) {
      return AnimatedBuilder(
        animation: breath,
        builder: (_, _) => StagePage(
          title: '$mm:$ss',
          ball: breath.value < 0.4 ? '吸气' : '呼气',
        children: [
          Text(step, textAlign: TextAlign.center, style: Tx.body.copyWith(color: c.ink, height: 1.7, shadows: kOnScene)),
          const SizedBox(height: 24),
          Center(child: GlassButton('退下去了，结束', expand: false, onPressed: _stopEarly)),
        ],
      ));
    }
    return ScenePage(
      title: '冲动冲浪 3 分钟',
      line: '它会升起来，也会自己退下去',
      children: [
        if (!done)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('现在冲动有多强？', style: Tx.headline.copyWith(color: c.ink)),
              Text('1 很弱 ~ 10 很强', style: Tx.footnote.copyWith(color: c.ink2)),
              const SizedBox(height: 12),
              _scale(before, (n) => before = n),
              const SizedBox(height: 18),
              PrimaryButton('开始 3 分钟', onPressed: before == null ? null : _start),
            ]),
          ),
        if (done)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('现在冲动有多强？', style: Tx.headline.copyWith(color: c.ink)),
              const SizedBox(height: 12),
              _scale(after, (n) => after = n),
              if (after != null && before != null) ...[
                const SizedBox(height: 12),
                Text(after! < before! ? '从 $before 降到了 $after，浪退下去了。' : '还没退也没关系。再来一轮，或出去走两分钟。',
                    style: Tx.headline.copyWith(color: after! < before! ? kGood : c.ink)),
              ],
              const SizedBox(height: 16),
              PrimaryButton('记下来', onPressed: after == null ? null : _save),
              TextButton(
                  onPressed: () => setState(() {
                        done = false;
                        before = after;
                        after = null;
                      }),
                  child: const Text('再来一轮')),
            ]),
          ),
        if (tip != null) ...[
          const SectionLabel('为什么有用'),
          Glass(child: TipView(t: tip!, no: 124, rule: RuleBook.ofTip(123))),
        ],
        if (past.isNotEmpty) ...[
          const SectionLabel('最近的记录'),
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ...past.take(8).map((n) {
                final d = DateTime.fromMillisecondsSinceEpoch(n.t);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('${d.month}月${d.day}日 ${d.hour}:${d.minute.toString().padLeft(2, '0')} · 冲动 ${n.text}', style: Tx.callout.copyWith(color: c.ink)),
                );
              }),
            ]),
          ),
        ],
      ],
    );
  }
}
