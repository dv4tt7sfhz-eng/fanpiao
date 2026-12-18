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
    return Tinted(color: Ac.mint, child: Scaffold(
      appBar: AppBar(title: const Text('守护体检'), actions: [IconButton(onPressed: busy ? null : _run, icon: const Icon(Icons.refresh), tooltip: '再查一次')]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        if (busy) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
        if (!busy && items.isEmpty) const Muted('这台手机查不了（只有安卓可以）。'),
        if (!busy && items.isNotEmpty) ...[
          Text(bad == 0 ? '都正常' : '有 $bad 项要处理', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: bad == 0 ? kGood : Ac.mint)),
          const SizedBox(height: 4),
          Muted('${r['device'] ?? ''} · 本我 ${r['app'] ?? ''}'),
          const SizedBox(height: 12),
          ...items.map((x) {
            final ok = x['ok'];
            final fix = '${x['fix'] ?? ''}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Box(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(ok == true ? Icons.check_circle : ok == false ? Icons.error : Icons.remove_circle_outline,
                      color: ok == true ? kGood : ok == false ? Ac.mint : kNeutral),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Muted('${x['detail']}'),
                      if (ok == false && fix.isNotEmpty)
                        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => Guard.open(fix), child: const Text('去打开'))),
                    ]),
                  ),
                ]),
              ),
            );
          }),
          const H2('这台手机的后台设置'),
          Muted('${r['brandTip'] ?? ''}'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('复制体检结果'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _text()));
              if (context.mounted) toast(context, '已经复制。可以直接粘贴发给帮你修的人。');
            },
          ),
          const SizedBox(height: 8),
          const Muted('体检不读屏幕内容，也不联网；复制的结果里只有上面这些对错和手机型号。'),
        ],
      ]),
    ));
  }
}
