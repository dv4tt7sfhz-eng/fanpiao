// 第一次打开：五步，一屏一件事。不需要先写目标。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'roads.dart';

class SetupPage extends StatefulWidget {
  final AppStore store;
  const SetupPage({super.key, required this.store});
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> with WidgetsBindingObserver {
  static const steps = 5;
  int step = 0;
  late String sleep = widget.store.profile?.sleep ?? '23:00';
  late String wake = widget.store.profile?.wake ?? '06:30';
  Map<String, dynamic> status = {}, peaks = {}, data = {};
  final chosen = <String, String>{};
  String studyApp = '', studyLabel = '';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final st = await Guard.status();
    final p = await Guard.usagePeaks();
    final d = await Guard.roads();
    final label = await appLabel('${d['studyApp'] ?? ''}');
    if (!mounted) return;
    setState(() {
      status = st;
      peaks = p;
      data = d;
      if (studyApp.isEmpty) {
        studyApp = '${d['studyApp'] ?? ''}';
        studyLabel = label;
      }
    });
  }

  String _chosen(String road) => chosen[road] ?? '${roadOf(data, road)?['habit'] ?? habitsOf(data, road).first['k']}';

  Future<void> _time(bool isSleep) async {
    final p = (isSleep ? sleep : wake).split(':');
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(p.first) ?? 23, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
    if (r != null && mounted) setState(() => isSleep ? sleep = '${pad2(r.hour)}:${pad2(r.minute)}' : wake = '${pad2(r.hour)}:${pad2(r.minute)}');
  }

  Future<void> _choose(String road, Map habit) async {
    final k = '${habit['k']}';
    if (habit['kind'] == 'app') {
      final a = await pickStudyApp(context, studyApp);
      if (!mounted) return;
      if (a != null) {
        final err = await Guard.roadsDo({'op': 'app', 'pkg': a.pkg, 'label': a.label});
        if (!mounted) return;
        if (err.isNotEmpty) toast(context, err);
        studyApp = a.pkg;
        studyLabel = a.label;
      } else if (studyApp.isEmpty) {
        return; // 没选 App：保持原来的选择
      }
    }
    setState(() => chosen[road] = k);
  }

