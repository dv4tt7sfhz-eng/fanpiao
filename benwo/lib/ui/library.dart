// 脑科学 1000 条：25 个方面，每条有原理和做法，并标了证据强弱（强 / 中 / 弱）。
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/store.dart';
import 'common.dart';

class Tip {
  final String cat, title, ev, why, how;
  const Tip(this.cat, this.title, this.ev, this.why, this.how);
}

class Tips {
  static List<Tip>? _all;
  static Future<List<Tip>> all() async {
    if (_all != null) return _all!;
    try {
      final raw = await rootBundle.loadString('assets/tips.json');
      _all = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((m) => Tip('${m['c']}', '${m['t']}', '${m['e']}', '${m['w']}', '${m['d']}'))
          .toList();
    } catch (_) {
      _all = [];
    }
    return _all!;
  }

  /// 每天一条（换一条就往后挪）
  static Future<Tip?> ofDay(String d, int shift) async {
    final a = await all();
    if (a.isEmpty) return null;
    final n = daysBetween('2026-01-01', d) * 37 + shift;
    return a[n.abs() % a.length];
  }
}

Color evColor(String e) => e == '强' ? kGood : (e == '中' ? const Color(0xFFE0A100) : kNeutral);

class TipView extends StatelessWidget {
  final Tip t;
  const TipView({super.key, required this.t});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: evColor(t.ev).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
            child: Text('证据${t.ev}', style: TextStyle(color: evColor(t.ev), fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Muted(t.cat)),
        ]),
        const SizedBox(height: 6),
        Text(t.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(t.why),
        const SizedBox(height: 4),
        Text('做法：${t.how}', style: const TextStyle(fontWeight: FontWeight.w600)),
      ]);
}

/// 锁机、专注、拦截时显示的脑科学（按当下的情况挑方面，只挑证据强和中的）
class LockTipCard extends StatefulWidget {
  final List<String> cats;
  const LockTipCard({super.key, required this.cats});
  @override
  State<LockTipCard> createState() => _LockTipCardState();
}

class _LockTipCardState extends State<LockTipCard> {
  List<Tip> pool = [];
  int shift = 0;

  @override
  void initState() {
    super.initState();
    Tips.all().then((a) {
      var p = a.where((t) => widget.cats.contains(t.cat) && t.ev != '弱').toList();
      if (p.isEmpty) p = a.where((t) => widget.cats.contains(t.cat)).toList();
      if (mounted) setState(() => pool = p.isEmpty ? a : p);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (pool.isEmpty) return const SizedBox();
    final n = DateTime.now().millisecondsSinceEpoch ~/ 600000; // 每 10 分钟自动换一条
    final t = pool[(n + shift * 13) % pool.length];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      decoration: BoxDecoration(color: kRed.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('脑科学 · ${t.cat} · 证据${t.ev}', style: const TextStyle(color: kRed, fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(t.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(t.why),
        const SizedBox(height: 4),
        Text('现在可以这样做：${t.how}', style: const TextStyle(fontWeight: FontWeight.w600)),
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => shift++), child: const Text('换一条'))),
      ]),
    );
  }
}

/// 今天页上的「今天的脑科学」
class TipOfDayCard extends StatefulWidget {
  final AppStore store;
  const TipOfDayCard({super.key, required this.store});
  @override
  State<TipOfDayCard> createState() => _TipOfDayCardState();
}

class _TipOfDayCardState extends State<TipOfDayCard> {
  Tip? tip;
  int shown = -1;

  Future<void> _load() async {
    shown = widget.store.tipShift;
    final t = await Tips.ofDay(todayStr(), widget.store.tipShift);
    if (mounted) setState(() => tip = t);
  }

  @override
  Widget build(BuildContext context) {
    if (shown != widget.store.tipShift) _load();
    final t = tip;
    if (t == null) return const SizedBox();
    return Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TipView(t: t),
        const SizedBox(height: 8),
        Row(children: [
          TextButton(
              onPressed: () async {
                widget.store.tipShift++;
                await widget.store.save();
              },
              child: const Text('换一条')),
          TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LibraryPage())), child: const Text('看全部 1000 条')),
        ]),
      ]),
    );
  }
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List<Tip> all = [];
  String q = '', cat = '', ev = '';

  @override
  void initState() {
    super.initState();
    Tips.all().then((a) {
      if (mounted) setState(() => all = a);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cats = <String>[];
    for (final t in all) {
      if (!cats.contains(t.cat)) cats.add(t.cat);
    }
    final list = all
        .where((t) => (cat.isEmpty || t.cat == cat) && (ev.isEmpty || t.ev == ev) && (q.isEmpty || t.title.contains(q) || t.why.contains(q) || t.how.contains(q)))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('脑科学 1000 条')),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        itemCount: list.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Muted('每条都写了原理和做法。证据「强」= 很多研究都证实过；「中」= 有不错的研究支持；「弱」= 研究还不多，或者结论有争议，当作参考。'),
              const SizedBox(height: 10),
              TextField(onChanged: (v) => setState(() => q = v.trim()), decoration: const InputDecoration(hintText: '搜索，比如：睡眠、拖延、背单词', prefixIcon: Icon(Icons.search))),
              const SizedBox(height: 8),
              SizedBox(
                height: 40,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: const Text('全部'), selected: cat.isEmpty, onSelected: (_) => setState(() => cat = ''))),
                  ...cats.map((x) => Padding(
                      padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(x), selected: cat == x, onSelected: (_) => setState(() => cat = cat == x ? '' : x)))),
                ]),
              ),
              const SizedBox(height: 4),
              Wrap(
                  spacing: 6,
                  children: ['', '强', '中', '弱']
                      .map((e) => ChoiceChip(label: Text(e.isEmpty ? '证据都看' : '证据$e'), selected: ev == e, onSelected: (_) => setState(() => ev = e)))
                      .toList()),
              const SizedBox(height: 8),
              Muted('共 ${list.length} 条'),
              const SizedBox(height: 8),
            ]);
          }
          return Padding(padding: const EdgeInsets.only(bottom: 10), child: Box(child: TipView(t: list[i - 1])));
        },
      ),
    );
  }
}
