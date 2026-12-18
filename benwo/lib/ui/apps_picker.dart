// 选 App：专注、见面、定时锁机时「还能用哪些 App」。
import 'package:material_ui/material_ui.dart';

import '../guard/guard.dart';
import 'common.dart';

/// 常用的「见面时也要用」的 App：付款、地图、相机
const meetFriendly = {
  'com.eg.android.AlipayGphone', 'com.tencent.mm', 'com.autonavi.minimap', 'com.baidu.BaiduMap', 'com.tencent.map',
  'com.android.camera', 'com.android.camera2', 'com.huawei.camera', 'com.hihonor.camera', 'com.oplus.camera', 'com.oppo.camera',
  'com.sec.android.app.camera', 'com.vivo.camera', 'com.google.android.GoogleCamera', 'com.xiaomi.camera', 'com.meizu.media.camera',
  'com.sankuai.meituan', 'com.dianping.v1',
};

class AppsPickerPage extends StatefulWidget {
  final String title, hint;
  final List<String> selected;
  const AppsPickerPage({super.key, required this.title, required this.selected, this.hint = ''});
  @override
  State<AppsPickerPage> createState() => _AppsPickerPageState();
}

class _AppsPickerPageState extends State<AppsPickerPage> {
  late final Set<String> sel = widget.selected.toSet();
  List<AppInfo> apps = [];
  bool loading = true;
  String q = '';

  @override
  void initState() {
    super.initState();
    Guard.listApps().then((a) {
      if (!mounted) return;
      setState(() {
        apps = a;
        loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = apps.where((a) => q.isEmpty || a.label.contains(q)).toList()
      ..sort((x, y) {
        final sx = sel.contains(x.pkg) ? 0 : 1, sy = sel.contains(y.pkg) ? 0 : 1;
        return sx != sy ? sx - sy : x.label.compareTo(y.label);
      });
    return Tinted(color: Ac.green, child: Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(sel.toList()), child: Text('好了（${sel.length}）')),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        if (widget.hint.isNotEmpty) Muted(widget.hint),
        const SizedBox(height: 10),
        TextField(onChanged: (v) => setState(() => q = v.trim()), decoration: const InputDecoration(hintText: '搜索 App', prefixIcon: Icon(Icons.search))),
        const SizedBox(height: 8),
        if (loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
        ...list.map((a) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: sel.contains(a.pkg),
              onChanged: (v) => setState(() => v == true ? sel.add(a.pkg) : sel.remove(a.pkg)),
              title: Text(a.label),
              subtitle: Muted(categoryNames[a.category] ?? '其他'),
            )),
      ]),
    ));
  }
}

/// 把包名变成 App 名字（找不到就显示包名）
Future<String> appNames(List<String> pkgs) async {
  if (pkgs.isEmpty) return '只有电话、短信、闹钟';
  final apps = await Guard.listApps();
  final m = {for (final a in apps) a.pkg: a.label};
  return pkgs.map((p) => m[p] ?? p).join('、');
}
