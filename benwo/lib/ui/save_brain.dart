// 「救大脑」：刷得停不下来的时候，一个大按钮。先断开 3 分钟，什么都不用做；然后三件慢的事挑一件。
// 只记做完了几次，不记当时在看什么、挑了哪一件。锁的办法和专注一样（session 的 kind 是 save），三端都认。
import 'dart:async';
import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../core/grow.dart';
import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import '../win/watch.dart';
import 'common.dart';
import 'doing.dart';
import 'grow_page.dart';
import 'lock_pages.dart';
import 'now.dart' show isNight;

/// 正在进行的这一段该打开哪一页
Widget sessionPage(AppStore s) => s.session?.kind == 'save' ? SaveBrainPage(store: s) : SessionPage(store: s);

bool _busy = false;

/// 三分钟早就过了才回来（半小时以上）：记上就好，不再问挑哪一件
Future<void> closeOldSave(AppStore s, {DateTime? now}) async {
  final x = s.session;
  if (x == null || x.kind != 'save' || (now ?? DateTime.now()).millisecondsSinceEpoch - x.end < 30 * 60000) return;
  s.finishSession(completed: true);
  if (Guard.ios) await Guard.lockFor(0);
  await s.save();
}

/// 按下「救大脑」：马上开始，不用再确认。正在专注、见面就回到那一页，那时候本来就锁着
Future<void> openSave(BuildContext context, AppStore s) async {
  if (_busy) return;
  _busy = true;
  try {
    // 上一次专注到点了还没去记：先替他记上，这时候不该再多一步
    if (s.session != null && s.session!.over) s.finishSession(completed: true, at: s.session!.end);
    if (s.session == null) {
      HapticFeedback.mediumImpact();
      final now = DateTime.now().millisecondsSinceEpoch;
      // 刚才放行的先收回来：不然三分钟一到又接着刷
      await Guard.roadsDo({'op': 'stopPass'});
      if (Guard.ios) await Guard.lockFor(SaveBrainPage.minutes);
      s.session = LockSession(kind: 'save', title: '救大脑', who: Guard.ios ? 'autoShield' : '', start: now, end: now + SaveBrainPage.minutes * 60000);
      await s.save();
    }
  } finally {
    _busy = false;
  }
  if (context.mounted) await _push(context, sessionPage(s));
}

Future<void> _push(BuildContext c, Widget p) => Navigator.of(c).push<void>(MaterialPageRoute(builder: (_) => p));

/// 一件慢的事。page 是空的就是放下手机去做
class Slow {
  final IconData icon;
  final String title, sub;
  final Widget Function()? page;
  const Slow(this.icon, this.title, this.sub, [this.page]);
}

/// 三件：一件起身的、一件安静的、一件动手的（养了动物就是今天那件小事）。夜里不叫人下楼
List<Slow> slowThree(int seed, {required bool night, GrowTask? pet, Widget Function()? petPage}) {
  final r = Random(seed);
  T one<T>(List<T> l) => l[r.nextInt(l.length)];
  return [
    one([
      const Slow(CupertinoIcons.drop, '喝一杯水', '站起来去倒，慢慢喝完'),
      const Slow(CupertinoIcons.hand_raised, '洗把脸', '用凉一点的水'),
      if (!night) const Slow(CupertinoIcons.tree, '下楼走 5 分钟', '手机放桌上'),
      if (!night) const Slow(CupertinoIcons.person_2, '找身边的人说句话', '说什么都行'),
    ]),
    one([
      Slow(CupertinoIcons.cloud_rain, '听 5 分钟雨声', '闭上眼睛', () => RunPage.of('rain', minutes: 5)),
      if (!night) const Slow(CupertinoIcons.eye, '看 2 分钟窗外', '找最远的那个东西'),
      Slow(CupertinoIcons.book, '读 1 页', '读完就停', () => const ReadPage()),
    ]),
    pet != null && petPage != null
        ? Slow(CupertinoIcons.paw, pet.text, '今天的升阶小事，${pet.min} 分钟', petPage)
        : one([
            const Slow(CupertinoIcons.tray, '收拾眼前这一块', '只放回三样东西'),
            const Slow(CupertinoIcons.pencil, '在纸上写一句', '写现在最想做的事'),
            Slow(CupertinoIcons.sportscourt, '拉伸 1 分钟', '手往上伸，转转肩膀', () => RunPage.of('stretch')),
          ]),
  ];
}

class SaveBrainPage extends StatefulWidget {
  final AppStore store;
  const SaveBrainPage({super.key, required this.store});
  static const minutes = 3;
  @override
  State<SaveBrainPage> createState() => _SaveBrainPageState();
}

