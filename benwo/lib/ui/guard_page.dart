// 「守护和权限」页：开权限、守护体检、色情内容识别、屏蔽页面、设置保护和冷静期。
// 安卓：真正的拦截在原生部分里。iOS：用屏幕使用时间加锁，想用时在这里过「一步步变严」的拦截。
import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';
import 'library.dart';
import 'practice.dart';
import 'selftest.dart';

class GuardPage extends StatefulWidget {
  final AppStore store;
  const GuardPage({super.key, required this.store});
  @override
  State<GuardPage> createState() => _GuardPageState();
}

class _GuardPageState extends State<GuardPage> with WidgetsBindingObserver {
  Map<String, dynamic> st = {};
  Map<String, dynamic> batch = {};
  List<AppInfo> apps = [];
  List<Map> events = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 去系统里开完权限回来，马上看到结果
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final s = await Guard.status();
    final d = Guard.android ? await Guard.data() : <String, dynamic>{};
    await RuleBook.all();
    final a = Guard.android ? await Guard.listApps() : <AppInfo>[];
    final b = Guard.android ? await Guard.batch() : <String, dynamic>{};
    if (!mounted) return;
    setState(() {
      st = s;
      batch = b;
      apps = a;
      events = (d['events'] is List ? d['events'] as List : []).whereType<Map>().toList().reversed.take(12).toList();
    });
  }

  Widget _perm(String title, String desc, bool ok, VoidCallback onOpen, [String more = '']) {
    final c = Bw.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(ok ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.exclamationmark_circle, color: ok ? kAccent : c.ink2, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Tx.headline.copyWith(color: c.ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(desc, style: Tx.footnote.copyWith(color: c.ink2)),
            if (more.isNotEmpty) More(more),
          ]),
        ),
        if (!ok) TextButton(onPressed: onOpen, child: const Text('去打开')),
      ]),
    );
  }

  /// 苹果版这一页的一行：左边一个小图标，字和上面的权限行对齐
  Widget _item(IconData icon, String title, String sub, {Widget? end, VoidCallback? onTap}) {
    final c = Bw.of(context);
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(children: [
        Icon(icon, color: c.ink2, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Tx.headline.copyWith(color: c.ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(sub, style: Tx.footnote.copyWith(color: c.ink2)),
          ]),
        ),
        if (end != null) end else if (onTap != null) Icon(Icons.chevron_right_rounded, color: c.ink3),
      ]),
    );
    return onTap == null ? row : Press(onTap: onTap, scale: 0.985, child: row);
  }

  bool get _on => Guard.win ? true : Guard.android ? st['accessibility'] == true : st['shielded'] == true || st['watching'] == true;

  @override
  Widget build(BuildContext context) {
    final on = _on;
    return ScenePage(
      title: '守护和权限',
      line: on ? '守护开着' : '守护还没打开',
      onRefresh: refresh,
      children: [
        if (Guard.android) ..._android(),
        if (Guard.ios) ..._ios(),
        if (Guard.win) ..._win(),
      ],
    );
  }

  /// 电脑版：开机启动、现在看到的、成人内容、防冲动
  List<Widget> _win() {
    final s = widget.store, g = s.guard;
    return [
      GroupList(children: [
        GroupRow(
          title: '开机自动启动',
          subtitle: '收在右下角的小图标里守着',
          onTap: () async {
            await Guard.autostart(st['autostart'] != true);
            await refresh();
          },
          trailing: Flip(
              value: st['autostart'] == true,
              onChanged: (v) async {
                await Guard.autostart(v);
                await refresh();
              }),
        ),
        GroupRow(
          title: '成人内容',
          subtitle: '认出来就先收起来，带你去做 3 分钟冲动冲浪',
          onTap: () {
            g.adultBlock = !g.adultBlock;
            s.save();
            setState(() {});
          },
          trailing: Flip(
              value: g.adultBlock,
              onChanged: (v) {
                g.adultBlock = v;
                s.save();
                setState(() {});
              }),
        ),
      ]),
      const SectionLabel('改松的设置要等多久'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final h in const [0, 2, 12, 24])
          Pick(height: 44, 
            label: Text(h == 0 ? '马上生效' : '$h 小时'),
            selected: g.coolHours == h,
            onSelected: (_) {
              g.coolHours = h;
              s.save();
              setState(() {});
            },
          ),
      ]),
      const SizedBox(height: 14),
      const Hint('改松要等一等才生效，冷静的你说了算。'),
      ..._pending(),
      const SectionLabel('它看什么'),
      const Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Muted('只看软件名和窗口标题，都在这台电脑里判断。'),
        More('浏览器认不出来时，再看一眼网址。标题里有「课程、讲解、四级、高数」这些字，就当你在学习，换路页不出来。标题和网址不保存。'),
      ])),
    ];
  }

  void _go(Widget p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => p)).then((_) => refresh());

  /// 冷静期里等着生效的改动，能撤回
  List<Widget> _pending() {
    final s = widget.store, c = Bw.of(context);
    if (s.pendingGuard.isEmpty) return const [];
    return [
      const SizedBox(height: 10),
      Text('冷静期里还有 ${s.pendingGuard.length} 处改动', style: Tx.callout.copyWith(fontWeight: FontWeight.w700, color: kAccent)),
      ...s.pendingGuard.map((p) {
        final d = DateTime.fromMillisecondsSinceEpoch(p.at);
        return Row(children: [
          Expanded(child: Text('${p.desc} · ${d.month}月${d.day}日 ${pad2(d.hour)}:${pad2(d.minute)} 生效', style: Tx.footnote.copyWith(color: c.ink2))),
          TextButton(
              onPressed: () async {
                await s.revokePending(p);
                if (mounted) setState(() {});
              },
              child: const Text('撤回')),
        ]);
      }),
    ];
  }

  /// 防止冲动关掉守护：设置保护、冷静期、防冲动卸载
  List<Widget> _antiImpulse() {
    final s = widget.store;
    final g = s.guard;
    final c = Bw.of(context);
    final admin = st['admin'] == true;
    return [
      const SectionLabel('防止冲动关掉守护'),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: Text('冷静的时候设好，冲动时多一道门。', style: Tx.footnote.copyWith(color: c.ink2)),
      ),
      Glass(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _switch('设置保护', '关掉或卸载本我前，先等 60 秒。', g.protectGuard, (v) {
            g.protectGuard = v;
            s.save();
            setState(() {});
          }),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: More('在系统设置里关掉本我的无障碍、强行停止、卸载时会先拦下：等 60 秒，再输入「我确定要关掉守护」，放行 5 分钟。'),
          ),
          Divider(height: 1, indent: 14, endIndent: 14, color: c.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('冷静期：改松的设置要等多久才生效', style: Tx.headline.copyWith(color: c.ink)),
              const SizedBox(height: 8),
              _chips(const {0: '关掉', 12: '12 小时', 24: '24 小时'}, g.coolHours, (k) {
                g.coolHours = k as int;
                s.save();
                setState(() {});
              }),
              const SizedBox(height: 8),
              Text('改严马上生效。', style: Tx.footnote.copyWith(color: c.ink2)),
              const More('改松指关掉色情识别、删掉屏蔽页面、把 App 从「刷的 App」里拿掉这类操作。把冷静期改短，本身也要等。'),
              ..._pending(),
            ]),
          ),
          Divider(height: 1, indent: 14, endIndent: 14, color: c.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(admin ? '防冲动卸载：已打开' : '防冲动卸载（可选）', style: Tx.headline.copyWith(color: c.ink)),
                More('卸载本我之前，要先去系统设置里关掉它（那个页面「设置保护」也会拦一下）。本我不会用它锁屏或清除数据。'),
              ])),
              if (!admin)
                TextButton(
                    onPressed: () async {
                      await Guard.adminRequest();
                      await Future.delayed(const Duration(seconds: 2));
                      await refresh();
                    },
                    child: const Text('打开')),
            ]),
          ),
        ]),
      ),
    ];
  }

  Future<void> _addPage() async {
    final picked = await Navigator.of(context)
        .push<List<String>>(MaterialPageRoute(builder: (_) => const AppsPickerPage(title: '在哪个 App 里屏蔽页面', selected: [], hint: '选一个 App，比如微信。')));
    if (picked == null || picked.isEmpty || !mounted) return;
    final pkg = picked.first;
    final apps = await Guard.listApps();
    final label = apps.firstWhere((a) => a.pkg == pkg, orElse: () => AppInfo(pkg, pkg, 'other')).label;
    if (!mounted) return;
    final word = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => MetalDialog(
        scrollable: true,
        title: Text('屏蔽「$label」里的页面'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('写一个只会出现在那个页面上的词。比如屏蔽微信的视频号，可以写那个页面顶部一定会出现的字。'),
          const SizedBox(height: 10),
          TextField(controller: word, decoration: const InputDecoration(hintText: '比如：视频号')),
          const SizedBox(height: 8),
          const Muted('页面上出现这个词，本我就按返回键退出。词越特别，拦得越准。'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('添加')),
        ],
      ),
    );
    if (ok != true || word.text.trim().isEmpty) return;
    widget.store.guard.pages.add({'pkg': pkg, 'label': label, 'word': word.text.trim()});
    await widget.store.save();
    if (mounted) setState(() {});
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

  Widget _switch(String title, String sub, bool v, ValueChanged<bool>? onChanged) => FlipRow(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        title: Text(title),
        subtitle: Text(sub),
        value: v,
        onChanged: onChanged,
      );

  Widget _chips(Map<Object, String> opts, Object cur, void Function(Object) pick) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: opts.entries.map((e) => Pick(height: 44, label: Text(e.value), selected: cur == e.key, onSelected: (_) => pick(e.key))).toList());

  /// 改完设置推给原生，再问一次下一次几点给
  Future<void> _saveBatch() async {
    setState(() {});
    await widget.store.save();
    final b = await Guard.batch();
    if (mounted) setState(() => batch = b);
  }

  Future<void> _batchTime(int i) async {
    final g = widget.store.guard;
    final p = g.batchAt[i].split(':');
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
    if (r == null) return;
    g.batchAt[i] = '${pad2(r.hour)}:${pad2(r.minute)}';
    g.batchAt.sort((a, b) => a.padLeft(5, '0').compareTo(b.padLeft(5, '0')));
    await _saveBatch();
  }

  Widget _batchCard() {
    final g = widget.store.guard;
    final c = Bw.of(context);
    final ok = st['listener'] == true;
    final next = '${batch['next'] ?? ''}';
    return Glass(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _switch('通知攒着给', '刷的 App 的通知，一天给你三次。聊天和电话照常。', g.batchOn, (v) async {
          g.batchOn = v;
          await _saveBatch();
          if (v && !ok) await Guard.open('listener');
        }),
        if (g.batchOn) ...[
          if (!ok) _perm('还差一个开关', '在系统里打开「本我：通知攒着给」。', false, () => Guard.open('listener')),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < g.batchAt.length; i++) GlassButton(g.batchAt[i], expand: false, height: 44, onPressed: () => _batchTime(i)),
            ]),
          ),
          if (ok && next.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text('今天攒了 ${batch['today'] ?? 0} 条，$next 给你', style: Tx.footnote.copyWith(color: c.ink2)),
            ),
        ],
      ]),
    );
  }

  List<Widget> _android() {
    final g = widget.store.guard;
    final c = Bw.of(context);
    final acc = st['accessibility'] == true, overlay = st['overlay'] == true;
    final shot = st['screenshot'] == true;
    void save() {
      widget.store.save();
      setState(() {});
    }

    final perms = [
      _perm('无障碍服务「本我守护」', '让本我知道你打开了哪个 App。', acc, () => Guard.open('accessibility'),
          '无障碍服务是安卓给辅助软件的开关。本我用它锁机、看屏幕判断你在做什么（刷推特、浏览器时每 2 秒一次）。文字和截图只在手机上判断，不会上传。'),
      _perm('显示在其他应用上层', '点开刷的 App 时，让换路页出来。${st['popTip'] ?? ''}', overlay, () => Guard.open('overlay')),
      _perm('省电不限制', '把「本我」设为不限制，守护才不会被系统关掉。', st['battery'] == true, () => Guard.open('battery')),
      _perm('使用情况访问', '统计每个 App 用了多久、拿起手机几次。', st['usage'] == true, () => Guard.open('usage')),
      _perm('通知', '计划到点叫你，提醒复盘、打卡、专注结束。', st['notify'] == true, () async {
        await Guard.open('notify');
        await Future.delayed(const Duration(seconds: 2));
        await refresh();
      }),
    ];
    return [
      const SectionLabel('权限', top: 0),
      GroupList(children: perms),
      const SizedBox(height: R.gap),
      GlassButton('守护体检：看看哪里没开好', onPressed: () => _go(const SelfTestPage())),
      // 安卓 8 以前收不起通知，就不放这张卡
      if (st['sdk'] is! int || (st['sdk'] as int) >= 26) ...[const SizedBox(height: R.gap), _batchCard()],
      const SectionLabel('识别和拦截'),
      Glass(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          _switch('每 30 秒识别一次你在干什么', '只在手机上判断，记进每周报告。', g.sample, (v) {
            g.sample = v;
            save();
          }),
          Divider(height: 1, indent: 14, endIndent: 14, color: c.hairline),
          _switch('识别到色情内容时直接拦住', '看屏幕上的文字、网址和画面。', g.adultBlock, (v) {
            g.adultBlock = v;
            save();
          }),
          if (g.adultBlock) ...[
            Divider(height: 1, indent: 14, endIndent: 14, color: c.hairline),
            _switch(
                '用截图识别色情画面',
                shot ? '截图只在手机里判断，算完就丢。' : '需要安卓 11 或更新的系统。',
                g.nsfwImage && shot,
                shot
                    ? (v) {
                        g.nsfwImage = v;
                        save();
                      }
                    : null),
          ],
          if (g.adultBlock && g.nsfwImage && shot)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('灵敏度', style: Tx.headline.copyWith(color: c.ink)),
                const SizedBox(height: 8),
                _chips(const {'low': '低（少误判）', 'mid': '中（默认）', 'high': '高（多拦一些）'}, g.sensitivity, (k) {
                  g.sensitivity = k as String;
                  save();
                }),
                const SizedBox(height: 8),
                const More('手机里有个认图的小模型（约 6MB，准确率约 98%）。它觉得可疑时，每秒查一次；打开了本地大脑的「看截图」，还会请大脑复查。连续两次都很像才拦。多久截一次，见下面的「重点盯防」。'),
              ]),
            ),
        ]),
      ),
      if (g.adultBlock && g.nsfwImage && shot) ...[
        const SectionLabel('重点盯防'),
        Glass(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('容易出问题的 App，画面查得更勤。', style: Tx.footnote.copyWith(color: c.ink2)),
                const More('重点盯防的 App：每 2 秒查一次，一滑动马上再查。\n画面有点可疑：每 1 秒查一次，持续 2 分钟。\n短视频、信息流、视频：每 6 秒。\n聊天、购物、游戏：每 15 秒。\n学习、阅读、工具、电话短信：不截图。\n电量低于 15% 且没在充电，或手机发热时，放慢。', label: '多久查一次'),
              ]),
            ),
            _switch('内置的重点盯防名单', '推特、微博、YouTube、浏览器等。', g.watchBuiltIn, (v) {
              g.watchBuiltIn = v;
              save();
            }),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: More('推特（X）、Reddit、Telegram、Tumblr、Pixiv、Discord、Instagram、Facebook、微博、TikTok、YouTube、Pinterest 和常见的浏览器。', label: '名单里有谁'),
            ),
            if (g.watch.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: g.watch
                        .map((p) => InputChip(
                            label: Text(_label(p)),
                            onDeleted: () {
                              g.watch.remove(p);
                              save();
                            }))
                        .toList()),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: GlassButton(g.watch.isEmpty ? '自己加要重点盯防的 App' : '改自己加的（${g.watch.length} 个）', onPressed: _addWatch),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: _scanStatus()),
          ]),
        ),
      ],
      ..._antiImpulse(),
      const SectionLabel('屏蔽页面'),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('某个 App 的页面上出现你写的词，就退出那个页面。', style: Tx.footnote.copyWith(color: c.ink2)),
          for (final x in g.pages)
            Row(children: [
              Expanded(child: Text('${x['label']} · 「${x['word']}」', style: Tx.callout.copyWith(color: c.ink))),
              IconButton(
                  icon: Icon(CupertinoIcons.trash, size: 19, color: c.ink2),
                  tooltip: '删除',
                  onPressed: () {
                    g.pages.remove(x);
                    save();
                  }),
            ]),
          const SizedBox(height: 10),
          GlassButton('添加要屏蔽的页面', onPressed: _addPage),
        ]),
      ),
      const SizedBox(height: R.gap),
      Glass(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _switch('看不见的无痕窗口不让用', '只管浏览器。无痕窗口截图是一片黑，里面有什么看不到。', g.ruleOn('incognito'), (v) {
          g.setRule('incognito', 'on', v);
          save();
        }),
      ),
      const SectionLabel('最近的拦截'),
      Glass(
        child: events.isEmpty
            ? Text('还没拦过。守护开着时，记录会出现在这里。', style: Tx.callout.copyWith(color: c.ink2))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: events.map(_event).toList()),
      ),
    ];
  }

  Widget _event(Map e) {
    final c = Bw.of(context);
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
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 48, child: Text('${pad2(d.hour)}:${pad2(d.minute)}', style: Tx.number(14, color: c.ink2, weight: FontWeight.w600))),
        Expanded(
          child: Text(
              '${e['label'] ?? e['title'] ?? e['p'] ?? ''} · $kind${e['level'] != null ? '（第${e['level']}级）' : ''}${reason.isEmpty ? '' : ' · $reason'}${e['minutes'] != null ? ' · 放行${e['minutes']}分钟' : ''}',
              style: Tx.footnote.copyWith(color: c.ink)),
        ),
      ]),
    );
  }

  List<Widget> _ios() {
    final c = Bw.of(context);
    final auth = st['authorized'] == true, sel = st['selected'] is int ? st['selected'] as int : 0, on = st['shielded'] == true;
    return [
      const SectionLabel('让它看得见', top: 0),
      GroupList(children: [
        _perm('通知', '伸手时提醒你、问你值不值。', st['notify'] == true, () async {
          await Guard.open('notify');
          await refresh();
        }),
        _item(CupertinoIcons.eye, '共享屏幕', st['watching'] == true ? '正在看' : '认出你在刷什么', onTap: () => Guard.open('share')),
        _item(CupertinoIcons.square_stack_3d_up, '点开抖音时先到这里', '用快捷指令，设一次就行', onTap: () => Guard.open('shortcut')),
      ]),
      const SectionLabel('真的锁住'),
      if (st['canLock'] == false)
        Glass(child: Text('这个安装包不能锁 App。用苹果开发者账号签名的版本才行。', style: Tx.callout.copyWith(color: c.ink)))
      else ...[
        GroupList(children: [
          _perm('屏幕使用时间', '苹果的权限，用来锁住你选的 App。', auth, () async {
            final ok = await Guard.requestAuth();
            if (!ok && mounted) toast(context, '没有拿到权限。要用苹果开发者账号签名的安装包才行。');
            await refresh();
          }),
          _item(
            CupertinoIcons.square_grid_2x2,
            sel > 0 ? '已经选了 $sel 项' : '选要锁的 App',
            '可以选整个分类，比如「社交」「娱乐」',
            onTap: auth
                ? () async {
                    await Guard.pickApps();
                    await refresh();
                  }
                : null,
          ),
          _item(
            CupertinoIcons.lock,
            '锁住刷的 App',
            st['lockWatching'] == true ? '头 3 天先不锁，第 4 天起生效' : '点开时先看到「走新路」',
            end: Flip(
              value: on,
              onChanged: auth && sel > 0
                  ? (v) async {
                      await Guard.setShield(v);
                      await refresh();
                    }
                  : null,
            ),
          ),
          _item(
            CupertinoIcons.globe,
            '过滤成人网站',
            '用苹果自带的过滤，在 Safari 里生效',
            end: Flip(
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
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text('点开被锁的 App，会看到一页「走新路」和「还是进去」。选「还是进去」放行 10 分钟，到点自己锁回去。专注和见面的时候也会锁。', style: Tx.footnote.copyWith(color: c.ink2)),
        ),
      ],
      ..._pending(),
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
    return ScenePage(
      title: '等一下 · 第$level级',
      line: level >= 4 ? '这一阵先锁住了' : '真的要现在打开吗？',
      children: [
        if ('${sum['week'] ?? ''}'.isNotEmpty) Muted('这周的目标：${sum['week']}'),
        if ('${sum['nextTask'] ?? ''}'.isNotEmpty) Muted('下一个任务：${sum['nextTask']}'),
        const SizedBox(height: 12),
        const LockTipCard(rule: 'open'),
        const SizedBox(height: 16),
        PrimaryButton('不用了，回去', onPressed: () => Navigator.of(context).pop()),
        const SizedBox(height: 10),
        GlassButton('去留白1分钟',
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PracticePage(store: widget.store, mode: 'blank')))),
        const SizedBox(height: 10),
        GlassButton('读10分钟',
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PracticePage(store: widget.store, mode: 'read')))),
        const SizedBox(height: 10),
        const Muted('或者给一个朋友发条消息，约他聊聊天、见个面。'),
        const SectionLabel('还是要用'),
        if (level >= 3)
          TextField(controller: reason, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: '写下为什么现在要用（至少4个字）')),
        const SizedBox(height: 10),
        GlassButton(
          wait > 0 ? '再等 $wait 秒' : (level >= 4 ? '紧急使用 $minutes 分钟' : '继续使用 $minutes 分钟'),
          onPressed: canGo
              ? () async {
                  await Guard.allowFor(minutes);
                  if (!context.mounted) return;
                  toast(context, '已放行 $minutes 分钟。');
                  Navigator.of(context).pop();
                }
              : null,
        ),
      ],
    );
  }
}
