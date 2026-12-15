// 「我的」页：切换和新建目标、修改作息、AI 设置（DeepSeek / 通义千问 / 自定义）、隐私说明。
import 'package:material_ui/material_ui.dart';

import '../ai/llm.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'common.dart';
import 'goal_form.dart';

class MePage extends StatelessWidget {
  final AppStore store;
  const MePage({super.key, required this.store});

  Future<void> _delete(BuildContext context, Goal g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('删除这个目标？'),
        content: Text('「${g.title}」的计划和打卡记录都会删掉，不能恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除', style: TextStyle(color: kRed))),
        ],
      ),
    );
    if (ok != true) return;
    store.goals.removeWhere((x) => x.id == g.id);
    if (store.activeId == g.id) store.activeId = store.goals.isEmpty ? null : store.goals.first.id;
    await store.save();
  }

  @override
  Widget build(BuildContext context) {
    final a = store.active;
    return ListView(padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 40), children: [
      const Text('我的', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      const H2('我的目标'),
      ...store.goals.map((g) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(g.id == a?.id ? Icons.radio_button_checked : Icons.radio_button_off, color: kRed),
            title: Text(g.title),
            subtitle: Muted(g.target.isEmpty ? '每周 ${g.days} 天，每天 ${g.minutes} 分钟' : g.target),
            onTap: () {
              store.activeId = g.id;
              store.save();
            },
            trailing: IconButton(icon: const Icon(Icons.delete_outline), tooltip: '删除', onPressed: () => _delete(context, g)),
          )),
      OutlinedButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoalFormPage(store: store))),
          child: const Text('新目标')),
      const H2('作息和 AI'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('我的作息'),
        subtitle: Muted(store.profile?.describe() ?? '还没填'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoalFormPage(store: store, profileOnly: true))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('AI 设置'),
        subtitle: Muted(store.llm.ready ? '${LlmConfig.presets[store.llm.provider]?[0] ?? '自定义'} · ${store.llm.model}' : '还没填 API Key，现在用的是内置模板'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiSettingsPage(store: store))),
      ),
      const H2('隐私'),
      const Muted('计划、打卡和用量记录都存在你的手机里。\n'
          '会发给 AI 的只有：你的作息和目标（排计划时）、每小时的用量汇总（只有类别和分钟数）、每周的统计数字。\n'
          '屏幕上的文字只在手机上用来判断类别，不会上传，也不会保存。'),
    ]);
  }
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('AI 设置')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
          const Muted('选一家国内大模型，填上你自己申请的 API Key。DeepSeek 在 platform.deepseek.com 申请；通义千问在阿里云百炼申请。'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: LlmConfig.presets.entries
                .map((e) => ChoiceChip(
                      label: Text(e.value[0]),
                      selected: provider == e.key,
                      onSelected: (_) => setState(() {
                        provider = e.key;
                        if (e.key != 'custom') {
                          base.text = e.value[1];
                          model.text = e.value[2];
                        }
                      }),
                    ))
                .toList(),
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('保存')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: testing ? null : _test, child: Text(testing ? '正在测试…' : '测试一下')),
          if (result.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Muted(result)),
          const SizedBox(height: 16),
          const Muted('API Key 只存在你的手机里。以后要把 App 给别人用时，应该改成由服务器统一调用 AI，不要把 Key 打包进 App。'),
        ]),
      );
}
