// 做一件小事：听雨、闭眼、读 1 页、只写 2 分钟。灯球一直在，做完问一句好点了吗。
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/talk.dart' show todoToday;
import '../core/dates.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'roads.dart';

Future<T?> _push<T>(BuildContext c, Widget p) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => p));

/// 走一条路：现在用的那个小习惯是什么，就开始什么
Future<void> startRoad(BuildContext context, AppStore s, Map data, String id) async {
  final r = roadOf(data, id) ?? const {}, all = habitsOf(data, id), h = all.where((x) => x['k'] == r['habit']).firstOrNull ?? all.first, kind = '${h['kind']}';
  final tiny = int.tryParse(RegExp(r'\d+').firstMatch('${h['tiny']}')?.group(0) ?? '') ?? 1, amount = math.max(tiny, asInt(r['amount'], tiny));
  switch (kind) {
    case 'camera' || 'app':
      final e = await Guard.roadsDo({'op': 'start', 'road': id});
      if (e.isNotEmpty && context.mounted) toast(context, e);
    case 'read':
      await _push(context, ReadPage(road: id, pages: amount));
    case 'step':
      await _push(context, WritePage(store: s, road: id, step: true, minutes: amount));
    default:
      if (h['k'] == 'start') return _push(context, WritePage(store: s, road: id, minutes: amount));
      await _push(context, RunPage.of('${h['k']}', road: id, minutes: amount, least: tiny));
  }
}

/// 灯球浮在湖上，数着时间
class RunPage extends StatefulWidget {
  final String title, say, road;

  /// 0 是一直放着，自己停
  final int minutes, least;
  final bool rain;

  /// 放什么声音：rain 雨声、brown 海浪、white 白噪音
  final String sound;
  const RunPage({super.key, required this.title, required this.say, this.road = 'tired', this.minutes = 1, this.least = 1, this.rain = false, this.sound = 'rain'});

  factory RunPage.of(String k, {String road = 'tired', int minutes = 1, int least = 1}) => switch (k) {
        'eyes' => RunPage(title: '闭眼', say: '闭上眼睛，听听周围有几种声音。', road: road, minutes: minutes, least: least),
        'stretch' => RunPage(title: '拉伸', say: '站起来，手往上伸，转转肩膀。', road: road, minutes: minutes, least: least),
        'desk' => RunPage(title: '收拾桌面', say: '只收眼前这一块。', road: road, minutes: minutes, least: least),
        _ => RunPage(title: '听雨', say: Guard.win ? '手离开键盘，闭上眼睛听。' : '闭上眼睛听，手机放着就好。', road: road, minutes: minutes, least: least, rain: true),
      };

  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  final t0 = DateTime.now();
  Timer? tick;
  int secs = 0;
  bool did = false, asking = false;

  @override
  void initState() {
    super.initState();
    if (widget.rain) unawaited(Guard.noise(widget.sound));
    tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final s = DateTime.now().difference(t0).inSeconds;
      if (s == secs || asking || !mounted) return;
      setState(() => secs = s);
      if (s >= widget.least * 60) _done();
      if (widget.minutes > 0 && s >= widget.minutes * 60 && !widget.rain) _stop();
      if (s > widget.minutes * 60 + 3600) _stop();
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    if (widget.rain) unawaited(Guard.noise('off'));
    super.dispose();
  }

  /// 做到最小的那一点就记上，只记一次
  void _done() {
    if (did) return;
    did = true;
    HapticFeedback.lightImpact();
    Lamp.me.kick(0.8);
    unawaited(Guard.roadsDo({'op': 'did', 'road': widget.road}));
  }

  void _stop() {
    if (widget.rain) unawaited(Guard.noise('off'));
    if (!did) return Navigator.of(context).pop();
    setState(() => asking = true);
  }

