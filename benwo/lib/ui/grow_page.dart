// 「动物升阶」：挑一只动物，每天做一件小事，慢慢把不顺手的那几面练起来。
// 不算连续几天，断了不扣；不影响拦截的松紧。换一只，原来那只养到哪还在哪。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/grow.dart';
import '../core/store.dart';
import 'common.dart';
import 'now.dart' show isNight;

/// 一天一个数：同一天打开几次，给的都是同一件
int seedOf(String day) => int.parse(day.replaceAll('-', ''));

class GrowPage extends StatefulWidget {
  final AppStore store;
  const GrowPage({super.key, required this.store});
  @override
  State<GrowPage> createState() => _GrowPageState();
}

class _GrowPageState extends State<GrowPage> {
  AppStore get s => widget.store;
  List<Animal> all = const [];
  int swap = 0;
  bool picking = false;

  @override
  void initState() {
    super.initState();
    Grow.all().then((l) => mounted ? setState(() => all = l) : null);
  }

  Animal? get a => all.where((x) => x.name == s.animal).firstOrNull;

  Future<void> _choose(String name) async {
    s.animal = name;
    s.growing;
    await s.save();
    if (mounted) {
      setState(() {
        picking = false;
        swap = 0;
      });
    }
  }

  Future<void> _did(GrowTask t) async {
    final was = Grow.paws(a!, s.growing);
    if (!Grow.did(s.growing, t, todayStr())) return toast(context, '今天这一件已经算上了，明天再来。');
    Lamp.me.kick(0.9);
    await s.save();
    if (!mounted) return;
    setState(() => swap = 0);
    toast(context, Grow.paws(a!, s.growing) > was ? '亮了一个脚印。' : '记上了。换一天再做一次，脚印就亮。');
  }

  Future<void> _undo([GrowTask? pocket]) async {
    Grow.undo(s.growing, todayStr(), pocket);
    await s.save();
    if (mounted) setState(() {});
  }

  Widget get _oops => Center(child: TextButton(onPressed: _undo, child: const Text('点错了，撤回')));

  Future<void> _last() async {
    if (!Grow.didLast(s.growing, todayStr())) return;
    Lamp.me.kick(0.9);
    await s.save();
    if (mounted) setState(() {});
  }

  Future<void> _pass() async {
    if (!Grow.pass(a!, s.growing)) return;
    Lamp.me.kick(1);
    await s.save();
    if (!mounted) return;
    setState(() {});
    toast(context, '升阶了：${_title(a!, s.growing.stage - 1)}。');
  }

  static String _title(Animal a, int stage) => stage < 1 ? '' : (stage > a.stages.length ? a.lastTitle : a.stages[stage - 1].title);

