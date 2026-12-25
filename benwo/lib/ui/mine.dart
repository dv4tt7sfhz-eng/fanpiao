// 「我」页：你的规律、工具箱、设置。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'brain_page.dart';
import 'common.dart';
import 'goal_form.dart';
import 'growth.dart';
import 'guard_page.dart';
import 'habits.dart';
import 'library.dart';
import 'lock_pages.dart';
import 'plan.dart';
import 'practice.dart';
import 'report.dart';
import 'review.dart';
import 'roads.dart';
import 'scroll_apps.dart';
import 'settings.dart';
import 'urge.dart';

/// 图里三种原因的颜色（累 / 无聊 / 躲事）
const _reasonColors = [kAccent, Color(0xFF8FA6B5), Color(0xFF4C5A66)];

/// rhythm 是 12 格（每两小时）× [累, 无聊, 躲事]
List<List<int>> rhythmOf(dynamic v) => List.generate(12, (i) {
      final row = v is List && i < v.length && v[i] is List ? v[i] as List : const [];
      return List.generate(3, (j) => j < row.length ? asInt(row[j]) : 0);
    });

String rhythmFinding(List<List<int>> r) {
  final totals = [for (final x in r) x[0] + x[1] + x[2]];
  if (totals.fold(0, (a, b) => a + b) < 5) return '再过几天，这里会告诉你什么时候最容易伸手。';
  var i = 0;
  for (var k = 1; k < 12; k++) {
    if (totals[k] > totals[i]) i = k;
  }
  var j = 0;
  for (var k = 1; k < 3; k++) {
    if (r[i][k] > r[i][j]) j = k;
  }
  return '你最常在 ${i * 2} 点到 ${i * 2 + 2} 点伸手，多半因为${roadNames[roadIds[j]]}。';
}

class MinePage extends StatefulWidget {
  final AppStore store;
  const MinePage({super.key, required this.store});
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
        builder: (c) => AlertDialog(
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
    if (await _confirm('删除全部记录？', '三条路的记录会全部删掉，不能恢复。目标、计划、习惯和设置保留。', '删除', danger: true)) await _op('clear', '记录删掉了。');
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
    return ScenePage(scene: 'mine', title: '我', line: rhythmFinding(rhythmOf(data['rhythm'])), root: true, children: [
      _chart(),
      const SectionLabel('工具箱'),
      GroupList(children: [
        _row(CupertinoIcons.timer, '专注锁机', () => _push(FocusPage(store: s))),
        _row(CupertinoIcons.person_2, '见面模式', () => _push(MeetPage(store: s))),
        if (Guard.android || Guard.win) _row(CupertinoIcons.alarm, '定时锁机', () => _push(SchedulesPage(store: s))),
        _row(CupertinoIcons.flag, '目标和计划', () => _push(PlanPage(store: s))),
        _row(CupertinoIcons.pencil_outline, '复盘', () => _push(DayReviewPage(store: s))),
        _row(CupertinoIcons.wind, '冲动冲浪', () => _push(UrgePage(store: s))),
        _row(CupertinoIcons.circle, '留白', () => _push(PracticePage(store: s, mode: 'blank'))),
        _row(CupertinoIcons.book, '阅读', () => _push(PracticePage(store: s, mode: 'read'))),
        _row(CupertinoIcons.checkmark_circle, '我的习惯', () => _push(HabitsPage(store: s))),
        _row(CupertinoIcons.chart_bar, '每周报告', () => _push(ReportPage(store: s))),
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
          trailing: ValueListenableBuilder(
            valueListenable: SceneView.stillness,
            builder: (_, still, _) => Switch(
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

  Widget _chart() {
    final t = Bw.of(context);
    final r = rhythmOf(data['rhythm']);
    final totals = [for (final x in r) x[0] + x[1] + x[2]];
    final max = totals.fold(1, (a, b) => a > b ? a : b);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('一天里什么时候伸手', style: Tx.footnote.copyWith(color: t.ink2)),
        const SizedBox(height: 16),
        SizedBox(
          height: 90,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 12; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (totals[i] == 0) Container(height: 3, color: t.fill),
                    for (var j = 2; j >= 0; j--)
                      if (r[i][j] > 0) Container(height: 90 * r[i][j] / max, color: _reasonColors[j]),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [for (final h in const [0, 6, 12, 18]) Expanded(child: Padding(padding: const EdgeInsets.only(left: 3), child: Text('$h', style: Tx.caption.copyWith(color: t.ink3))))]),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 6, children: [
          for (var j = 0; j < 3; j++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 9, height: 9, color: _reasonColors[j]),
              const SizedBox(width: 6),
              Text(roadNames[roadIds[j]]!, style: Tx.caption.copyWith(color: t.ink2)),
            ]),
        ]),
      ]),
    );
  }
}