  @override
  Widget build(BuildContext context) {
    if (asking) return AskPage(road: widget.road);
    final t = Bw.of(context), all = widget.minutes * 60, v = all > secs ? all - secs : secs;
    final say = did && widget.rain ? '记上了，想听多久都行。' : widget.say;
    return StagePage(
      title: widget.title,
      calm: true,
      center: FittedBox(child: Text('${v ~/ 60}:${pad2(v % 60)}', style: Tx.number(88, color: t.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene))),
      children: [
        Text(say, textAlign: TextAlign.center, style: Tx.body.copyWith(color: t.ink, shadows: kOnScene)),
        const SizedBox(height: 26),
        Center(child: GlassButton(widget.rain ? '听够了' : '停在这里', expand: false, onPressed: _stop)),
      ],
    );
  }
}

/// 好点了吗
class AskPage extends StatelessWidget {
  final String road;
  const AskPage({super.key, required this.road});

  @override
  Widget build(BuildContext context) => StagePage(
        title: '',
        children: [
          Text('好点了吗？', textAlign: TextAlign.center, style: Tx.title1.copyWith(color: Bw.of(context).ink, shadows: kOnScene)),
          const SizedBox(height: 22),
          Row(spacing: 10, children: [
            for (final x in const [('更差', 0), ('一样', 1), ('好一点', 2)])
              Expanded(
                child: () {
                  void tap() {
                    Lamp.me.kick(0.7);
                    unawaited(Guard.roadsDo({'op': 'feel', 'road': road, 'v': x.$2}));
                    Navigator.of(context).pop();
                  }

                  return x.$2 == 2 ? PrimaryButton(x.$1, onPressed: tap) : GlassButton(x.$1, height: 54, onPressed: tap);
                }(),
              ),
          ]),
        ],
      );
}

/// 读：字大字小记在这台设备里
class ReadSize {
  static final big = ValueNotifier(false);
  static Future<void> load() async => big.value = (await SharedPreferences.getInstance()).getBool('readBig') ?? false;
  static Future<void> flip() async {
    big.value = !big.value;
    await (await SharedPreferences.getInstance()).setBool('readBig', big.value);
  }
}

