// 一条路的详情：新习惯、门有多紧、你的账、记录。
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'doing.dart';
import 'roads.dart';

const resultNames = {'self': '自己走的', 'new': '拦下后走了新路', 'left': '直接离开', 'old': '走了旧路', 'seen': '只记录'};
const _fixes = {'new': '走了新路', 'left': '直接离开', 'old': '走了旧路'};

/// 一条记录：12月22日 23:40 · 抖音 · 拦下后走了新路 · 值/好一点
String hitLine(Map h) {
  final d = DateTime.fromMillisecondsSinceEpoch(asInt(h['t']));
  final w = asInt(h['w'], -1), f = asInt(h['f'], -1);
  final said = [if (w >= 0 && w <= 2) const ['不值', '一般', '值'][w], if (f >= 0 && f <= 2) const ['更差', '一样', '好一点'][f]].join('/');
  return [
    '${d.month}月${d.day}日 ${pad2(d.hour)}:${pad2(d.minute)}',
    '${h['label'] ?? ''}',
    resultNames[h['r']] ?? '',
    said,
  ].where((x) => x.isNotEmpty).join(' · ');
}

class RoadPage extends StatefulWidget {
  final AppStore store;
  final String road;
  const RoadPage({super.key, required this.store, required this.road});
  @override
  State<RoadPage> createState() => _RoadPageState();
}

