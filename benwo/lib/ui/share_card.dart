// 专注分享卡（「不做手机控」也有）：把今天和这周的专注做成一张图片，存到相册、发给朋友。
// 脑科学：告诉身边的人、让进步被看见，更容易坚持（不过别只为了晒，专注本身才是目的）。
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'library.dart';

/// 连续专注了几天（今天还没专注，就从昨天往回数）
int focusStreak(AppStore s, String today) {
  final days = s.focusLogs.where((f) => f.kind == 'focus' && f.minutes > 0).map((f) {
    final d = DateTime.fromMillisecondsSinceEpoch(f.t);
    return '${d.year}-${pad2(d.month)}-${pad2(d.day)}';
  }).toSet();
  var d = days.contains(today) ? today : addDays(today, -1);
  var n = 0;
  while (days.contains(d)) {
    n++;
    d = addDays(d, -1);
  }
  return n;
}

class ShareCardPage extends StatefulWidget {
  final AppStore store;
  const ShareCardPage({super.key, required this.store});
  @override
  State<ShareCardPage> createState() => _ShareCardPageState();
}

class _ShareCardPageState extends State<ShareCardPage> {
  final key = GlobalKey();
  Tip? tip;
  int tipNo = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    Future.wait([Tips.all(), RuleBook.all()]).then((_) async {
      final a = await Tips.all();
      final r = RuleBook.byId('session');
      if (r == null || r.tips.isEmpty || a.isEmpty || !mounted) return;
      final strong = r.tips.where((i) => i < a.length && a[i].ev != '弱').toList();
      final pool = strong.isEmpty ? r.tips : strong;
      final i = pool[DateTime.now().day % pool.length];
      setState(() {
        tip = a[i];
        tipNo = i + 1;
      });
    });
  }

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final d = DateTime.now();
      final where = await Guard.shareImage(data!.buffer.asUint8List(), '本我专注-${d.year}${pad2(d.month)}${pad2(d.day)}-${pad2(d.hour)}${pad2(d.minute)}.png');
      if (mounted) toast(context, where == null ? '没能保存图片' : '存好了：$where');
    } catch (e) {
      if (mounted) toast(context, '没能生成图片：$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final t = todayStr();
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final weekStart = dayStart - 6 * 86400000;
    final focus = s.focusLogs.where((f) => f.kind == 'focus');
    final todayMin = focus.where((f) => f.t >= dayStart).fold<int>(0, (a, f) => a + f.minutes);
    final todayN = focus.where((f) => f.t >= dayStart).length;
    final weekMin = focus.where((f) => f.t >= weekStart).fold<int>(0, (a, f) => a + f.minutes);
    final streak = focusStreak(s, t);
    final g = s.active;
    Widget stat(String n, String label) => Expanded(
          child: Column(children: [
            Text(n, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: kRed)),
            Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF9198A1))),
          ]),
        );
    return Tinted(color: Ac.orange, child: Scaffold(
      appBar: AppBar(title: const Text('专注分享卡')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        RepaintBoundary(
          key: key,
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            // 科幻钛银：深空黑卡片 + 极细银边（存到相册里也是这个样子）
            decoration: BoxDecoration(
              color: const Color(0xFF07080B),
              // 2.9.2：底图是写实的「夜里书桌」画面（蜡烛、笔记本、热茶、窗外城市灯光）
              image: const DecorationImage(
                image: AssetImage('assets/scifi/share_bg.webp'),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                // 下半张本来就暗，只轻轻压一层，让数字看得清又不把画面盖死
                colorFilter: ColorFilter.mode(Color(0x59000000), BlendMode.srcATop),
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x4DE5E5EA), width: 0.8),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('本我', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: kRed)),
                const Spacer(),
                Text('${now.month}月${now.day}日 ${weekdayCn(t)}', style: const TextStyle(fontSize: 14, color: Color(0xFF9198A1))),
              ]),
              const SizedBox(height: 4),
              Text(g == null ? '摆脱碎片化，守住注意力' : '在为「${g.title}」努力', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFFF2F4F7))),
              const SizedBox(height: 18),
              Row(children: [stat('$todayMin', '今天专注（分钟）'), stat('$todayN', '今天专注（次）')]),
              const SizedBox(height: 12),
              Row(children: [stat('$weekMin', '近 7 天（分钟）'), stat('$streak', '连续专注（天）')]),
              if (tip != null) ...[
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0x14E5E5EA), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x22E5E5EA), width: 0.6)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('脑科学 #$tipNo', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kRed)),
                    const SizedBox(height: 2),
                    Text(tip!.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFFF2F4F7))),
                    const SizedBox(height: 2),
                    Text(tip!.how, style: const TextStyle(fontSize: 13, color: Color(0xFFF2F4F7))),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              const Text('一次只做一件事。', style: TextStyle(fontSize: 13, color: Color(0xFF9198A1))),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        if (Guard.android)
          FilledButton.icon(onPressed: busy ? null : _share, icon: const Icon(Icons.share_outlined), label: Text(busy ? '正在生成…' : '存到相册并分享'))
        else
          const Muted('iPhone 上可以直接截屏这张卡片。'),
        const SizedBox(height: 8),
        const Muted('告诉身边的人、让进步被看见，更容易坚持。不过别只为了晒，专注本身才是目的。'),
      ]),
    ));
  }
}
