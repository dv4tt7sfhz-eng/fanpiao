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
      builder: (c) => MetalDialog(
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
                child: const Text('删除', style: TextStyle(color: kDanger))),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('保存')),
        ],
      ),
    );
    if (ok != true) return;
    if (p == null && name.text.trim().isEmpty) {
      if (context.mounted) toast(context, '写个名字或称呼就行。');
      return;
    }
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
        return ScenePage(
          title: '找人聊天',
          bottom: PrimaryButton('添加', icon: Icons.person_add, onPressed: () => _edit(context)),
          children: [
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Muted('想刷时，和一个真人说几句。把想联系的人放在这里。'),
                const SizedBox(height: 6),
                Muted('这周联系了 $talks 次。'),
              ]),
            ),
            const SizedBox(height: R.gap),
            if (store.people.isEmpty) const Glass(child: Center(child: Muted('还没有人。点下面的「添加」。'))),
            ...store.people.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Glass(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                        IconButton(icon: const Icon(Icons.edit_outlined), tooltip: '修改', onPressed: () => _edit(context, p)),
                      ]),
                      if (p.note.isNotEmpty) Muted(p.note),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (Guard.android && p.phone.isNotEmpty)
                          PrimaryButton('打电话', expand: false, height: 44, onPressed: () async {
                            await _log(p.name, '打电话给');
                            await Guard.dial(p.phone);
                          }),
                        if (Guard.android && p.phone.isNotEmpty)
                          GlassButton('发短信', expand: false, height: 44, onPressed: () async {
                            await _log(p.name, '发短信给');
                            await Guard.sms(p.phone);
                          }),
                        if (Guard.android)
                          GlassButton('发微信', expand: false, height: 44, onPressed: () async {
                            // 打开了才算联系过
                            if (await Guard.launch('com.tencent.mm')) {
                              await _log(p.name, '发微信给');
                            } else if (context.mounted) {
                              toast(context, '没找到微信');
                            }
                          }),
                        GlassButton('约见面',
                            expand: false, height: 44, onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeetPage(store: store, who: p.name)))),
                      ]),
                    ]),
                  ),
                )),
            const SectionLabel('不知道说什么？'),
            const Glass(child: Text('· 「最近在忙什么？」\n· 「我刚看到一个东西，想起了你……」\n· 「这周有空一起吃个饭吗？」\n· 认真听，多问一句「然后呢？」')),
          ],
        );
      },
    );
  }
}
