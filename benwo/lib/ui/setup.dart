// 第一次打开：五步，一屏一件事。不需要先写目标。灯球先浮在湖上打个招呼，然后升到上面陪着。
import 'dart:async';
import 'dart:math' as math;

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

  void _to(int n) {
    Lamp.me.turn(n > step ? 1 : -1);
    setState(() => step = n);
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
      if (mounted) _to(step + 1);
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
  Widget build(BuildContext context) => Roomy(builder: _screen);

  Widget _screen(BuildContext context) {
    final t = Bw.of(context);
    final body = switch (step) {
      0 => _hello(t),
      1 => _times(t),
      2 => _switches(t),
      3 => _peaks(t),
      _ => _three(t),
    };
    final wide = isWide(context);
    final pad = MediaQuery.paddingOf(context);
    final dots = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < steps; i++)
        AnimatedContainer(
          duration: M.normal,
          curve: M.curve,
          width: i == step ? 22 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: i == step ? Colors.white : const Color(0x59FFFFFF)),
        ),
    ]);
    final foot = Column(mainAxisSize: MainAxisSize.min, children: [
      PrimaryButton(step == 0 ? '开始' : (step == steps - 1 ? '就这样' : '下一步'), onPressed: _next),
      if (step == steps - 1) Padding(padding: const EdgeInsets.only(top: 10), child: Text('头 3 天只看不拦。', style: Tx.footnote.copyWith(color: t.ink2))),
    ]);
    // 竖着的平板：内容最宽 600，居中
    final side = wide ? 0.0 : math.max(0.0, (MediaQuery.sizeOf(context).width - 648) / 2);
    // 字晚一点出来：先等灯球走到
    final page = AnimatedSwitcher(
      duration: Duration(milliseconds: SceneView.still ? 0 : 900),
      reverseDuration: Duration(milliseconds: SceneView.still ? 0 : 220),
      layoutBuilder: (c, prev) => Stack(alignment: Alignment.center, children: [...prev, ?c]),
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a.drive(CurveTween(curve: const Interval(0.45, 1, curve: Curves.easeOut))),
        child: SlideTransition(position: a.drive(Tween(begin: const Offset(0, 0.03), end: Offset.zero).chain(CurveTween(curve: const Interval(0.40, 1, curve: Curves.easeOutCubic)))), child: c),
      ),
      child: ListView(
        key: ValueKey(step),
        padding: EdgeInsets.fromLTRB(24 + side, wide ? 0 : pad.top + (step == 0 ? 0 : 116), 24 + side, 24),
        shrinkWrap: wide,
        children: body,
      ),
    );
    final back = step > 0 ? RoundGlass(CupertinoIcons.back, tip: '返回', onTap: () => _to(step - 1)) : const SizedBox(width: 46, height: 46);
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step > 0) _to(step - 1);
      },
      child: LampSpot(
        step == 0 && !wide ? Spot.run : Spot.page,
        child: Scaffold(
          backgroundColor: LampStage.of(context) ? Colors.transparent : t.canvas,
          body: Stack(fit: StackFit.expand, children: [
            if (wide)
              Row(children: [
                const Spacer(flex: 2),
                Expanded(
                  flex: 3,
                  child: Stack(children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 76),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Flexible(child: page), Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 0), child: foot)]),
                        ),
                      ),
                    ),
                    Positioned(left: 0, right: 0, bottom: 36, child: Center(child: dots)),
                  ]),
                ),
              ])
            else ...[
              Column(children: [
                // 长的那一步往下滚：碰到按钮之前先淡掉
                Expanded(
                  child: ShaderMask(
                    shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.93, 1], colors: [Colors.white, Color(0x00FFFFFF)]).createShader(r),
                    child: page,
                  ),
                ),
                Padding(padding: EdgeInsets.fromLTRB(24 + side, 0, 24 + side, 18 + pad.bottom), child: foot),
              ]),
              Positioned(top: pad.top + 12, left: 14, child: back),
              Positioned(left: 0, right: 0, bottom: 5 + pad.bottom, child: Center(child: dots)),
            ],
            if (wide) Positioned(left: 24, top: 24, child: back),
          ]),
        ),
      ),
    );
  }

  Widget _title(Bw t, String s) => Padding(padding: const EdgeInsets.only(bottom: 20), child: Text(s, style: Tx.largeTitle.copyWith(color: t.ink, shadows: kOnScene)));

  List<Widget> _hello(Bw t) => [
        // 手机上文字放在灯球下面
        // 矮屏上字靠近灯球一点，不然最后一行被按钮压淡
        if (!isWide(context))
          SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.34 +
                  math.min(MediaQuery.sizeOf(context).width * 0.34, MediaQuery.sizeOf(context).height * 0.19) * (MediaQuery.sizeOf(context).height < 700 ? 1.15 : 1.5)),
        _title(t, '手伸过去的那一秒'),
        Text('你${Guard.win ? '点开视频网站' : '刷手机'}，常常是因为身体在要一样东西：休息、投入，或者好受一点。本我会在那一秒，带你去真的有的地方。',
            style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.82), fontSize: 17, height: 1.8)),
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
    if (Guard.win) {
      return [
        _title(t, '它在旁边守着'),
        GroupList(children: [
          GroupRow(
            title: '开机自动启动',
            subtitle: '收在右下角的小图标里',
            trailing: Flip(
                value: status['autostart'] == true,
                onChanged: (v) async {
                  await Guard.autostart(v);
                  await _load();
                }),
          ),
        ]),
        const SizedBox(height: 16),
        Text('它只看两样：最前面的是哪个软件、标题写着什么。点开 B 站、抖音网页、游戏的那一秒，它会整屏出来。看网课不拦。', style: Tx.callout.copyWith(color: t.ink2)),
        const SizedBox(height: 10),
        Text('都只在这台电脑里判断，标题不保存、不上传。', style: Tx.footnote.copyWith(color: t.ink2)),
      ];
    }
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
        Text('都可以稍后在「自己」里打开。', style: Tx.footnote.copyWith(color: t.ink2)),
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
        Text('打开无障碍，它才会出现。晚点在「自己」里开也行。', style: Tx.callout.copyWith(color: t.ink2)),
      ],
      if ('${status['popTip'] ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('${status['popTip']}', style: Tx.callout.copyWith(color: t.ink)),
        const SizedBox(height: 10),
        GlassButton('去本我的设置', expand: false, height: 44, onPressed: () => Guard.open('app')),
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
          () {
            // 电脑上窗口矮：名字和要什么放一行，三条路一眼看全
            final low = isWide(context) && MediaQuery.sizeOf(context).height < 760;
            final name = Text(roadNames[road]!, style: Tx.title3.copyWith(color: t.ink)), need = Text(roadNeeds[road]!, style: Tx.callout.copyWith(color: t.ink2));
            return Padding(
              padding: EdgeInsets.only(bottom: low ? 8 : 12),
              child: Glass(
                padding: low ? const EdgeInsets.fromLTRB(16, 7, 16, 8) : const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (low) Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [name, const SizedBox(width: 10), need]) else ...[name, const SizedBox(height: 2), need],
                  SizedBox(height: low ? 5 : 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final h in habitsOf(data, road))
                      Pick(height: 44, 
                        label: Text(h['kind'] == 'app' && studyLabel.isNotEmpty ? '打开$studyLabel' : '${h['name']}'),
                        selected: _chosen(road) == h['k'],
                        onSelected: (_) => _choose(road, h),
                      ),
                  ]),
                ]),
              ),
            );
          }(),
      ];
}
