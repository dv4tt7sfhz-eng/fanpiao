// 「自己」：工具箱和设置。
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'brain_page.dart';
import 'common.dart';
import 'goal_form.dart';
import 'grow_page.dart';
import 'growth.dart';
import 'guard_page.dart';
import 'habits.dart';
import 'library.dart';
import 'lock_pages.dart';
import 'practice.dart';
import 'save_brain.dart';
import 'scroll_apps.dart';
import 'settings.dart';
import 'urge.dart';

class MinePage extends StatefulWidget {
  final AppStore store;

  /// 首页下面那一页：不要返回键
  final bool root;
  const MinePage({super.key, required this.store, this.root = false});
  @override
  State<MinePage> createState() => MinePageState();
}

class MinePageState extends State<MinePage> {
  Map<String, dynamic> data = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final d = await Guard.roads();
    if (mounted) setState(() => data = d);
  }

  void _push(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) => refresh());

  Widget _row(IconData icon, String title, VoidCallback onTap, {String? sub}) =>
      GroupRow(leading: Icon(icon, color: kAccent, size: 22), title: title, subtitle: sub, onTap: onTap);

  Future<bool> _confirm(String title, String body, String yes, {bool danger = false}) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => MetalDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes, style: danger ? const TextStyle(color: kDanger) : null)),
          ],
        ),
      ) ==
      true;

  Future<void> _op(String op, String done) async {
    final r = await Guard.roadsDo({'op': op});
    await refresh();
    if (mounted) toast(context, r.isEmpty ? done : r);
  }

  Future<void> _moved() async {
    if (await _confirm('换环境了', '新习惯从最小的重新练，门保持原来那么紧。', '好')) await _op('moved', '好了，从最小的开始。');
  }

  Future<void> _clear() async {
    if (await _confirm('删除全部记录？', '三条路、用量、分析、「在做什么」、日记和救大脑的次数都会删掉，不能恢复。目标、计划、习惯、养的动物和设置保留。', '删除', danger: true)) {
      widget.store.diaries.clear();
      widget.store.saves.clear();
      await widget.store.save();
      await _op('clear', '记录删掉了。');
    }
  }

  Future<void> _reviewTime() async {
    final s = widget.store;
    final p = (s.reviewAt.isEmpty ? '21:30' : s.reviewAt).split(':');
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 21, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
    if (r == null) return;
    s.reviewAt = '${pad2(r.hour)}:${pad2(r.minute)}';
    await s.save();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final p = s.profile;
    return ScenePage(title: '自己', line: '本我只听你的', root: widget.root, children: [
      const SectionLabel('工具箱', top: 0),
      GroupList(children: [
        _row(CupertinoIcons.heart, '救大脑', () => unawaited(openSave(context, s)), sub: '停不下来就点它，先断开 3 分钟'),
        _row(CupertinoIcons.paw, '动物升阶', () => _push(GrowPage(store: s)), sub: s.animal.isEmpty ? '挑一只，每天做一件小事' : s.animal),
        _row(CupertinoIcons.timer, '专注锁机', () => _push(FocusPage(store: s))),
        _row(CupertinoIcons.person_2, '见面模式', () => _push(MeetPage(store: s))),
        if (Guard.android || Guard.win) _row(CupertinoIcons.alarm, '定时锁机', () => _push(SchedulesPage(store: s))),
        _row(CupertinoIcons.wind, '冲动冲浪', () => _push(UrgePage(store: s))),
        _row(CupertinoIcons.circle, '留白', () => _push(PracticePage(store: s, mode: 'blank'))),
        _row(CupertinoIcons.book, '阅读', () => _push(PracticePage(store: s, mode: 'read'))),
        _row(CupertinoIcons.checkmark_circle, '我的习惯', () => _push(HabitsPage(store: s))),
        _row(CupertinoIcons.person, '大五人格和小挑战', () => _push(GrowthPage(store: s))),
        _row(CupertinoIcons.lightbulb, '脑科学 1000 条', () => _push(const LibraryPage())),
      ]),
      const SectionLabel('设置'),
      GroupList(children: [
        _row(CupertinoIcons.moon, '作息', () => _push(GoalFormPage(store: s, profileOnly: true)), sub: p == null ? '还没填' : '${p.sleep} 睡，${p.wake} 起'),
        if (Guard.ios) _row(CupertinoIcons.eye, '共享屏幕', () => Guard.open('share'), sub: '看到了什么、怎么看、删记录'),
        if (Guard.ios) _row(CupertinoIcons.square_stack_3d_up, '点开抖音时先到这里', () => Guard.open('shortcut'), sub: '用快捷指令，设一次就行'),
        _row(CupertinoIcons.square_grid_2x2, Guard.win ? '刷的软件和网站' : '刷的 App', () => _push(ScrollAppsPage(store: s))),
        _row(CupertinoIcons.arrow_2_circlepath, '换环境了', _moved, sub: '开学、放假、搬家的时候点'),
        _row(CupertinoIcons.shield, '守护和权限', () => _push(GuardPage(store: s))),
        if (!Guard.win) _row(CupertinoIcons.device_phone_portrait, '本地大脑', () => _push(BrainPage(store: s)), sub: s.brain.enabled ? '已打开' : '没打开'),
        _row(CupertinoIcons.cloud, '云端 AI', () => _push(AiSettingsPage(store: s)), sub: s.llm.ready ? s.llm.model : '没有设置'),
        _row(CupertinoIcons.bell, '提醒', _reviewTime, sub: s.reviewAt.isEmpty ? '不提醒复盘' : '每天 ${s.reviewAt} 提醒复盘'),
        GroupRow(
          leading: const Icon(CupertinoIcons.play_rectangle, color: kAccent, size: 22),
          title: '画面会动',
          subtitle: '关掉更省电',
          onTap: () async {
            final still = !SceneView.stillness.value;
            SceneView.stillness.value = still;
            (await SharedPreferences.getInstance()).setBool('sceneStill', still);
          },
          trailing: ValueListenableBuilder(
            valueListenable: SceneView.stillness,
            builder: (_, still, _) => Flip(
                value: !still,
                onChanged: (v) async {
                  SceneView.stillness.value = !v;
                  (await SharedPreferences.getInstance()).setBool('sceneStill', !v);
                }),
          ),
        ),
        _row(CupertinoIcons.archivebox, '备份和恢复', () => _push(BackupPage(store: s))),
        _row(CupertinoIcons.lock, '隐私', () => _push(const PrivacyPage())),
        GroupRow(leading: const Icon(CupertinoIcons.trash, color: kDanger, size: 22), title: '删除全部记录', onTap: _clear),
      ]),
    ]);
  }
}
