// 设置里的几个子页面：备份和恢复、隐私、云端 AI。
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ai/llm.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';

class BackupPage extends StatelessWidget {
  final AppStore store;
  const BackupPage({super.key, required this.store});

  String get _fileName {
    final d = DateTime.now();
    return '本我备份-${d.year}${pad2(d.month)}${pad2(d.day)}-${pad2(d.hour)}${pad2(d.minute)}.json';
  }

  Future<void> _backupFile(BuildContext context) async {
    try {
      final where = await Guard.backupSave(_fileName, store.exportBackup());
      store.lastBackup = DateTime.now().millisecondsSinceEpoch;
      await store.save();
      if (context.mounted) toast(context, '备份好了：$where');
    } catch (e) {
      if (context.mounted) toast(context, '备份失败：${'$e'.replaceFirst('Exception: ', '')}');
    }
  }

  Future<bool> _confirm(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => MetalDialog(
          title: const Text('用备份覆盖现在的数据？'),
          content: const Text('现在的目标、计划、打卡会换成备份里的，不能撤销。'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('恢复')),
          ],
        ),
      ) ==
      true;

  Future<void> _restore(BuildContext context, String? raw) async {
    if (raw == null || raw.trim().isEmpty || !context.mounted) return;
    if (!await _confirm(context)) return;
    final err = await store.importBackup(raw);
    if (context.mounted) toast(context, err ?? '恢复好了。');
  }

  Future<void> _restoreFile(BuildContext context) async {
    final raw = await Guard.backupPick();
    if (context.mounted) await _restore(context, raw);
  }

  Future<void> _copyBackup(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: store.exportBackup()));
    store.lastBackup = DateTime.now().millisecondsSinceEpoch;
    await store.save();
    if (context.mounted) toast(context, '复制好了。粘到微信「文件传输助手」里存着。');
  }

  Future<void> _pasteRestore(BuildContext context) async {
    final raw = (await Clipboard.getData('text/plain'))?.text;
    if (context.mounted) await _restore(context, raw);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) {
          final c = Bw.of(context);
          final days = store.lastBackup == 0 ? -1 : DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(store.lastBackup)).inDays;
          return ScenePage(title: '备份和恢复', children: [
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                    days < 0 ? '还没有备份过。所有数据只存在这台${Guard.dev}里，换${Guard.dev}、重装之前一定要先备份。' : '上次备份：${days == 0 ? '今天' : '$days 天前'}',
                    style: Tx.callout.copyWith(color: c.ink)),
                const SizedBox(height: 12),
                if (Guard.android || Guard.win) ...[
                  PrimaryButton('备份到${Guard.win ? '' : '手机的'}「下载/本我」文件夹', icon: Icons.download_rounded, onPressed: () => _backupFile(context)),
                  const SizedBox(height: 10),
                  GlassButton('从备份文件恢复', onPressed: () => _restoreFile(context)),
                ],
                Row(children: [
                  Expanded(child: TextButton(onPressed: () => _copyBackup(context), child: const Text('复制备份内容'))),
                  Expanded(child: TextButton(onPressed: () => _pasteRestore(context), child: const Text('用复制的内容恢复'))),
                ]),
                const More('备份里有目标、计划、打卡、习惯、复盘、日记、人格测试、救大脑的次数、养的动物、设置。为了安全，不包含 AI 的 API Key；拦截记录和用量也不在里面。', label: '备份里有什么'),
              ]),
            ),
          ]);
        });
}

const privacyIos = '目标、计划、习惯、复盘、人格测试和三条路的记录都存在你的手机里。\n'
    '共享屏幕：图认完字马上丢掉，不录像、不录音、不联网。留下的是 App 名字、类别、大概什么内容、一句标题和划了几下，7 天后自动删，随时能一条条删。聊天只记「聊天」，付款和密码页整页不记。\n'
    '只有你填了云端 AI 的 API Key，下面这些才会发给它：\n'
    '· 作息、上课时间和目标（排计划时，包括任务完成情况，和你为调整计划写的话）；\n'
    '· 三条路的次数、时段、阶段和新习惯的名字。\n'
    '· 你跟光球说的话，连同目标、作息、这三天的计划和三条路上换的新习惯（问「为什么拦我」时，只在手机里回答，不发）。\n'
    '· 你点「写成日记」时：每个时段各类别几分钟、大概看的什么（比如「看线性代数网课」），和这天专注、做完的事。第一次发之前会先给你看。\n'
    '· 你点「让 AI 看看今天」或「生成本周体检报告」时：各类别看了几分钟、内容大概是哪几种、划了几下。\n'
    '标题、聊天和画面永远不发。\n'
    '说话的声音不保存。手机自己认不了中文时，会先问你，你点了「可以」才交给系统的识别服务。';

