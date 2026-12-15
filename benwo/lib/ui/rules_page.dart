// 自控规则（安卓）：每日额度、连续使用就休息、屏蔽页面。
// 额度和连续使用按「类别」算：本地大脑打开时，连微信里的视频号也会算进「短视频」。
import 'package:material_ui/material_ui.dart';

import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';

const _limitCats = ['shortvideo', 'feed', 'video', 'game', 'shopping'];

class RulesPage extends StatefulWidget {
  final AppStore store;
  const RulesPage({super.key, required this.store});
  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  Future<void> _save() async {
    await widget.store.save();
    if (mounted) setState(() {});
  }

  Future<void> _addPage() async {
    final picked = await Navigator.of(context)
        .push<List<String>>(MaterialPageRoute(builder: (_) => const AppsPickerPage(title: '在哪个 App 里屏蔽页面', selected: [], hint: '选一个 App，比如微信。')));
    if (picked == null || picked.isEmpty || !mounted) return;
    final pkg = picked.first;
    final apps = await Guard.listApps();
    final label = apps.firstWhere((a) => a.pkg == pkg, orElse: () => AppInfo(pkg, pkg, 'other')).label;
    if (!mounted) return;
    final word = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('屏蔽「$label」里的页面'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('写一个只会出现在那个页面上的词。比如屏蔽微信的视频号，可以写那个页面顶部一定会出现的字。'),
          const SizedBox(height: 10),
          TextField(controller: word, decoration: const InputDecoration(hintText: '比如：视频号')),
          const SizedBox(height: 8),
          const Muted('页面上出现这个词时，本我会自动按返回键退出。写得太常见（比如「我」）会误伤别的页面。'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('添加')),
        ],
      ),
    );
    if (ok != true || word.text.trim().isEmpty) return;
    widget.store.guard.pages.add({'pkg': pkg, 'label': label, 'word': word.text.trim()});
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.store.guard;
    return Scaffold(
      appBar: AppBar(title: const Text('自控规则')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        const Muted('给最容易停不下来的内容定规矩。到了就锁住，真有急事可以等 30 秒、写理由，临时用 2 分钟。'),
        const H2('每日额度'),
        const Muted('每天最多用多久。按类别算，比如抖音和快手加起来算「短视频」。'),
        const SizedBox(height: 8),
        ..._limitCats.map((c) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(categoryNames[c] ?? c, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Wrap(
                    spacing: 6,
                    children: [0, 15, 30, 60, 90, 120]
                        .map((m) => ChoiceChip(
                            label: Text(m == 0 ? '不限' : '$m 分钟'),
                            selected: (g.limits[c] ?? 0) == m,
                            onSelected: (_) {
                              g.limits[c] = m;
                              _save();
                            }))
                        .toList()),
              ]),
            )),
        const H2('连续使用就休息'),
        const Muted('短视频、信息流、视频、游戏、购物连着刷到时间，就强制休息一会儿。大脑在连续刺激下越刷越停不下来，中间断一下最有用。'),
        const SizedBox(height: 8),
        const Text('连续刷多久', style: TextStyle(fontWeight: FontWeight.w700)),
        Wrap(
            spacing: 6,
            children: [0, 10, 15, 20, 30, 45]
                .map((m) => ChoiceChip(
                    label: Text(m == 0 ? '不限' : '$m 分钟'),
                    selected: g.contPlay == m,
                    onSelected: (_) {
                      g.contPlay = m;
                      _save();
                    }))
                .toList()),
        if (g.contPlay > 0) ...[
          const SizedBox(height: 8),
          const Text('然后休息多久', style: TextStyle(fontWeight: FontWeight.w700)),
          Wrap(
              spacing: 6,
              children: [5, 10, 15, 20, 30]
                  .map((m) => ChoiceChip(
                      label: Text('$m 分钟'),
                      selected: g.contRest == m,
                      onSelected: (_) {
                        g.contRest = m;
                        _save();
                      }))
                  .toList()),
        ],
        const H2('屏蔽页面'),
        const Muted('只屏蔽 App 里的某个页面，别的照常用。比如微信能聊天，但进不了视频号。'),
        const SizedBox(height: 8),
        ...g.pages.map((x) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${x['label']} · 「${x['word']}」'),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: '删除',
                  onPressed: () {
                    g.pages.remove(x);
                    _save();
                  }),
            )),
        OutlinedButton(onPressed: _addPage, child: const Text('添加要屏蔽的页面')),
      ]),
    );
  }
}
