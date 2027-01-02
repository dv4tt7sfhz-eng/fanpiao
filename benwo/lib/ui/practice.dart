// 拦住之后的「去处」：留白时间（练无聊耐受）和阅读阶梯（练深度阅读）。
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';

class PracticePage extends StatefulWidget {
  final AppStore store;
  final String mode; // blank=留白  read=阅读
  const PracticePage({super.key, required this.store, required this.mode});
  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late int minutes = _suggest();
  int left = 0;
  Timer? timer;
  bool finished = false;
  final note = TextEditingController();

  bool get blank => widget.mode == 'blank';

  int _count(String kind) => widget.store.notes.where((n) => n.kind == kind).length;
  int get readTotal => widget.store.notes.where((n) => n.kind == 'read').fold(0, (a, n) => a + n.minutes);

  int _suggest() {
    if (blank) {
      const steps = [1, 3, 5, 10, 15];
      return steps[(_count('blank') ~/ 5).clamp(0, steps.length - 1)];
    }
    final total = readTotal;
    return total < 60 ? 10 : total < 300 ? 20 : 30;
  }

  String get ladder {
    final total = readTotal;
    if (total < 60) return '第一级：每天读一篇5到10分钟的短文';
    if (total < 300) return '第二级：每天读一篇20分钟的长文';
    if (total < 900) return '第三级：每次读完书里的一章';
    return '第四级：读完一整本书';
  }

  void _start() {
    setState(() {
      left = minutes * 60;
      finished = false;
    });
    final end = DateTime.now().add(Duration(minutes: minutes));
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      // 按钟算，不按跳了几下算：熄了屏、切走了，跳的次数会少
      setState(() => left = math.max(0, math.min(left - 1, (end.difference(DateTime.now()).inMilliseconds / 1000).round())));
      if (left <= 0) {
        t.cancel();
        setState(() => finished = true);
      }
    });
  }

  Future<void> _save() async {
    final used = finished ? minutes : ((minutes * 60 - left) / 60).ceil().clamp(1, minutes);
    widget.store.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: widget.mode, text: note.text.trim(), minutes: used));
    await widget.store.save();
    if (!mounted) return;
    toast(context, '记下了。');
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Bw.of(context);
    final running = timer?.isActive == true;
    final mm = (left ~/ 60).toString().padLeft(2, '0'), ss = (left % 60).toString().padLeft(2, '0');
    final past = widget.store.notes.where((n) => n.kind == widget.mode).take(10).toList();
    final title = blank ? '留白时间' : '阅读';
    if (running) {
      return StagePage(
        title: title,
        calm: blank,
        center: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$mm:$ss', style: Tx.number(88, color: c.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene)),
          const SizedBox(height: 18),
          SizedBox(width: 260, child: ThinLine(1 - left / (minutes * 60))),
        ]),
        children: [
          Text(blank ? '什么都不做，让它自己转一转。' : '这段时间只读它。', textAlign: TextAlign.center, style: Tx.callout.copyWith(color: c.ink2)),
          const SizedBox(height: 22),
          Center(
            child: GlassButton('提前结束',
                expand: false,
                onPressed: () => setState(() {
                      timer?.cancel();
                      finished = true;
                    })),
          ),
        ],
      );
    }
    return ScenePage(
      title: finished ? '时间到' : title,
      line: finished ? null : (blank ? '什么都不做，让大脑自己转一转' : ladder),
      children: [
        if (!finished)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (blank ? [1, 3, 5, 10, 15] : [5, 10, 20, 30])
                      .map((m) => Pick(height: 44, label: Text('$m 分钟'), selected: m == minutes, onSelected: (_) => setState(() => minutes = m)))
                      .toList()),
              const SizedBox(height: 18),
              PrimaryButton('开始', onPressed: _start),
              const SizedBox(height: 14),
              Text(blank ? '从几分钟练起，慢慢加长。' : '找一本书或一篇长文。读完写一句话。', style: Tx.footnote.copyWith(color: c.ink2)),
            ]),
          ),
        if (finished)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: note,
                maxLines: 3,
                decoration: InputDecoration(labelText: blank ? '刚才脑子里冒出来什么想法？（可以不写）' : '用一句话写下你读到了什么'),
              ),
              const SizedBox(height: 14),
              PrimaryButton('记下来', onPressed: _save),
            ]),
          ),
        const SectionLabel('最近的记录'),
        Glass(
          child: past.isEmpty
              ? Text(blank ? '还没有记录。上面选个时间，点「开始」。' : '还没有记录。读完第一次，会记在这里。', style: Tx.callout.copyWith(color: c.ink2))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ...past.map((n) {
                    final d = DateTime.fromMillisecondsSinceEpoch(n.t);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text('${d.month}月${d.day}日 · ${n.minutes}分钟${n.text.isEmpty ? '' : ' · ${n.text}'}', style: Tx.callout.copyWith(color: c.ink)),
                    );
                  }),
                ]),
        ),
      ],
    );
  }
}
