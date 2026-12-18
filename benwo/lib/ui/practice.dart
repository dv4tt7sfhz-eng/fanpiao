// 拦住之后的「去处」：留白时间（练无聊耐受）和阅读阶梯（练深度阅读）。
import 'dart:async';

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
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => left--);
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
    toast(context, blank ? '记下了。留白的时间里冒出来的想法，常常就是好点子。' : '记下了。用一句话回想读过的内容，能让你记得更牢。');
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
    return Tinted(color: Ac.mint, child: Scaffold(
      appBar: AppBar(title: Text(blank ? '留白时间' : '阅读')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        Center(
          child: Hero3D(blank ? 'blank_stones' : 'read_book',
              size: 210, fallback: GlassToken(icon: blank ? Icons.spa_rounded : Icons.menu_book_rounded, size: 110, color: blank ? kGood : Ac.mint)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
              blank
                  ? '这段时间什么都不做：不看手机、不听东西，让大脑自己转一转。研究发现，很多人连独处几分钟都受不了，但这种能力可以慢慢练出来。'
                  : '找一本纸质书或一篇长文，这段时间只读它。读完用一句话写下读到了什么。$ladder。',
              textAlign: TextAlign.center,
              style: Tx.footnote.copyWith(color: c.ink2)),
        ),
        const SizedBox(height: 18),
        if (!running && !finished)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('选时长', style: Tx.headline.copyWith(color: c.ink)),
              const SizedBox(height: 10),
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (blank ? [1, 3, 5, 10, 15] : [5, 10, 20, 30])
                      .map((m) => ChoiceChip(label: Text('$m 分钟'), selected: m == minutes, onSelected: (_) => setState(() => minutes = m)))
                      .toList()),
              const SizedBox(height: 18),
              PrimaryButton('开始', icon: Icons.play_arrow_rounded, onPressed: _start),
            ]),
          ),
        if (running || finished)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(finished ? '时间到' : '$mm:$ss', style: Tx.number(finished ? 44 : 64, color: finished ? Ac.mint : c.ink)),
            ),
          ),
        if (running)
          GlassButton('提前结束',
              onPressed: () => setState(() {
                    timer?.cancel();
                    finished = true;
                  })),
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
              ? Text('还没有记录。', style: Tx.callout.copyWith(color: c.ink2))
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
      ]),
    ));
  }
}