class _RoadPageState extends State<RoadPage> with WidgetsBindingObserver {
  Map<String, dynamic> data = {};
  String studyLabel = '';
  bool all = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final d = await Guard.roads();
    final label = await appLabel('${d['studyApp'] ?? ''}');
    if (!mounted) return;
    setState(() {
      data = d;
      studyLabel = label;
    });
  }

  Future<void> _do(Map<String, dynamic> op) async {
    final r = await Guard.roadsDo(op);
    await _load();
    if (r.isNotEmpty && mounted) toast(context, r);
  }

  Future<bool> _changeApp() async {
    final a = await pickStudyApp(context, '${data['studyApp'] ?? ''}');
    if (a == null || !mounted) return false;
    await _do({'op': 'app', 'pkg': a.pkg, 'label': a.label});
    return true;
  }

  /// 选一本 txt。取消了什么也不说
  Future<void> _pickBook() async {
    final before = '${data['book'] ?? ''}';
    final r = await Guard.pickBook();
    await _load();
    if (!mounted) return;
    if (r.isNotEmpty) {
      toast(context, r);
    } else if ('${data['book'] ?? ''}' != before) {
      toast(context, '放好了。');
    }
  }

  Future<void> _choose(Map h) async {
    if (h['kind'] == 'app' && '${data['studyApp'] ?? ''}'.isEmpty && !await _changeApp()) return;
    await _do({'op': 'habit', 'road': widget.road, 'k': h['k']});
  }

  Future<void> _fix(Map h) async {
    final r = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(c).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('这次其实是', style: Tx.title3.copyWith(color: Bw.of(c).ink)),
          const SizedBox(height: 4),
          Text(hitLine(h), style: Tx.footnote.copyWith(color: Bw.of(c).ink2)),
          const SizedBox(height: 14),
          for (final e in _fixes.entries) Padding(padding: const EdgeInsets.only(bottom: 8), child: GlassButton(e.value, onPressed: () => Navigator.pop(c, e.key))),
        ]),
      ),
    );
    if (r != null && mounted) await _do({'op': 'fix', 'road': widget.road, 't': h['t'], 'r': r});
  }

  @override
  Widget build(BuildContext context) {
    final r = roadOf(data, widget.road);
    return ScenePage(
      title: roadNames[widget.road] ?? '',
      line: r == null ? '' : ['${r['do'] ?? ''}', if (asInt(r['stage']) == 0 && r['paused'] != true) '现在只看不拦'].join('，'),
      children: [
        if (r != null) ..._body(r) else if (data.isNotEmpty) Glass(child: Text('还没有数据。去「守护和权限」打开守护。', style: Tx.callout.copyWith(color: Bw.of(context).ink))),
      ],
    );
  }

  List<Note> get _wrote => widget.store.notes.where((n) => n.kind == 'write' && n.text.isNotEmpty).take(5).toList();

  List<Widget> _body(Map r) {
    final t = Bw.of(context);
    final habits = habitsOf(data, widget.road);
    final current = habits.where((h) => h['k'] == r['habit']).firstOrNull;
    final stage = asInt(r['stage']).clamp(0, 3);
    final paused = r['paused'] == true;
    final worth = '${r['worthLine'] ?? ''}';
    final hits = asMaps(r['hits']);
    final shown = all ? hits : hits.take(12).toList();
    return [
      if (!paused) PrimaryButton('现在就走', onPressed: () => unawaited(startRoad(context, widget.store, data, widget.road).then((_) => _load()))),
      const SectionLabel('新习惯'),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (r['swap'] == true) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('这个好像不合适，换一个？', style: Tx.callout.copyWith(color: kAccent))),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final h in habits)
              Pick(height: 44, label: Text('${h['name']}'), selected: h['k'] == r['habit'], onSelected: (_) => _choose(h)),
          ]),
          if (current?['kind'] == 'read') ...[
            const SizedBox(height: 12),
            Text('${data['book'] ?? ''}'.isEmpty ? '现在读：自带的 100 篇短文' : '现在读：${data['book']}', style: Tx.footnote.copyWith(color: t.ink2)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              GlassButton('放进自己的书', expand: false, height: 44, onPressed: _pickBook),
              if ('${data['book'] ?? ''}'.isNotEmpty) GlassButton('读自带短文', expand: false, height: 44, onPressed: () => _do({'op': 'book', 'text': ''})),
            ]),
          ],
          if (current?['kind'] == 'app') ...[
            const SizedBox(height: 12),
            Text(studyLabel.isEmpty ? '还没有选 App' : '现在打开：$studyLabel', style: Tx.footnote.copyWith(color: t.ink2)),
            const SizedBox(height: 8),
            GlassButton(studyLabel.isEmpty ? '选一个 App' : '换一个 App', expand: false, height: 44, onPressed: _changeApp),
          ],
        ]),
      ),
      const SectionLabel('门有多紧'),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (var i = 0; i < stageNames.length; i++)
              Expanded(
                child: Column(children: [
                  Container(height: 4, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: !paused && i <= stage ? (i == stage ? kAccent : t.ink3) : t.fill)),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(stageNames[i], style: Tx.footnote.copyWith(color: !paused && i == stage ? kAccent : t.ink3, fontWeight: !paused && i == stage ? FontWeight.w700 : FontWeight.w400)),
                  ),
                ]),
              ),
          ]),
          const SizedBox(height: 14),
          if (paused) ...[
            Text('先停一停', style: Tx.headline.copyWith(color: t.ink)),
            const SizedBox(height: 10),
            PrimaryButton('重新打开', height: 44, onPressed: () => _do({'op': 'resume', 'road': widget.road})),
          ] else
            Text('${r['next'] ?? ''}', style: Tx.callout.copyWith(color: t.ink2)),
        ]),
      ),
      const SectionLabel('你的账'),
      Glass(child: Text(worth.isEmpty ? '还没有记录。进去刷过一次，出来时答一句值不值。' : worth, style: Tx.body.copyWith(color: t.ink))),
      if (widget.road == 'avoid' && _wrote.isNotEmpty) ...[
        const SectionLabel('写过的开头'),
        Glass(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final n in _wrote)
              InkWell(
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: n.text));
                  if (mounted) toast(context, '复制好了。');
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 11, 18, 11),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(n.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: Tx.callout.copyWith(color: t.ink))),
                    const SizedBox(width: 10),
                    Icon(CupertinoIcons.doc_on_doc, size: 15, color: t.ink3),
                  ]),
                ),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('点一下复制。只存在这台设备里。', style: Tx.footnote.copyWith(color: t.ink2))),
      ],
      const SectionLabel('记录'),
      if (hits.isEmpty)
        Glass(child: Text('还没有记录。点上面的「现在就走」试一次。', style: Tx.callout.copyWith(color: t.ink2)))
      else ...[
        Glass(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final h in shown)
              InkWell(
                onTap: _fixes.containsKey(h['r']) ? () => _fix(h) : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 11, 18, 11),
                  child: Row(children: [
                    Expanded(child: Text(hitLine(h), style: Tx.footnote.copyWith(color: t.ink))),
                    if (_fixes.containsKey(h['r'])) Icon(CupertinoIcons.pencil, size: 15, color: t.ink3),
                  ]),
                ),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('记错了就点一下改。', style: Tx.footnote.copyWith(color: t.ink2))),
        if (hits.length > shown.length) Padding(padding: const EdgeInsets.only(top: 8), child: GlassButton('看全部 ${hits.length} 条', onPressed: () => setState(() => all = true))),
      ],
    ];
  }
}
