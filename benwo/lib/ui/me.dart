// 「我的」页：切换和新建目标、修改作息、AI 设置（DeepSeek / 通义千问 / 本地大脑 / 自定义）、本地大脑、提醒、隐私说明。
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ai/llm.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'brain_page.dart';
import 'common.dart';
import 'goal_form.dart';
import 'habits.dart';

class MePage extends StatelessWidget {
  final AppStore store;
  final bool page;
  const MePage({super.key, required this.store, this.page = false});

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
        builder: (c) => AlertDialog(
          title: const Text('用备份覆盖现在的数据？'),
          content: const Text('现在手机里的目标、计划、打卡等会被备份里的内容替换，不能撤销。'),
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
    if (context.mounted) toast(context, '已经复制。可以粘贴到微信「文件传输助手」或备忘录里保存。');
  }

  Future<void> _pasteRestore(BuildContext context) async {
    final raw = (await Clipboard.getData('text/plain'))?.text;
    if (context.mounted) await _restore(context, raw);
  }

  Future<void> _delete(BuildContext context, Goal g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('删除这个目标？'),
        content: Text('「${g.title}」的计划和打卡记录都会删掉，不能恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除', style: TextStyle(color: Ac.red))),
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
    if (page) {
      return Tinted(color: Ac.pink, child: Scaffold(
        appBar: AppBar(title: const Text('我的')),
        body: ListenableBuilder(listenable: store, builder: (c, _) => _list(c, 8)),
      ));
    }
    return _list(context, MediaQuery.of(context).padding.top + 12);
  }

  Widget _list(BuildContext context, double top) {
    final c = Bw.of(context);
    final a = store.active;
    void go(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p));
    final days = store.lastBackup == 0 ? -1 : DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(store.lastBackup)).inDays;
    return Tinted(color: Ac.pink, child: ListView(padding: EdgeInsets.fromLTRB(20, top, 20, 40), children: [
      if (!page) Text('我的', style: Tx.largeTitle.copyWith(color: c.ink)),
      const Padding(
        padding: EdgeInsets.only(top: 4, bottom: 4),
        child: ImageCard(image: 'self', title: '做回真正的自己', sub: '目标、作息、习惯，都在这里', height: 180, alignment: Alignment(0, -0.35)),
      ),
      const SectionLabel('我的目标', top: 18),
      GroupList(children: [
        ...store.goals.map((g) => GroupRow(
              leading: Icon(g.id == a?.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: Ac.pink),
              title: g.title,
              subtitle: g.target.isEmpty ? '每周 ${g.days} 天，每天 ${g.minutes} 分钟' : g.target,
              trailing: IconButton(icon: Icon(Icons.delete_outline_rounded, color: c.ink3), tooltip: '删除', onPressed: () => _delete(context, g)),
              onTap: () {
                store.activeId = g.id;
                store.save();
              },
            )),
        GroupRow(
          leading: const Icon(Icons.add_circle_rounded, color: Ac.pink),
          title: '新目标',
          onTap: () => go(GoalFormPage(store: store)),
        ),
      ]),
      const SectionLabel('作息和 AI'),
      GroupList(children: [
        GroupRow(
          leading: const Icon3D('icon_clock', fallback: Icons.bedtime_rounded, size: 36),
          title: '我的作息',
          subtitle: store.profile?.describe() ?? '还没填',
          onTap: () => go(GoalFormPage(store: store, profileOnly: true)),
        ),
        GroupRow(
          leading: const Icon3D('icon_brain', fallback: Icons.auto_awesome_rounded, size: 36),
          title: 'AI 设置',
          subtitle: store.llm.local
              ? '本地大脑（离线）'
              : store.llm.ready
                  ? '${LlmConfig.presets[store.llm.provider]?[0] ?? '自定义'} · ${store.llm.model}'
                  : '还没填 API Key：有本地大脑就用本地大脑，没有就用内置模板',
          onTap: () => go(AiSettingsPage(store: store)),
        ),
        GroupRow(
          leading: const Icon3D('icon_chip', fallback: Icons.memory_rounded, size: 36),
          title: '本地大脑',
          subtitle: store.brain.enabled
              ? '已打开 · ${store.brain.model.isEmpty ? '自动选模型' : (store.brain.model == 'e4b' ? 'Gemma 4 E4B' : 'Gemma 4 E2B')}'
              : '装在手机里的 AI，不联网也能判断和做决定',
          onTap: () => go(BrainPage(store: store)),
        ),
        GroupRow(
          leading: const Icon3D('icon_habit', fallback: Icons.check_circle_rounded, size: 36),
          title: '习惯',
          subtitle: '${store.habits.where((h) => !h.archived).length} 个习惯',
          onTap: () => go(HabitsPage(store: store)),
        ),
      ]),
      const SectionLabel('提醒'),
      GroupList(children: [
        GroupRow(
          leading: const Icon3D('icon_review', fallback: Icons.edit_note_rounded, size: 36),
          title: '晚上复盘提醒',
          value: store.reviewAt.isEmpty ? '不提醒' : '每天 ${store.reviewAt}',
          onTap: () async {
            final p = (store.reviewAt.isEmpty ? '21:30' : store.reviewAt).split(':');
            final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
            if (r == null) return;
            store.reviewAt = '${pad2(r.hour)}:${pad2(r.minute)}';
            await store.save();
          },
        ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
        child: Text('提醒由「守护」服务发出，要在「守护」页打开通知权限。', style: Tx.footnote.copyWith(color: c.ink3)),
      ),
      const SectionLabel('备份和恢复'),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              days < 0 ? '还没有备份过。所有数据只存在这台手机里，换手机、重装之前一定要先备份。' : '上次备份：${days == 0 ? '今天' : '$days 天前'}',
              style: Tx.callout.copyWith(color: days < 0 ? Ac.red : c.ink)),
          const SizedBox(height: 12),
          if (Guard.android) ...[
            PrimaryButton('备份到手机的「下载/本我」文件夹', icon: Icons.download_rounded, onPressed: () => _backupFile(context)),
            const SizedBox(height: 10),
            GlassButton('从备份文件恢复', onPressed: () => _restoreFile(context)),
          ],
          Row(children: [
            Expanded(child: TextButton(onPressed: () => _copyBackup(context), child: const Text('复制备份内容'))),
            Expanded(child: TextButton(onPressed: () => _pasteRestore(context), child: const Text('用复制的内容恢复'))),
          ]),
          Text('备份里有目标、计划、打卡、习惯、复盘、人格测试、设置。为了安全，不包含 AI 的 API Key；拦截记录和用量也不在里面。',
              style: Tx.footnote.copyWith(color: c.ink2)),
        ]),
      ),
      const SectionLabel('隐私'),
      Glass(
        child: Text(
            '计划、打卡、复盘、人格测试和用量记录都存在你的手机里。\n'
            '会发给云端 AI 的只有：你的作息和目标（排计划时）、每小时的用量汇总（只有类别和分钟数）、每周的统计数字。\n'
            '屏幕上的文字和截图只在手机上用（交给图片小模型和本地大脑判断），不会上传，也不会保存。\n'
            '本地大脑的模型下载好以后，判断都在手机里完成，不需要联网。',
            style: Tx.footnote.copyWith(color: c.ink2, height: 1.6)),
      ),
    ]));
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
          const Muted('选一家国内大模型，填上你自己申请的 API Key。DeepSeek 在 platform.deepseek.com 申请；通义千问在阿里云百炼申请。\n'
              '也可以选「本地大脑（离线）」：用手机里的 Gemma 4 排计划、写报告，不花钱、不联网，但比较慢（排一次计划要 1~3 分钟）。没填 API Key 时，也会自动用本地大脑。'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: LlmConfig.presets.entries
                .map((e) => ChoiceChip(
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
          FilledButton(onPressed: _save, child: const Text('保存')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: testing ? null : _test, child: Text(testing ? '正在测试…' : '测试一下')),
          if (result.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Muted(result)),
          const SizedBox(height: 16),
          const Muted('API Key 只存在你的手机里。以后要把 App 给别人用时，应该改成由服务器统一调用 AI，不要把 Key 打包进 App。'),
        ]),
      );
}
