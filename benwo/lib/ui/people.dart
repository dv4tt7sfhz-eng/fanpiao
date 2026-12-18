// 找人聊天：想刷手机的时候，换成和一个真人联系。
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'lock_pages.dart';

class PeoplePage extends StatelessWidget {
  final AppStore store;
  const PeoplePage({super.key, required this.store});

  Future<void> _log(String who, String how) async {
    store.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'talk', text: '$how $who'));
    await store.save();
  }

  Future<void> _edit(BuildContext context, [Person? p]) async {
    final name = TextEditingController(text: p?.name ?? '');
    final phone = TextEditingController(text: p?.phone ?? '');
    final note = TextEditingController(text: p?.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(p == null ? '添加一个人' : '修改'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: '名字或称呼')),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '电话（可以不填）')),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(labelText: '备注（比如：高中同学、室友）')),
        ]),
        actions: [
          if (p != null)
            TextButton(
                onPressed: () {
                  store.people.removeWhere((x) => x.id == p.id);
                  Navigator.pop(c, true);
                },
                child: const Text('删除', style: TextStyle(color: Ac.green))),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('保存')),
        ],
      ),
    );
    if (ok != true) return;
    if (store.people.any((x) => x.id == p?.id) || p == null) {
      if (name.text.trim().isNotEmpty) {
        final x = p ?? Person(name: '');
        x
          ..name = name.text.trim()
          ..phone = phone.text.trim()
          ..note = note.text.trim();
        if (p == null) store.people.add(x);
      }
    }
    await store.save();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final talks = store.weekStats()['talkCount'] ?? 0;
        return Tinted(color: Ac.green, child: Scaffold(
          appBar: AppBar(title: const Text('找人聊天')),
          floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(context), icon: const Icon(Icons.person_add), label: const Text('添加')),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 100), children: [
            const Muted('想刷手机的时候，其实常常是想要「连接」。和一个真人说几句话，比刷 30 分钟视频更能让大脑满足。把你想多联系的人放在这里：家人、老朋友、室友。'),
            const SizedBox(height: 6),
            Muted('这周联系了 $talks 次。'),
            const SizedBox(height: 12),
            if (store.people.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Muted('还没有添加。点右下角添加一个人。'))),
            ...store.people.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Box(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                        IconButton(icon: const Icon(Icons.edit_outlined), tooltip: '修改', onPressed: () => _edit(context, p)),
                      ]),
                      if (p.note.isNotEmpty) Muted(p.note),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (Guard.android && p.phone.isNotEmpty)
                          FilledButton.tonal(
                              onPressed: () async {
                                await _log(p.name, '打电话给');
                                await Guard.dial(p.phone);
                              },
                              child: const Text('打电话')),
                        if (Guard.android && p.phone.isNotEmpty)
                          OutlinedButton(
                              onPressed: () async {
                                await _log(p.name, '发短信给');
                                await Guard.sms(p.phone);
                              },
                              child: const Text('发短信')),
                        if (Guard.android)
                          OutlinedButton(
                              onPressed: () async {
                                await _log(p.name, '发微信给');
                                if (!await Guard.launch('com.tencent.mm') && context.mounted) toast(context, '没找到微信');
                              },
                              child: const Text('发微信')),
                        OutlinedButton(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeetPage(store: store, who: p.name))),
                            child: const Text('约他见面')),
                      ]),
                    ]),
                  ),
                )),
            const H2('不知道说什么？'),
            const Text('· 「最近在忙什么？」\n· 「我刚看到一个东西，想起了你……」\n· 「这周有空一起吃个饭吗？」\n· 认真听，多问一句「然后呢？」'),
          ]),
        ));
      },
    );
  }
}