class ReadPage extends StatefulWidget {
  final String road;
  final int pages;
  const ReadPage({super.key, this.road = 'bored', this.pages = 1});
  @override
  State<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends State<ReadPage> {
  ({String title, String text})? page;
  DateTime shown = DateTime.now();
  int turned = 0;
  bool did = false, asking = false;

  @override
  void initState() {
    super.initState();
    Guard.page().then((p) {
      if (mounted) setState(() => page = p);
      shown = DateTime.now();
    });
  }

  void _count(int least) {
    if (DateTime.now().difference(shown).inSeconds < least) return;
    turned++;
    if (did) return;
    did = true;
    HapticFeedback.lightImpact();
    Lamp.me.kick(0.8);
    unawaited(Guard.roadsDo({'op': 'did', 'road': widget.road}));
  }

  Future<void> _next() async {
    _count(4);
    await Guard.roadsDo({'op': 'turn'});
    final p = await Guard.page();
    if (mounted) setState(() => page = p);
    shown = DateTime.now();
  }

  void _end() {
    _count(8);
    if (!did) return Navigator.of(context).pop();
    setState(() => asking = true);
  }

  @override
  Widget build(BuildContext context) {
    if (asking) return AskPage(road: widget.road);
    final t = Bw.of(context), p = page;
    return ScenePage(
      title: p?.title ?? '',
      line: did ? (turned < widget.pages ? '读了 $turned 页' : '够了，想读就接着读') : '读完就停',
      bottom: Row(spacing: 10, children: [
        Expanded(child: GlassButton('读到这里', height: 54, onPressed: _end)),
        Expanded(child: PrimaryButton('下一页', onPressed: _next)),
      ]),
      children: [
        if (p != null)
          ValueListenableBuilder(
            valueListenable: ReadSize.big,
            builder: (_, big, _) => AnimatedSwitcher(
              duration: M.slow,
              child: Column(
                key: ValueKey(p.text),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final x in (p.text.isEmpty ? '这一页还没有内容。' : p.text).split(RegExp(r'\n+')))
                    if (x.trim().isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 16), child: Text(x.trim(), style: Tx.body.copyWith(color: t.ink, fontSize: big ? 21 : 18, height: 1.85))),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 只写 2 分钟，或者写下第一步
class WritePage extends StatefulWidget {
  final AppStore store;
  final String road;
  final int minutes;
  final bool step;
  const WritePage({super.key, required this.store, this.road = 'avoid', this.minutes = 2, this.step = false});
  @override
  State<WritePage> createState() => _WritePageState();
}

class _WritePageState extends State<WritePage> {
  final note = TextEditingController();
  final t0 = DateTime.now();
  Timer? tick;
  int secs = 0;
  bool did = false, asking = false;

  @override
  void initState() {
    super.initState();
    if (widget.step) return;
    tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final s = DateTime.now().difference(t0).inSeconds;
      if (s == secs || asking || !mounted) return;
      setState(() => secs = s);
      if (s >= widget.minutes * 60) _done();
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    note.dispose();
    super.dispose();
  }

  void _done() {
    if (did) return;
    did = true;
    HapticFeedback.lightImpact();
    Lamp.me.kick(0.8);
    unawaited(Guard.roadsDo({'op': 'did', 'road': widget.road}));
  }

  /// 写下的字留一份。按返回走的也留，不然白写了
  bool kept = false;
  Future<void> _keep() async {
    final text = note.text.trim(), s = widget.store;
    if (kept || text.isEmpty) return;
    kept = true;
    s.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'write', text: text, minutes: math.max(1, secs ~/ 60)));
    await s.save();
  }

  Future<void> _end() async {
    final text = note.text.trim();
    if (widget.step) {
      if (text.length < 2) return toast(context, '写几个字就行。');
      unawaited(Guard.roadsDo({'op': 'first', 'text': text}));
      _done();
    }
    await _keep();
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    if (!did) return Navigator.of(context).pop();
    setState(() => asking = true);
  }

  @override
  Widget build(BuildContext context) {
    if (asking) return AskPage(road: widget.road);
    final t = Bw.of(context), task = todoToday(widget.store).firstOrNull?.title ?? '', all = widget.minutes * 60, v = all > secs ? all - secs : secs, h = MediaQuery.sizeOf(context).height;
    return PopScope(
      onPopInvokedWithResult: (did, _) => did ? unawaited(_keep()) : null,
      child: ScenePage(
        title: task.isEmpty ? (widget.step ? '写下第一步' : '先写第一句') : task,
        line: widget.step ? '小到 2 分钟能做完' : '${v ~/ 60}:${pad2(v % 60)}',
        children: [
          Glass(
            child: TextField(
              controller: note,
              autofocus: true,
              minLines: (h * 0.22 / 34).floor().clamp(4, 9),
              maxLines: null,
              style: Tx.body.copyWith(fontSize: 18, height: 1.8, color: t.ink),
              decoration: bareField(widget.step ? '比如「打开文档」' : '写差一点也行', color: t.ink3),
            ),
          ),
          const SizedBox(height: 14),
          Row(spacing: 10, children: [
            if (!widget.step)
              Expanded(
                child: GlassButton('复制', height: 54, onPressed: () async {
                  final s = note.text.trim();
                  if (s.isEmpty) return toast(context, '还没有写。');
                  await Clipboard.setData(ClipboardData(text: s));
                  if (context.mounted) toast(context, '复制好了，贴到你的文档里接着写。');
                }),
              ),
            Expanded(child: PrimaryButton(widget.step ? '写好了' : (did ? '写到这里' : '停在这里'), onPressed: _end)),
          ]),
        ],
      ),
    );
  }
}