const privacyText = '目标、计划、习惯、复盘、人格测试、三条路的记录和用量都存在你的手机里。\n'
    '只有你填了云端 AI 的 API Key，下面这些才会发给它：\n'
    '· 作息、上课时间和目标（排计划时，包括任务完成情况，和你为调整计划写的话）；\n'
    '· 每小时的用量分类和分钟数，连同目标、今天的任务做完几个；\n'
    '· 三条路的次数、时段、阶段和新习惯的名字，原因猜错了几次。\n'
    '· 你跟光球说的话，连同目标、作息、这三天的计划和三条路上换的新习惯（问「为什么拦我」时，只在手机里回答，不发）。\n'
    '· 你点「写成日记」时：每个时段各类别几分钟、大概看的什么（比如「看线性代数网课」），和这天专注、做完的事。第一次发之前会先给你看。\n'
    'App 的名字、屏幕上的文字、截图、色情内容的记录、你放进来的书，都只留在手机上。\n'
    '说话的声音不保存。手机自己认不了中文时，会先问你，你点了「可以」才交给系统的识别服务。\n'
    '本地大脑下载好以后，判断都在手机里完成，不需要联网。';

const privacyWin = '目标、计划、习惯、复盘、人格测试、三条路的记录和用量都存在这台电脑里。\n'
    '它看最前面的软件和窗口标题，认出来以后只留下名字、类别和用了多久。标题和网址不保存。\n'
    '你在换路页上写的开头，存在「文档 / 本我」里，只有你能看到。\n'
    '只有你填了云端 AI 的 API Key，下面这些才会发给它：\n'
    '· 作息、上课时间和目标（排计划时，包括任务完成情况，和你为调整计划写的话）；\n'
    '· 每小时一次（自动）：上一小时各类别几分钟、这周三条路的次数，连同目标、今天的任务做完几个；\n'
    '· 生成每周报告时：各类别用了几分钟、三条路的次数和时段、新习惯的名字。\n'
    '· 你跟光球说的话，连同目标、作息、这三天的计划和三条路上换的新习惯（问「为什么拦我」时，只在电脑里回答，不发）。\n'
    '· 你点「写成日记」时：每个时段各类别几分钟、大概看的什么（比如「看线性代数网课」），和这天专注、做完的事。第一次发之前会先给你看。\n'
    '软件的名字、标题、成人内容的记录、你放进来的书，都只留在这台电脑上。';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) => ScenePage(title: '隐私', children: [
        Glass(child: Text(Guard.win ? privacyWin : (Guard.ios ? privacyIos : privacyText), style: Tx.callout.copyWith(color: Bw.of(context).ink, height: 1.8))),
      ]);
}

class AiSettingsPage extends StatefulWidget {
  final AppStore store;
  const AiSettingsPage({super.key, required this.store});
  @override
  State<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends State<AiSettingsPage> {
  late final c = widget.store.llm;
  late String provider = c.provider;
  late final base = TextEditingController(text: c.baseUrl);
  late final model = TextEditingController(text: c.model);
  late final key = TextEditingController(text: c.apiKey);
  bool testing = false, show = false;
  String result = '';

  LlmConfig _current() => LlmConfig(provider: provider, baseUrl: base.text.trim(), model: model.text.trim(), apiKey: key.text.trim());

  Future<void> _save() async {
    widget.store.llm = _current();
    await widget.store.save();
    if (mounted) toast(context, '已保存');
  }

  Future<void> _test() async {
    setState(() {
      testing = true;
      result = '';
    });
    try {
      final r = await Llm.test(_current());
      result = '连接成功：$r';
    } catch (e) {
      result = '$e';
    }
    if (mounted) setState(() => testing = false);
  }

  @override
  Widget build(BuildContext context) => AskLeave(dirty: () => jsonEncode(_current().toJson()) != jsonEncode(widget.store.llm.toJson()), child: ScenePage(title: '云端 AI', children: [
          Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Muted('选一家 AI，填上你的 API Key（调用它用的密码）。'),
            More('DeepSeek 的 Key 在 platform.deepseek.com 申请；通义千问的在阿里云百炼申请。'
                '${Guard.android ? '\n「本地大脑（离线）」用手机里的 AI 模型排计划、写报告，不花钱、不联网，排一次要 1~3 分钟。没填 Key 时自动用它。' : ''}', label: '怎么申请'),
          ])),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: LlmConfig.presets.entries
                .where((e) => e.key != 'local' || Guard.android)
                .map((e) => Pick(height: 44, 
                      label: Text(e.value[0]),
                      selected: provider == e.key,
                      onSelected: (_) => setState(() {
                        provider = e.key;
                        if (e.key != 'custom' && e.key != 'local') {
                          base.text = e.value[1];
                          model.text = e.value[2];
                        }
                      }),
                    ))
                .toList(),
          ),
          const SizedBox(height: 14),
          if (provider != 'local') ...[
          TextField(controller: base, decoration: const InputDecoration(labelText: '接口地址')),
          const SizedBox(height: 12),
          TextField(controller: model, decoration: const InputDecoration(labelText: '模型名')),
          const SizedBox(height: 12),
          TextField(
            controller: key,
            obscureText: !show,
            decoration: InputDecoration(
              labelText: 'API Key',
              suffixIcon: IconButton(icon: Icon(show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => show = !show)),
            ),
          ),
          ],
          const SizedBox(height: 16),
          PrimaryButton('保存', onPressed: _save),
          const SizedBox(height: 10),
          GlassButton(testing ? '正在测试…' : '测试一下', onPressed: testing ? null : _test),
          if (result.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Muted(result)),
          const SizedBox(height: 16),
          Hint('API Key 只存在你的${Guard.dev}里。'),
      ]));
}