  /// 四个问题，帮着挑一只
  Future<void> _help() async {
    final got = <int>[];
    final name = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final t = Bw.of(c), over = got.length == Grow.ask.length, who = over ? all.where((x) => x.name == Grow.suggest(got)).firstOrNull : null;
        final q = over ? null : Grow.ask[got.length];
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(c).bottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (who != null) Center(child: _face(who.name, 96)),
            Text(over ? who?.name ?? '' : q!.$1, style: Tx.title3.copyWith(color: t.ink)),
            const SizedBox(height: 6),
            Text(over ? who?.intro ?? '' : '第 ${got.length + 1} 个，一共 ${Grow.ask.length} 个', style: Tx.callout.copyWith(color: t.ink2, height: 1.6)),
            const SizedBox(height: 16),
            if (q != null)
              for (final (i, x) in [q.$2, q.$3].indexed) Padding(padding: const EdgeInsets.only(bottom: 10), child: GlassButton(x, onPressed: () => set(() => got.add(i))))
            else ...[
              PrimaryButton('就养它', onPressed: () => Navigator.pop(c, who?.name)),
              const SizedBox(height: 8),
              GlassButton('重新答', onPressed: () => set(got.clear)),
            ],
            const SizedBox(height: 6),
            Text('只是挑一只玩，不是测试，随时能换。', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: t.ink2)),
          ]),
        );
      }),
    );
    if (name != null) await _choose(name);
  }

  /// 动物的样子：Noto Emoji 画的，调成了和页面一样的灰
  Widget _face(String name, double size) => Image.asset('assets/grow/${all.where((x) => x.name == name).firstOrNull?.id}.png', width: size, height: size, excludeFromSemantics: true, filterQuality: FilterQuality.medium);

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), a = this.a;
    if (all.isEmpty) return const ScenePage(title: '动物升阶', children: []);
    if (a == null || picking) {
      // 已经养着一只、只是来看看别的：返回是回到那只，不是离开
      return PopScope(
        canPop: a == null,
        onPopInvokedWithResult: (did, _) => did ? null : setState(() => picking = false),
        child: ScenePage(
          title: '养哪一只',
          line: '像你的那只就行，随时能换',
          children: [
            GlassButton('不知道选哪只，答 4 个问题', icon: CupertinoIcons.question_circle, onPressed: _help),
            const SizedBox(height: 14),
            for (final x in all)
              Padding(
                padding: const EdgeInsets.only(bottom: R.gap),
                child: Glass(
                  onTap: () => _choose(x.name),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _face(x.name, 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text([x.name, if (s.grown[x.name] case final g? when g.stage > 1) '第 ${g.stage.clamp(1, 5)} 阶'].join(' · '), style: Tx.headline.copyWith(color: t.ink)),
                        const SizedBox(height: 2),
                        Text(x.intro, style: Tx.callout.copyWith(color: t.ink2)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );
    }
    final g = s.growing, day = todayStr(), today = g.day == day, last = g.stage == 5, grown = g.stage > 5;
    final st = last || grown ? null : a.stages[g.stage - 1];
    final k = today || st == null ? null : Grow.forToday(a, g, seedOf(day), night: isNight(s.profile, DateTime.now()), skip: swap);
    Widget gate(String what) => Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('过这一阶', style: Tx.footnote.copyWith(color: kAccent, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(what, style: Tx.title3.copyWith(color: t.ink)),
            const SizedBox(height: 14),
            PrimaryButton('做到了', onPressed: _pass),
            const SizedBox(height: 8),
            Text('不急，做到了再来点。', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: t.ink2)),
          ]),
        );
    return ScenePage(
      title: a.name,
      line: grown ? a.lastTitle : '第 ${g.stage} 阶：${last ? '合起来' : st!.practice}',
      children: [
        Glass(
          child: Column(children: [
            _face(a.name, 104),
            const SizedBox(height: 10),
            Text(grown ? '养成了' : (last ? a.lastTitle : st!.title), textAlign: TextAlign.center, style: Tx.headline.copyWith(color: t.ink)),
            const SizedBox(height: 4),
            Text(a.intro, textAlign: TextAlign.center, style: Tx.callout.copyWith(color: t.ink2, height: 1.6)),
            if (!grown) ...[
              const SizedBox(height: 14),
              if (last)
                Semantics(label: '${a.lastDays} 天里做了 ${Grow.lastDone(g)} 天', child: ThinLine((Grow.lastDone(g) / a.lastDays).clamp(0, 1)))
              else
                Semantics(
                  label: '四个脚印亮了 ${Grow.paws(a, g)} 个',
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < Grow.need; i++)
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Icon(CupertinoIcons.paw_solid, size: 24, color: i < Grow.paws(a, g) ? kAccent : t.ink3)),
                  ]),
                ),
            ],
          ]),
        ),
        const SizedBox(height: R.gap),
        if (st != null && Grow.gateOpen(a, g)) gate(st.gate),
        if (k != null)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('今天这一件 · ${k.min} 分钟', style: Tx.footnote.copyWith(color: kAccent, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(k.text, style: Tx.title3.copyWith(color: t.ink)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: PrimaryButton('做了', onPressed: () => _did(k))),
                if (Grow.left(a, g) > 1) ...[const SizedBox(width: 10), Expanded(child: GlassButton('换一件', onPressed: () => setState(() => swap++)))],
              ]),
              const SizedBox(height: 8),
              Text('做了一半也算。', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: t.ink2)),
            ]),
          ),
        if (st != null && today && !Grow.gateOpen(a, g)) Glass(child: Text('今天这一件做完了，明天再来。', style: Tx.callout.copyWith(color: t.ink2))),
        if (st != null && Grow.canUndo(g, day)) _oops,
        if (st != null && !Grow.gateOpen(a, g) && st.pocket.isNotEmpty) ...[
          const SectionLabel('碰上了就做，做一次就亮'),
          for (final p in st.pocket)
            Padding(
              padding: const EdgeInsets.only(bottom: R.gap),
              child: Glass(
                onTap: () => Grow.isFull(g, p) ? _undo(p) : _did(p),
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                child: Row(children: [Expanded(child: Text(p.text, style: Tx.callout.copyWith(color: t.ink))), const SizedBox(width: 12), Tick(Grow.isFull(g, p))]),
              ),
            ),
        ],
        if (last) ...[
          if (Grow.lastOpen(a, g)) gate(a.lastDone) else Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('每天这几步 · 做了 ${Grow.lastDone(g)}/${a.lastDays} 天', style: Tx.footnote.copyWith(color: kAccent, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final (i, x) in a.steps.indexed) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${i + 1}. $x', style: Tx.body.copyWith(color: t.ink))),
              const SizedBox(height: 10),
              PrimaryButton(!today ? '今天做了' : (Grow.canUndo(g, day) ? '今天做过了' : '明天开始'), onPressed: today ? null : _last),
              const SizedBox(height: 8),
              Text('中间断了也接着数。', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: t.ink2)),
            ]),
          ),
          if (Grow.canUndo(g, day)) _oops,
        ],
        if (grown) Glass(child: Text('五阶都走完了。想再养一只，点下面。', style: Tx.callout.copyWith(color: t.ink2))),
        const SizedBox(height: 10),
        Center(child: TextButton(onPressed: () => setState(() => picking = true), child: const Text('换一只（这只会留着）'))),
      ],
    );
  }
}
