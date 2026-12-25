// 守护体检（安卓）：一项一项查守护能不能正常工作，哪项不对就给出去修的按钮。
// 结果可以一键复制，发给帮你修的人看。
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../guard/guard.dart';
import 'common.dart';

class SelfTestPage extends StatefulWidget {
  const SelfTestPage({super.key});
  @override
  State<SelfTestPage> createState() => _SelfTestPageState();
}

class _SelfTestPageState extends State<SelfTestPage> with WidgetsBindingObserver {
  Map<String, dynamic> r = {};
  bool busy = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 从设置里改完回来，自动再查一次
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _run();
  }

  Future<void> _run() async {
    setState(() => busy = true);
    final x = await Guard.selfTest();
    if (!mounted) return;
    setState(() {
      r = x;
      busy = false;
    });
  }

  List<Map> get items => (r['items'] is List ? r['items'] as List : []).whereType<Map>().toList();

  String _text() {
    final b = StringBuffer('本我守护体检\n手机：${r['device'] ?? ''}\n本我版本：${r['app'] ?? ''}\n');
    for (final x in items) {
      final ok = x['ok'];
      b.writeln('${ok == true ? '✅' : ok == false ? '❌' : '➖'} ${x['name']}：${x['detail']}');
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final bad = items.where((x) => x['ok'] == false).length;
    final c = Bw.of(context);
    return ScenePage(
      scene: 'guard',
      title: '守护体检',
      line: busy || items.isEmpty ? null : (bad == 0 ? '都正常' : '有 $bad 项要处理'),
      actions: [RoundGlass(Icons.refresh, tip: '再查一次', onTap: busy ? null : _run)],
      children: [
        if (busy) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
        if (!busy && items.isEmpty) const Glass(child: Muted('这台手机查不了（只有安卓可以）。')),
        if (!busy && items.isNotEmpty) ...[
          Muted('${r['device'] ?? ''} · 本我 ${r['app'] ?? ''}'),
          const SizedBox(height: 12),
          GroupList(children: [
            for (final x in items) _item(c, x),
          ]),
          const SectionLabel('这台手机的后台设置'),
          Glass(child: Muted('${r['brandTip'] ?? ''}')),
          const SizedBox(height: 16),
          GlassButton(
            '复制体检结果',
            icon: Icons.copy,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _text()));
              if (context.mounted) toast(context, '已经复制。可以直接粘贴发给帮你修的人。');
            },
          ),
          const SizedBox(height: 10),
          const Muted('体检不读屏幕内容，也不联网；复制的结果里只有上面这些对错和手机型号。'),
        ],
      ],
    );
  }

  Widget _item(Bw c, Map x) {
    final ok = x['ok'];
    final fix = '${x['fix'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ok == true ? Icons.check_circle : ok == false ? Icons.error : Icons.remove_circle_outline,
            color: ok == true ? kGood : ok == false ? kAccent : kNeutral),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['name']}', style: Tx.headline.copyWith(color: c.ink)),
            const SizedBox(height: 2),
            Muted('${x['detail']}'),
            if (ok == false && fix.isNotEmpty)
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => Guard.open(fix), child: const Text('去打开'))),
          ]),
        ),
      ]),
    );
  }
}
