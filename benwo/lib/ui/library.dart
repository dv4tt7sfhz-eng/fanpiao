// 脑科学 1000 条：25 个方面，每条有原理和做法，并标了证据强弱（强 / 中 / 弱）。
// 每一条都挂在一条锁机规则上（见 rules_page.dart），规则拦你的时候拿出来给你看。
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import 'common.dart';
import 'rules_page.dart';

class Tip {
  final String cat, title, ev, why, how;
  const Tip(this.cat, this.title, this.ev, this.why, this.how);
}

class Tips {
  static List<Tip>? _all;

  /// 测试时直接给内容
  static void use(String raw) {
    _all = (jsonDecode(raw) as List).whereType<Map>().map((m) => Tip('${m['c']}', '${m['t']}', '${m['e']}', '${m['w']}', '${m['d']}')).toList();
  }

  static Future<List<Tip>> all() async {
    if (_all != null) return _all!;
    try {
      use(await rootBundle.loadString('assets/tips.json'));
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

  /// 第几条（1~1000）
  final int? no;

  /// 挂在哪条锁机规则上（点一下看这条规则）
  final BrainRule? rule;
  const TipView({super.key, required this.t, this.no, this.rule});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: evColor(t.ev).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
            child: Text('证据${t.ev}', style: TextStyle(color: evColor(t.ev), fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Muted(no == null ? t.cat : '#$no · ${t.cat}')),
        ]),
        const SizedBox(height: 6),
        Text(t.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(t.why),
        const SizedBox(height: 4),
        Text('做法：${t.how}', style: const TextStyle(fontWeight: FontWeight.w600)),
        if (rule != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ActionChip(
              avatar: const Icon(Icons.lock_clock_outlined, size: 18),
              label: Text('用在锁机规则：${rule!.name}'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RuleTipsPage(rule: rule!))),
            ),
          ),
      ]);
}

/// 锁机、专注、拦截时显示的脑科学：用这条锁机规则自己的依据（证据强的先出现）
class LockTipCard extends StatefulWidget {
  final String rule;
  const LockTipCard({super.key, required this.rule});
  @override
  State<LockTipCard> createState() => _LockTipCardState();
}

class _LockTipCardState extends State<LockTipCard> {
  List<Tip> all = [];
  BrainRule? rule;
  int shift = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Tips.all(), RuleBook.all()]).then((_) async {
      final a = await Tips.all();
      if (!mounted) return;
      setState(() {
        all = a;
        rule = RuleBook.byId(widget.rule);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = rule;
    if (r == null || r.tips.isEmpty || all.isEmpty) return const SizedBox();
    final n = DateTime.now().millisecondsSinceEpoch ~/ 600000; // 每 10 分钟自动换一条
    final idx = r.tips[(n + shift) % r.tips.length];
    if (idx >= all.length) return const SizedBox();
    final t = all[idx];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      decoration: BoxDecoration(color: Ac.orange.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('脑科学规则：${r.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text('${t.ev == '弱' ? '你可能不知道' : '依据'} · #${idx + 1} · ${t.cat} · 证据${t.ev}',
            style: const TextStyle(color: Ac.orange, fontSize: 13, fontWeight: FontWeight.w700)),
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
    Future.wait([Tips.all(), RuleBook.all()]).then((_) async {
      final a = await Tips.all();
      if (mounted) setState(() => all = a);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cats = <String>[];
    for (final t in all) {
      if (!cats.contains(t.cat)) cats.add(t.cat);
    }
    final list = [
      for (var i = 0; i < all.length; i++)
        if ((cat.isEmpty || all[i].cat == cat) &&
            (ev.isEmpty || all[i].ev == ev) &&
            (q.isEmpty || all[i].title.contains(q) || all[i].why.contains(q) || all[i].how.contains(q) || '${i + 1}' == q))
          i
    ];
    return Tinted(color: Ac.orange, child: Scaffold(
      appBar: AppBar(title: const Text('脑科学 1000 条')),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        itemCount: list.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Muted('每条都写了原理和做法。证据「强」= 很多研究都证实过；「中」= 有不错的研究支持；「弱」= 研究还不多，或者结论有争议，当作参考。'),
              const SizedBox(height: 4),
              const Muted('每一条都挂在一条锁机规则上：规则拦你的时候，会拿出它的依据给你看。点下面的「用在锁机规则」能看到那条规则。'),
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
          final n = list[i - 1];
          return Padding(padding: const EdgeInsets.only(bottom: 10), child: Box(child: TipView(t: all[n], no: n + 1, rule: RuleBook.ofTip(n))));
        },
      ),
    ));
  }
}