class _SaveBrainPageState extends State<SaveBrainPage> {
  AppStore get s => widget.store;
  Timer? tick;
  late final int seed = s.session?.start ?? DateTime.now().millisecondsSinceEpoch;
  bool done = false, off = false;
  Slow? went;
  List<Slow> three = const [];

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) => _look());
    scheduleMicrotask(_look);
    if (Guard.android) {
      unawaited(Guard.status().then((st) => mounted && st['accessibility'] != true ? setState(() => off = true) : null));
    }
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    if (!mounted || done) return;
    final x = s.session;
    if (x == null || x.kind != 'save') {
      // 在别的地方提前结束了。上面还盖着别的页就先等它关
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      tick?.cancel();
      return Navigator.of(context).pop();
    }
    if (!x.over) return setState(() {});
    final life = WidgetsBinding.instance.lifecycleState;
    // 安卓：屏幕关着、人在别处，先别收。这一段没了，到点那声「好了」就不响了；回来再接着
    if (Guard.android && (life == AppLifecycleState.paused || life == AppLifecycleState.hidden)) return;
    if (Guard.win) Win.me.bell();
    done = true;
    tick?.cancel();
    final now = DateTime.now();
    GrowTask? pet;
    if (s.animal.isNotEmpty) {
      final a = (await Grow.all()).where((a) => a.name == s.animal).firstOrNull;
      // 夜里只给安静的。和升阶页上写的是同一件
      final night = isNight(s.profile, now);
      if (a != null && s.growing.day != ymd(now)) pet = Grow.forToday(a, s.growing, seedOf(ymd(now)), night: night);
      if (pet != null && night && !Grow.quiet(pet)) pet = null;
    }
    three = slowThree(seed, night: isNight(s.profile, now), pet: pet, petPage: () => GrowPage(store: s));
    s.finishSession(completed: true);
    HapticFeedback.mediumImpact();
    if (Guard.ios) await Guard.lockFor(0);
    await s.save();
    if (mounted) setState(() {});
  }

  Future<void> _stop() async {
    if (done) return; // 连点两下只算一下，不然会多退一页
    done = true;
    tick?.cancel();
    s.finishSession(completed: false);
    if (Guard.ios) await Guard.lockFor(0);
    await s.save();
    if (mounted) Navigator.of(context).pop();
  }

  void _pick(Slow x) {
    final p = x.page;
    if (p != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => p()));
    } else {
      setState(() => went = x);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), x = s.session;
    Widget say(String a) => Text(a, textAlign: TextAlign.center, style: Tx.callout.copyWith(color: t.ink2, shadows: kOnScene));
    if (went != null) {
      return StagePage(
        title: '去吧',
        calm: true,
        center: Text(went!.title, textAlign: TextAlign.center, style: Tx.title2.copyWith(color: t.ink, shadows: kOnScene)),
        children: [
          say(Guard.win ? '${went!.sub}。电脑先放着。' : '${went!.sub}。手机扣着放。'),
          const SizedBox(height: 24),
          Center(child: GlassButton('好了', expand: false, onPressed: () => Navigator.of(context).pop())),
        ],
      );
    }
    if (done && three.isNotEmpty) {
      final n = s.savesWeek(DateTime.now());
      return ScenePage(
        title: '好了，挑一件慢的事',
        line: n > 1 ? '这周第 $n 次把自己拉回来' : '你把自己拉回来了',
        children: [
          for (final k in three)
            Padding(
              padding: const EdgeInsets.only(bottom: R.gap),
              child: Glass(
                onTap: () => _pick(k),
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
                child: Row(children: [
                  Icon(k.icon, color: kAccent, size: 26),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.title, style: Tx.headline.copyWith(color: t.ink)),
                      const SizedBox(height: 2),
                      Text(k.sub, style: Tx.callout.copyWith(color: t.ink2)),
                    ]),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Center(child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('都不选，就这样'))),
        ],
      );
    }
    final left = x == null ? 0 : ((x.end - DateTime.now().millisecondsSinceEpoch) / 1000).ceil().clamp(0, 999);
    return StagePage(
      title: '救大脑',
      calm: true,
      center: FittedBox(child: Text('${left ~/ 60}:${pad2(left % 60)}', style: Tx.number(92, color: t.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene))),
      children: [
        say('什么都不用做。'),
        const SizedBox(height: 6),
        say(off
            ? '守护没打开，这次锁不住别的 App。手机先扣着放。'
            : Guard.win
                ? '刷的软件和网站先锁上了，手离开键盘。到点叫你。'
                : Guard.android
                    ? '别的 App 先锁上了，手机扣着放。到点叫你。'
                    : '选好的 App 先锁上了，手机扣着放。到点叫你。'),
        const SizedBox(height: 22),
        Center(child: TextButton(onPressed: _stop, child: const Text('先不做了'))),
      ],
    );
  }
}
