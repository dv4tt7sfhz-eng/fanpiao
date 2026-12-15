// 「守护」页：开权限、选要守护的 App、松紧模式、色情内容拦截、30秒识别。
// 安卓：真正的拦截在原生的无障碍服务里。iOS：用屏幕使用时间加锁，想用时在这里过「一步步变严」的拦截。
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';
import 'practice.dart';

class GuardPage extends StatefulWidget {
  final AppStore store;
  const GuardPage({super.key, required this.store});
  @override
  State<GuardPage> createState() => GuardPageState();
}

class GuardPageState extends State<GuardPage> {
  Map<String, dynamic> st = {};
  List<AppInfo> apps = [];
  List<Map> events = [];
  bool loadingApps = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final s = await Guard.status();
    final d = Guard.android ? await Guard.data() : <String, dynamic>{};
    if (!mounted) return;
    setState(() {
      st = s;
      events = (d['events'] is List ? d['events'] as List : []).whereType<Map>().toList().reversed.take(12).toList();
    });
  }

  Future<void> _loadApps() async {
    setState(() => loadingApps = true);
    final a = await Guard.listApps();
    a.sort((x, y) {
      final jx = dietOf(x.category) == 'junk' ? 0 : 1, jy = dietOf(y.category) == 'junk' ? 0 : 1;
      return jx != jy ? jx - jy : x.label.compareTo(y.label);
    });
    if (mounted) {
      setState(() {
        apps = a;
        loadingApps = false;
      });
    }
  }

  void _toggleApp(AppInfo a, bool on) {
    final g = widget.store.guard;
    if (on) {
      if (!g.packages.contains(a.pkg)) g.packages.add(a.pkg);
      g.labels[a.pkg] = a.label;
    } else {
      g.packages.remove(a.pkg);
    }
    widget.store.save();
    setState(() {});
  }

  Widget _perm(String title, String desc, bool ok, VoidCallback onOpen) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Box(
          child: Row(children: [
            Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? kGood : kRed),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), Muted(desc)])),
            if (!ok) TextButton(onPressed: onOpen, child: const Text('去开启')),
          ]),
        ),
      );

  Widget _modes() {
    final g = widget.store.guard;
    const modes = {'auto': '自动', 'loose': '宽松', 'normal': '正常', 'strict': '严格'};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
          spacing: 8,
          children: modes.entries
              .map((e) => ChoiceChip(
                  label: Text(e.value),
                  selected: g.mode == e.key,
                  onSelected: (_) {
                    g.mode = e.key;
                    widget.store.save();
                    setState(() {});
                  }))
              .toList()),
      const SizedBox(height: 8),
      const Muted('拦截一步步变严：第1级只提醒；第2级要等10秒；第3级要写下打开的理由；第4级直接锁住，只给你去处。\n'
          '同一个 App 一小时里打开越多次，级别越高；今天的任务落后时也会高一级。「自动」会按 AI 每小时的分析结果调整松紧。'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(padding: EdgeInsets.fromLTRB(20, top + 12, 20, 40), children: [
        const Text('守护', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        const Muted('不是死板地锁手机，而是在你走神时拉你一把，再给你一个更好的去处。'),
        if (Guard.android) ..._android(),
        if (Guard.ios) ..._ios(),
      ]),
    );
  }

  List<Widget> _android() {
    final g = widget.store.guard;
    final acc = st['accessibility'] == true, overlay = st['overlay'] == true;
    return [
      const H2('第一步：打开权限'),
      _perm('无障碍服务「本我守护」', '用来知道你正在用哪个 App、每30秒看一眼屏幕上的文字。文字只在手机上判断，不会上传。', acc, () => Guard.open('accessibility')),
      _perm('显示在其他应用上层', '用来在你打开被守护的 App 时弹出拦截页。', overlay, () => Guard.open('overlay')),
      _perm('不要省电清理', '有些手机会把后台服务杀掉，建议把「本我」设为不限制。', st['battery'] == true, () => Guard.open('battery')),
      const H2('第二步：松紧模式'),
      _modes(),
      const H2('第三步：识别和拦截'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('每30秒识别一次你在干什么'),
        subtitle: const Muted('只在手机上判断类别（学习、短视频、游戏等），记进信息饮食报告。'),
        value: g.sample,
        onChanged: (v) {
          g.sample = v;
          widget.store.save();
          setState(() {});
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('识别到色情内容时直接拦住'),
        subtitle: const Muted('第一版根据屏幕上的文字和网址判断，以后再加图片识别。'),
        value: g.adultBlock,
        onChanged: (v) {
          g.adultBlock = v;
          widget.store.save();
          setState(() {});
        },
      ),
      const H2('第四步：要守护的 App'),
      Muted('已选 ${g.packages.length} 个。排在前面的是短视频、游戏这类最容易停不下来的 App。'),
      const SizedBox(height: 8),
      if (apps.isEmpty)
        OutlinedButton(onPressed: loadingApps ? null : _loadApps, child: Text(loadingApps ? '正在读取手机上的 App…' : '选择要守护的 App')),
      ...apps.map((a) => CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: g.packages.contains(a.pkg),
            onChanged: (v) => _toggleApp(a, v == true),
            title: Text(a.label),
            subtitle: Muted(categoryNames[a.category] ?? '其他'),
          )),
      const H2('最近的拦截'),
      if (events.isEmpty) const Muted('还没有记录。'),
      ...events.map((e) {
        final d = DateTime.fromMillisecondsSinceEpoch(e['t'] is int ? e['t'] as int : 0);
        final kind = e['kind'] == 'adult' ? '识别到成人内容' : (e['kind'] == 'pass' ? '放行' : '拦截');
        final reason = '${e['reason'] ?? ''}';
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Muted('${pad2(d.hour)}:${pad2(d.minute)} · ${e['label'] ?? e['p']} · $kind${e['level'] != null ? '（第${e['level']}级）' : ''}${reason.isEmpty ? '' : ' · 理由：$reason'}'),
        );
      }),
    ];
  }

  List<Widget> _ios() {
    final auth = st['authorized'] == true, sel = st['selected'] is int ? st['selected'] as int : 0, on = st['shielded'] == true;
    if (st['supported'] == false) return [const H2('需要 iOS 16 或更新的系统')];
    return [
      const H2('第一步：授权「屏幕使用时间」'),
      _perm('屏幕使用时间', '用来锁住你选的 App。苹果不允许 App 看别的 App 的屏幕，所以 iPhone 上没有30秒识别。', auth, () async {
        await Guard.requestAuth();
        await refresh();
      }),
      const H2('第二步：选择要守护的 App'),
      OutlinedButton(
          onPressed: auth
              ? () async {
                  await Guard.pickApps();
                  await refresh();
                }
              : null,
          child: Text(sel > 0 ? '已选 $sel 项，点这里修改' : '选择 App 或分类')),
      const H2('第三步：开启守护'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('锁住选中的 App'),
        value: on,
        onChanged: auth && sel > 0
            ? (v) async {
                await Guard.setShield(v);
                await refresh();
              }
            : null,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('过滤成人网站'),
        subtitle: const Muted('用苹果自带的成人内容过滤。'),
        value: widget.store.guard.adultBlock,
        onChanged: auth
            ? (v) async {
                widget.store.guard.adultBlock = v;
                await widget.store.save();
                await Guard.setAdult(v);
                setState(() {});
              }
            : null,
      ),
      const H2('想用一下被锁的 App？'),
      const Muted('先在这里过一遍「一步步变严」的拦截，再临时放行几分钟。时间到了，下次打开「本我」时会重新锁上。'),
      const SizedBox(height: 8),
      _modes(),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: on
              ? () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FrictionPage(store: widget.store)));
                  await refresh();
                }
              : null,
          child: const Text('我想用一下')),
    ];
  }
}

