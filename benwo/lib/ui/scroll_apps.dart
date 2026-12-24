// 刷的 App：现在哪些算（短视频、信息流、视频、游戏，加上你自己加的），可以一个个关掉。
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';

const scrollCats = {'shortvideo', 'feed', 'video', 'game'};

class ScrollAppsPage extends StatefulWidget {
  final AppStore store;
  const ScrollAppsPage({super.key, required this.store});
  @override
  State<ScrollAppsPage> createState() => _ScrollAppsPageState();
}

class _ScrollAppsPageState extends State<ScrollAppsPage> {
  List<AppInfo> apps = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    Guard.listApps().then((a) {
      if (mounted) {
        setState(() {
          apps = a;
          loading = false;
        });
      }
    });
  }

  Future<void> _set(AppInfo a, bool on) async {
    final s = widget.store, g = s.guard;
    final byCat = scrollCats.contains(a.category);
    if (on) {
      s.keepScrolling(a.pkg);
      g.skipApps.remove(a.pkg);
      if (!byCat && !g.packages.contains(a.pkg)) g.packages.add(a.pkg);
      g.labels[a.pkg] = a.label;
    } else {
      if (byCat && !g.skipApps.contains(a.pkg)) g.skipApps.add(a.pkg);
      g.packages.remove(a.pkg);
    }
    await s.save();
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final picked = await Navigator.of(context)
        .push<List<String>>(MaterialPageRoute(builder: (_) => const AppsPickerPage(title: '加一个 App', selected: [], hint: '选你常常刷起来停不下的。')));
    if (picked == null) return;
    for (final pkg in picked) {
      final a = apps.where((x) => x.pkg == pkg).firstOrNull;
      if (a != null) await _set(a, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final s = widget.store, g = s.guard;
    final list = apps.where((a) => scrollCats.contains(a.category) || g.packages.contains(a.pkg) || g.skipApps.contains(a.pkg)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('刷的 App')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        Text(Guard.ios ? '共享屏幕认出这些 App 时会提醒你。iPhone 不让看装了哪些 App，这里是它认识的。' : '打开这些 App 时，换路页会出现。', style: Tx.callout.copyWith(color: t.ink2)),
        const SizedBox(height: 14),
        if (loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
        if (!loading && list.isEmpty) Glass(child: Text('还没有。点下面加一个。', style: Tx.callout.copyWith(color: t.ink2))),
        if (list.isNotEmpty)
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final a in list)
                Builder(builder: (_) {
                  final wait = s.leavingAt(a.pkg);
                  final on = wait == null && !g.skipApps.contains(a.pkg) && (scrollCats.contains(a.category) || g.packages.contains(a.pkg));
                  var sub = categoryNames[a.category] ?? '其他';
                  if (wait != null) {
                    final d = DateTime.fromMillisecondsSinceEpoch(wait);
                    sub = '冷静期：${d.month}月${d.day}日 ${pad2(d.hour)}:${pad2(d.minute)} 起不算';
                  }
                  return SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(a.label),
                    subtitle: Text(sub),
                    value: on,
                    onChanged: (v) => _set(a, v),
                  );
                }),
            ]),
          ),
        const SizedBox(height: 14),
        GlassButton('加一个 App', onPressed: loading ? null : _add),
      ]),
    );
  }
}