  Future<void> _next() async {
    if (step == 1) {
      final s = widget.store;
      final p = s.profile ??= Profile();
      p.sleep = sleep;
      p.wake = wake;
      await s.save();
    }
    if (step < steps - 1) {
      if (mounted) setState(() => step++);
      _load();
      return;
    }
    if (saving) return;
    saving = true;
    for (final road in roadIds) {
      await Guard.roadsDo({'op': 'habit', 'road': road, 'k': _chosen(road)});
    }
    widget.store.roadsReady = true;
    await widget.store.save();
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final body = switch (step) {
      0 => _hello(t),
      1 => _times(t),
      2 => _switches(t),
      3 => _peaks(t),
      _ => _three(t),
    };
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step > 0) setState(() => step--);
      },
      child: Scaffold(
        backgroundColor: t.canvas,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              width: double.infinity,
              height: 52,
              child: Stack(alignment: Alignment.center, children: [
                if (step > 0)
                  Positioned(
                    left: 8,
                    child: IconButton(tooltip: '返回', icon: const Icon(CupertinoIcons.back), onPressed: () => setState(() => step--)),
                  ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < steps; i++)
                    Container(width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 4), decoration: BoxDecoration(shape: BoxShape.circle, color: i == step ? kAccent : t.fill)),
                ]),
              ]),
            ),
            Expanded(
              child: ListView(key: ValueKey(step), padding: const EdgeInsets.fromLTRB(24, 20, 24, 24), children: body),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(children: [
                PrimaryButton(step == 0 ? '开始' : (step == steps - 1 ? '就这样' : '下一步'), onPressed: _next),
                if (step == steps - 1)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text('头 3 天只看不拦。', style: Tx.footnote.copyWith(color: t.ink2))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _title(Bw t, String s) => Padding(padding: const EdgeInsets.only(bottom: 20), child: Text(s, style: Tx.title1.copyWith(color: t.ink)));

  List<Widget> _hello(Bw t) => [
        const SizedBox(height: 60),
        _title(t, '手伸过去的那一秒'),
        Text('你刷手机，常常是因为身体在要一样东西：休息、投入，或者好受一点。本我会在那一秒，带你去真的有的地方。',
            style: Tx.body.copyWith(color: t.ink2, fontSize: 17, height: 1.8)),
      ];

  List<Widget> _times(Bw t) {
    Widget row(String label, String value, bool isSleep) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            onTap: () => _time(isSleep),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
              Text(label, style: Tx.headline.copyWith(color: t.ink2)),
              Text(value, style: Tx.number(44, color: t.ink, weight: FontWeight.w300)),
            ]),
          ),
        );
    return [_title(t, '你几点睡，几点起？'), row('睡觉', sleep, true), row('起床', wake, false)];
  }

  List<Widget> _switches(Bw t) {
    Widget row0(String title, bool on, VoidCallback tap) => GroupRow(
          title: title,
          onTap: tap,
          trailing: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: on
                ? const Icon(CupertinoIcons.checkmark_circle_fill, color: kAccent)
                : Text('去打开', style: Tx.callout.copyWith(color: kAccent, fontWeight: FontWeight.w600)),
          ),
        );
    Widget row(String title, bool on, String what) => row0(title, on, () async {
          await Guard.open(what);
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) await _load();
        });
    if (Guard.ios) {
      return [
        _title(t, '让它看得见'),
        GroupList(children: [
          row('通知', status['notify'] == true, 'notify'),
          row('共享屏幕', status['watching'] == true, 'share'),
          GroupRow(title: '点开抖音时先到这里', subtitle: '用快捷指令，设一次就行', onTap: () => Guard.open('shortcut')),
          if (status['canLock'] == true)
            row0('真的锁住刷的 App', status['authorized'] == true && asInt(status['selected']) > 0, () async {
              if (status['authorized'] != true && !await Guard.requestAuth()) {
                if (mounted) toast(context, '没有拿到「屏幕使用时间」权限，可以以后再开。');
                return;
              }
              if (await Guard.pickApps() > 0) await Guard.setShield(true);
              await _load();
            }),
        ]),
        const SizedBox(height: 16),
        Text('共享屏幕：它每隔一会儿看一眼，认出你在刷什么。只在这台手机里看，不录像、不上传，屏幕上方会一直有红点，随时能停。', style: Tx.callout.copyWith(color: t.ink2)),
        const SizedBox(height: 10),
        Text('都可以稍后在「我」里打开。', style: Tx.footnote.copyWith(color: t.ink2)),
      ];
    }
    return [
      _title(t, '打开这几个开关'),
      GroupList(children: [
        row('无障碍（必须）', status['accessibility'] == true, 'accessibility'),
        row('显示在上层（必须）', status['overlay'] == true, 'overlay'),
        row('使用记录', status['usage'] == true, 'usage'),
        row('通知', status['notify'] == true, 'notify'),
        row('电池不限制', status['battery'] == true, 'battery'),
      ]),
      if (status['accessibility'] != true) ...[
        const SizedBox(height: 16),
        Text('无障碍没开，它就不会出现。可以稍后在「我」里打开。', style: Tx.callout.copyWith(color: t.ink2)),
      ],
      if ('${status['popTip'] ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('${status['popTip']}', style: Tx.callout.copyWith(color: t.ink)),
        const SizedBox(height: 10),
        GlassButton('去本我的设置', expand: false, height: 42, onPressed: () => Guard.open('app')),
      ],
    ];
  }

  List<Widget> _peaks(Bw t) {
    final list = peaks['granted'] == true ? asMaps(peaks['peaks']).take(3).toList() : <Map>[];
    return [
      _title(t, '你最常刷的时刻'),
      if (list.isEmpty) Text(Guard.ios ? '还没有记录。共享屏幕开着刷一会儿，它就会知道。' : '还没有记录。头 3 天它会自己看。', style: Tx.body.copyWith(color: t.ink2, fontSize: 17)),
      for (final p in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Text('${asInt(p['h'])} 点左右，平均 ${asInt(p['min'])} 分钟', style: Tx.title2.copyWith(color: t.ink, fontWeight: FontWeight.w500)),
        ),
    ];
  }

  List<Widget> _three(Bw t) => [
        _title(t, '三条路'),
        for (final road in roadIds)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(roadNames[road]!, style: Tx.title3.copyWith(color: t.ink)),
                const SizedBox(height: 2),
                Text(roadNeeds[road]!, style: Tx.callout.copyWith(color: t.ink2)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final h in habitsOf(data, road))
                    ChoiceChip(
                      label: Text(h['kind'] == 'app' && studyLabel.isNotEmpty ? '打开$studyLabel' : '${h['name']}'),
                      selected: _chosen(road) == h['k'],
                      showCheckmark: false,
                      onSelected: (_) => _choose(road, h),
                    ),
                ]),
              ]),
            ),
          ),
      ];
}
