// 「守护」页：专注 / 见面 / 定时锁机、本地大脑、开权限、选要守护的 App、松紧模式、色情内容拦截、30秒识别。
// 安卓：真正的拦截在原生的无障碍服务里。iOS：用屏幕使用时间加锁，想用时在这里过「一步步变严」的拦截。
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'brain_page.dart';
import 'common.dart';
import 'library.dart';
import 'lock_pages.dart';
import 'practice.dart';
import 'rules_page.dart';
import 'selftest.dart';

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
    await RuleBook.all();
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
        ..._locks(),
        if (Guard.android) ..._brain(),
        if (Guard.android) ..._android(),
        if (Guard.ios) ..._ios(),
      ]),
    );
  }

  void _go(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) => refresh());

  /// 专注 / 见面 / 定时锁机
  List<Widget> _locks() {
    final s = widget.store;
    final sess = s.session;
    final sch = s.activeSchedule();
    return [
      const H2('锁机'),
      if (sess != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilledButton(
              onPressed: () => _go(SessionPage(store: s)),
              child: Text(sess.over ? '时间到了，点这里记一下' : '${sess.kind == 'meet' ? '见面中' : '专注中'}，到 ${pad2(DateTime.fromMillisecondsSinceEpoch(sess.end).hour)}:${pad2(DateTime.fromMillisecondsSinceEpoch(sess.end).minute)} 结束')),
        ),
      if (sch != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(child: Text('现在是「${sch.$1.name}」锁机时间，到 ${pad2(sch.$2.hour)}:${pad2(sch.$2.minute)} 结束。')),
        ),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: sess == null ? () => _go(FocusPage(store: s)) : null, child: const Text('开始专注'))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton(onPressed: sess == null ? () => _go(MeetPage(store: s)) : null, child: const Text('见面模式'))),
      ]),
      if (Guard.android) ...[
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: () => _go(SchedulesPage(store: s)),
            child: Text(s.schedules.isEmpty ? '定时锁机（比如睡觉、上课）' : '定时锁机（${s.schedules.where((x) => x.on).length} 个开着）')),
      ],
    ];
  }

  String _rulesText() {
    final g = widget.store.guard;
    final off = g.rules.values.where((v) => v['on'] == false).length;
    return '脑科学锁机规则（来自 1000 条知识${off > 0 ? '，关了 $off 条' : ''}）';
  }

  /// 防止冲动关掉守护：设置保护、冷静期、防冲动卸载
  List<Widget> _antiImpulse() {
    final s = widget.store;
    final g = s.guard;
    final admin = st['admin'] == true;
    return [
      const H2('防止冲动关掉守护'),
      const Muted('冲动来了，很多人第一反应就是去关掉拦着自己的 App。下面三道门都是冷静的时候帮冲动的自己设的。'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('设置保护'),
        subtitle: const Muted('去系统设置里关掉本我的无障碍、强行停止、卸载本我时，先拦下来：要等 60 秒，再输入「我确定要关掉守护」，放行 5 分钟。'),
        value: g.protectGuard,
        onChanged: (v) {
          g.protectGuard = v;
          s.save();
          setState(() {});
        },
      ),
      const SizedBox(height: 4),
      const Text('冷静期：改松的设置要等多久才生效', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Wrap(
          spacing: 8,
          children: const {0: '不要', 12: '12 小时', 24: '24 小时'}
              .entries
              .map((e) => ChoiceChip(
                  label: Text(e.value),
                  selected: g.coolHours == e.key,
                  onSelected: (_) {
                    g.coolHours = e.key;
                    s.save();
                    setState(() {});
                  }))
              .toList()),
      const SizedBox(height: 4),
      const Muted('关掉规则、调高数字、关掉色情识别、从名单里删 App……这些改松的操作要等这么久才生效；改严马上生效。把冷静期改短，本身也要等。'),
      if (s.pendingGuard.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('冷静期里还有 ${s.pendingGuard.length} 处改动', style: const TextStyle(fontWeight: FontWeight.w700, color: kRed)),
        ...s.pendingGuard.map((p) {
          final d = DateTime.fromMillisecondsSinceEpoch(p.at);
          return Row(children: [
            Expanded(child: Muted('${p.desc} · ${d.month}月${d.day}日 ${pad2(d.hour)}:${pad2(d.minute)} 生效')),
            TextButton(
                onPressed: () async {
                  await s.revokePending(p);
                  if (mounted) setState(() {});
                },
                child: const Text('撤回')),
          ]);
        }),
      ],
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: Muted(admin
                ? '防冲动卸载：已打开。卸载本我之前，要先去系统设置里关掉它（那个页面也会被「设置保护」拦一下）。'
                : '防冲动卸载（可选）：打开以后，卸载本我之前要先去系统设置里关掉它，多一道门。本我不会用它锁屏或清除数据。')),
        if (!admin)
          TextButton(
              onPressed: () async {
                await Guard.adminRequest();
                await Future.delayed(const Duration(seconds: 2));
                await refresh();
              },
              child: const Text('打开')),
      ]),
    ];
  }

  Future<void> _addWatch() async {
    final g = widget.store.guard;
    final picked = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
        builder: (_) => AppsPickerPage(title: '重点盯防的 App', selected: g.watch, hint: '选你最容易在里面刷到色情内容的 App。这些 App 每 2 秒查一次画面，一滑动就查。')));
    if (picked == null) return;
    g.watch = picked;
    await widget.store.save();
    if (mounted) setState(() {});
  }

  String _label(String pkg) {
    for (final a in apps) {
      if (a.pkg == pkg) return a.label;
    }
    return widget.store.guard.labels[pkg] ?? pkg;
  }

  /// 画面检查现在多快、最近一小时查了几次
  Widget _scanStatus() {
    final sc = st['scan'];
    if (sc is! Map || st['running'] != true) return const SizedBox();
    final n = sc['n1h'] is int ? sc['n1h'] as int : 0;
    final ms = sc['ms'] is int ? sc['ms'] as int : 0;
    final pkg = '${sc['pkg'] ?? ''}';
    final now = ms <= 0 || pkg.isEmpty || pkg == 'com.benwo.benwo'
        ? ''
        : '；刚才在「${_label(pkg)}」里是每 ${ms % 1000 == 0 ? ms ~/ 1000 : (ms / 1000).toStringAsFixed(1)} 秒一次${sc['alert'] == true ? '（高度警觉）' : ''}';
    return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Muted('最近一小时查了 $n 次画面$now${sc['low'] == true ? '；电量低，已经放慢' : ''}${sc['hot'] == true ? '；手机有点热，已经放慢' : ''}。'));
  }

  /// 本地大脑
  List<Widget> _brain() {
    final b = widget.store.brain;
    return [
      const H2('本地大脑'),
      InkWell(
        onTap: () => _go(BrainPage(store: widget.store)),
        borderRadius: BorderRadius.circular(16),
        child: Box(
          child: Row(children: [
            Icon(Icons.psychology_outlined, color: b.enabled ? kRed : null, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.enabled ? '本地大脑已打开' : '本地大脑还没打开', style: const TextStyle(fontWeight: FontWeight.w700)),
                const Muted('手机里的 Gemma 4，每 30 秒判断你在做什么、该用哪条脑科学规则，不联网。'),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    ];
  }

  List<Widget> _android() {
    final g = widget.store.guard;
    final acc = st['accessibility'] == true, overlay = st['overlay'] == true;
    final shot = st['screenshot'] == true;
    return [
      OutlinedButton.icon(
        icon: const Icon(Icons.health_and_safety_outlined),
        label: const Text('守护体检：看看哪里没开好'),
        onPressed: () => _go(const SelfTestPage()),
      ),
      const H2('第一步：打开权限'),
      _perm('无障碍服务「本我守护」', '用来知道你正在用哪个 App、锁机、看屏幕判断你在做什么（刷推特、浏览器时每 2 秒一次）。文字和截图只在手机上判断，不会上传。', acc, () => Guard.open('accessibility')),
      _perm('显示在其他应用上层', '用来在你打开被守护的 App 时弹出拦截页。', overlay, () => Guard.open('overlay')),
      _perm('不要省电清理', '有些手机会把后台服务杀掉，建议把「本我」设为不限制。', st['battery'] == true, () => Guard.open('battery')),
      _perm('使用情况访问', '用来统计精确的屏幕使用时间（每个 App 用了多久、拿起手机几次）。', st['usage'] == true, () => Guard.open('usage')),
      _perm('通知', '用来提醒你晚上复盘、习惯打卡、专注结束。', st['notify'] == true, () async {
        await Guard.open('notify');
        await Future.delayed(const Duration(seconds: 2));
        await refresh();
      }),
      const H2('第二步：松紧模式'),
      _modes(),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => _go(RulesPage(store: widget.store)),
        child: Text(_rulesText()),
      ),
      const H2('第三步：识别和拦截'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('每 30 秒识别一次你在干什么'),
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
        subtitle: const Muted('根据屏幕上的文字、网址和画面判断。'),
        value: g.adultBlock,
        onChanged: (v) {
          g.adultBlock = v;
          widget.store.save();
          setState(() {});
        },
      ),
      if (g.adultBlock)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('用截图识别色情画面'),
          subtitle: Muted(shot
              ? '截图交给手机里的图片小模型判断（约 6MB，准确率约 98%）。截图只在内存里用，算完就丢。多久截一次跟着你在干嘛变，见下面的「重点盯防」。'
              : '需要安卓 11 或更新的系统，你的手机暂时用不了。'),
          value: g.nsfwImage && shot,
          onChanged: shot
              ? (v) {
                  g.nsfwImage = v;
                  widget.store.save();
                  setState(() {});
                }
              : null,
        ),
      if (g.adultBlock && g.nsfwImage && shot) ...[
        const Text('灵敏度', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
            spacing: 8,
            children: const {'low': '低（少误判）', 'mid': '中', 'high': '高（多拦一些）'}
                .entries
                .map((e) => ChoiceChip(
                    label: Text(e.value),
                    selected: g.sensitivity == e.key,
                    onSelected: (_) {
                      g.sensitivity = e.key;
                      widget.store.save();
                      setState(() {});
                    }))
                .toList()),
        const SizedBox(height: 6),
        const Muted('图片小模型觉得有点可疑时，会进入「高度警觉」：每秒查一次；如果打开了本地大脑的「看截图」，还会请大脑再看一眼，免得冤枉你。连续两次都很像才会拦。'),
        const H2('重点盯防'),
        const Muted('查画面的快慢跟着你在干嘛变：\n· 重点盯防的 App：每 2 秒查一次，一滑动就马上再查；\n· 画面有点可疑：每 1 秒查一次（高度警觉，持续 2 分钟）；\n· 短视频、信息流、视频：每 6 秒；\n· 聊天、购物、游戏等：每 15 秒；\n· 学习、阅读、工具、电话短信：不截图。\n电量低于 15% 又没充电时，放慢一倍（高度警觉最慢 1.5 秒）；手机发热时也会放慢。'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('内置的重点盯防名单'),
          subtitle: const Muted('推特（X）、Reddit、Telegram、Tumblr、Pixiv、Discord、Instagram、Facebook、微博、TikTok、YouTube、Pinterest 和常见的浏览器。'),
          value: g.watchBuiltIn,
          onChanged: (v) {
            g.watchBuiltIn = v;
            widget.store.save();
            setState(() {});
          },
        ),
        if (g.watch.isNotEmpty)
          Wrap(
              spacing: 6,
              children: g.watch
                  .map((p) => InputChip(
                      label: Text(_label(p)),
                      onDeleted: () {
                        g.watch.remove(p);
                        widget.store.save();
                        setState(() {});
                      }))
                  .toList()),
        OutlinedButton(onPressed: _addWatch, child: Text(g.watch.isEmpty ? '自己加要重点盯防的 App' : '改自己加的（${g.watch.length} 个）')),
        _scanStatus(),
      ],
      ..._antiImpulse(),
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
        const kinds = {
          'rule': '规则',
          'wrong': '你说拦错了',
          'adult': '识别到成人内容',
          'pass': '放行',
          'brain': '本地大脑拦下',
          'deny': '本地大脑没放行',
          'lockEnd': '提前结束锁机',
          'limit': '额度用完',
          'rest': '连续使用，休息',
          'page': '屏蔽页面',
        };
        final rid = '${e['rule'] ?? ''}';
        final rule = rid.isEmpty || rid == 'open' ? null : RuleBook.byId(rid);
        var kind = kinds[e['kind']] ?? '拦截';
        if (rule != null) kind = e['kind'] == 'rule' ? '规则「${rule.name}」${e['act'] != null ? '· ${actName('${e['act']}')}' : ''}' : '$kind · 规则「${rule.name}」';
        final reason = '${e['reason'] ?? ''}';
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Muted('${pad2(d.hour)}:${pad2(d.minute)} · ${e['label'] ?? e['title'] ?? e['p'] ?? ''} · $kind${e['level'] != null ? '（第${e['level']}级）' : ''}${reason.isEmpty ? '' : ' · $reason'}${e['minutes'] != null ? ' · 放行${e['minutes']}分钟' : ''}'),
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
        const SizedBox(height: 12),
        const LockTipCard(rule: 'open'),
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