/// iOS 用的拦截流程（安卓的拦截页在原生代码里，规则相同）
class FrictionPage extends StatefulWidget {
  final AppStore store;
  const FrictionPage({super.key, required this.store});
  @override
  State<FrictionPage> createState() => _FrictionPageState();
}

class _FrictionPageState extends State<FrictionPage> {
  int level = 1, wait = 0;
  Timer? timer;
  final reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final sp = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final list = (sp.getStringList('benwo.attempts') ?? []).map(int.parse).where((t) => now - t < 3600000).toList()..add(now);
    await sp.setStringList('benwo.attempts', list.map((e) => '$e').toList());
    const base = {'loose': 1, 'normal': 2, 'strict': 3, 'auto': 2};
    var l = base[widget.store.guard.mode] ?? 2;
    if (list.length >= 3) l++;
    if (list.length >= 6) l++;
    if (widget.store.goalSummary()['behind'] == true) l++;
    level = l.clamp(1, 4);
    wait = level >= 4 ? 30 : (level >= 2 ? 10 : 0);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (wait <= 0) {
        t.cancel();
      } else {
        setState(() => wait--);
      }
    });
    setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  int get minutes => const [0, 15, 10, 5, 2][level];
  bool get canGo => wait <= 0 && (level < 3 || reason.text.trim().length >= 4);

  @override
  Widget build(BuildContext context) {
    final sum = widget.store.goalSummary();
    return Scaffold(
      appBar: AppBar(title: Text('等一下 · 第$level级')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        Text(level >= 4 ? '这一阵先锁住了' : '真的要现在打开吗？', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if ('${sum['week'] ?? ''}'.isNotEmpty) Muted('这周的目标：${sum['week']}'),
        if ('${sum['nextTask'] ?? ''}'.isNotEmpty) Muted('下一个任务：${sum['nextTask']}'),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('回到今天的任务')),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PracticePage(store: widget.store, mode: 'blank'))),
            child: const Text('去留白1分钟')),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PracticePage(store: widget.store, mode: 'read'))),
            child: const Text('读10分钟')),
        const SizedBox(height: 8),
        const Muted('或者给一个朋友发条消息，约他聊聊天、见个面。'),
        const H2('还是要用'),
        if (level >= 3)
          TextField(controller: reason, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: '写下为什么现在要用（至少4个字）')),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: canGo
              ? () async {
                  await Guard.allowFor(minutes);
                  if (!context.mounted) return;
                  toast(context, '已放行 $minutes 分钟。');
                  Navigator.of(context).pop();
                }
              : null,
          child: Text(wait > 0 ? '再等 $wait 秒' : (level >= 4 ? '紧急使用 $minutes 分钟' : '继续使用 $minutes 分钟')),
        ),
      ]),
    );
  }
}
