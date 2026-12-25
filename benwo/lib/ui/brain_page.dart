// 本地大脑：在手机上跑谷歌的 Gemma 4（E4B 最强 / E2B 更快），不联网也能判断你在做什么、决定要不要拦。
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'common.dart';

class BrainPage extends StatefulWidget {
  final AppStore store;
  const BrainPage({super.key, required this.store});
  @override
  State<BrainPage> createState() => _BrainPageState();
}

class _BrainPageState extends State<BrainPage> {
  Map<String, dynamic> st = {};
  Map<String, dynamic> dev = {};
  List<Map> log = [];
  Timer? timer;
  bool testing = false;
  String testText = '';

  @override
  void initState() {
    super.initState();
    _refresh();
    timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh(quiet: true));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  List<Map> get models => (st['models'] is List ? st['models'] as List : const []).whereType<Map>().toList();
  String get active => widget.store.brain.model.isNotEmpty ? widget.store.brain.model : '${st['recommended'] ?? 'e2b'}';

  Future<void> _refresh({bool quiet = false}) async {
    final s = await Guard.brainStatus();
    final busyDl = models.any((m) => m['downloading'] == true);
    if (quiet && !busyDl && st.isNotEmpty) return;
    final d = dev.isEmpty ? await Guard.status() : dev;
    final data = quiet ? null : await Guard.data();
    await RuleBook.all();
    if (!mounted) return;
    setState(() {
      st = s;
      dev = d;
      if (data != null) log = (data['brainLog'] is List ? data['brainLog'] as List : []).whereType<Map>().toList().reversed.take(30).toList();
      widget.store.brainReady = s['ready'] == true;
    });
  }

  Future<void> _set(void Function() f) async {
    f();
    await widget.store.save();
    await _refresh();
  }

  Future<void> _download(String id) async {
    final b = widget.store.brain;
    final m = await Guard.modelDownload(id, b.src, b.cellular);
    if (mounted) toast(context, m == '开始下载' ? '开始下载了，通知栏能看到进度。下载完之前可以正常用手机。' : m);
    await _refresh();
  }

  Future<void> _test() async {
    setState(() {
      testing = true;
      testText = '';
    });
    try {
      final r = await Guard.brainTest();
      final d = r['decision'] is Map ? r['decision'] as Map : {};
      testText = '用 ${r['backend']} 计算，加载用了 ${((r['loadMs'] ?? 0) / 1000).toStringAsFixed(1)} 秒，判断用了 ${((d['ms'] ?? 0) / 1000).toStringAsFixed(1)} 秒。\n'
          '例子：在抖音刷搞笑视频。\n'
          '它看到的：${d['doing'] ?? ''}（${categoryNames[d['cat']] ?? '其他'}）';
    } catch (e) {
      testText = '没成功：${'$e'.replaceFirst('Exception: ', '')}';
    }
    if (mounted) setState(() => testing = false);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.store.brain;
    final ram = st['ram'] is int ? st['ram'] as int : 0;
    final rec = '${st['recommended'] ?? ''}';
    final err = '${st['lastError'] ?? ''}';
    return ScenePage(
      scene: 'brain',
      title: '本地大脑',
      onRefresh: _refresh,
      children: [
          const Glass(child: Muted('本地大脑是装在你手机里的 AI 模型（谷歌 2026 年出的 Gemma 4）。下载一次以后，不联网也能用：\n'
              '· 每 30 秒看一眼你在做什么：是在刷，还是在学习、聊作业；\n'
              '· 你点了「我来做事」以后，它看你是不是真的在做事：在做就一直放行，刷起来了才带你回来；\n'
              '· 截图里可能有色情内容时，帮图片小模型再看一眼，免得冤枉你；\n'
              '· 没填 AI 的 API Key 时，帮你排计划、做每小时分析。\n'
              '屏幕文字和截图只在手机里用，不会上传。')),
          if (!Guard.android) const Padding(padding: EdgeInsets.only(top: 12), child: Glass(child: Text('iPhone 留给屏幕识别的内存很小，放不下大模型。现在用苹果自带的识字加规则来判断，也在手机里完成；大模型目前只在安卓手机上可用。'))),
          if (Guard.android) ...[
            const SectionLabel('你的手机'),
            Glass(
              child: Text(ram == 0
                  ? '正在读取…'
                  : '${dev['brand'] ?? ''} ${dev['model'] ?? ''}，运行内存大约 $ram GB。\n'
                      '${rec == 'e4b' ? '推荐用 Gemma 4 E4B（最强）。' : rec == 'e2b' ? '推荐用 Gemma 4 E2B（更快）。E4B 在你的手机上可能会卡或被系统关掉。' : '内存比较小，本地大脑可能跑不动，建议只用规则和图片小模型。'}'),
            ),
            const SectionLabel('选择模型'),
            ...models.map((m) => _model(m, rec)),
            const SizedBox(height: 4),
            const Muted('下载线路'),
            Wrap(
                spacing: 8,
                children: (st['sources'] is Map ? (st['sources'] as Map) : const {'ms': '魔搭社区（国内，推荐）'})
                    .entries
                    .map((e) => ChoiceChip(label: Text('${e.value}'), selected: b.src == e.key, onSelected: (_) => _set(() => b.src = '${e.key}')))
                    .toList()),
            const SizedBox(height: R.gap),
            GroupList(children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('允许用流量下载'),
                subtitle: const Muted('模型有 2~4GB，默认只在连着 Wi-Fi 时下载。'),
                value: b.cellular,
                onChanged: (v) => _set(() => b.cellular = v),
              ),
            ]),
            const SizedBox(height: R.gap),
            Muted('也可以在电脑上下载好，用数据线拷到手机的 ${st['dir'] ?? 'Android/data/com.benwo.benwo/files/models'} 文件夹里。'),
            const SectionLabel('怎么用'),
            GroupList(children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('打开本地大脑'),
                subtitle: Muted(st['ready'] == true
                    ? '已经可以用了${st['loaded'] == true ? '（已加载，用 ${st['backend']} 计算）' : '（第一次用时加载，要几秒钟）'}'
                    : '先下载上面的模型'),
                value: b.enabled,
                onChanged: (v) => _set(() => b.enabled = v),
              ),
            ]),
            const SizedBox(height: 16),
            const Text('多久判断一次', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text('标准'), selected: b.freq == 'smart', onSelected: (_) => _set(() => b.freq = 'smart')),
              ChoiceChip(label: const Text('最强'), selected: b.freq == 'max', onSelected: (_) => _set(() => b.freq = 'max')),
              ChoiceChip(label: const Text('省电'), selected: b.freq == 'save', onSelected: (_) => _set(() => b.freq = 'save')),
            ]),
            const SizedBox(height: 4),
            Muted(b.freq == 'max'
                ? '不管用什么 App，每 30 秒都判断一次。最准，但更费电、手机会热。'
                : b.freq == 'save'
                    ? '换 App 时才判断，最多 10 分钟一次（重点盯防的 App 2 分钟一次）。最省电。'
                    : '刷推特这类重点盯防的 App、短视频、游戏、视频时每 30 秒判断一次；学习、工具类 App 5 分钟一次；聊天 2 分钟一次。画面检查另外按风险更快地查，不受这里影响。'),
            const SizedBox(height: R.gap),
            GroupList(children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('让大脑看截图'),
                subtitle: const Muted('除了屏幕上的文字，还看画面，判断更准（比如认出你在看什么视频）。会更费电，需要安卓 11 以上。'),
                value: b.vision,
                onChanged: (v) => _set(() => b.vision = v),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('用显卡加速'),
                subtitle: const Muted('大多数手机用显卡（GPU）更快、更省电；如果你的手机加载失败或很卡，可以关掉试试。'),
                value: b.gpu,
                onChanged: (v) => _set(() => b.gpu = v),
              ),
            ]),
            const SizedBox(height: R.gap),
            const Muted('它只看，不决定拦不拦。什么时候出手，由三条路决定；色情内容例外，看到就先带你离开。'),
            const SectionLabel('试一试'),
            PrimaryButton(testing ? '正在加载和判断，第一次可能要等 10~60 秒…' : '用一个例子测试', onPressed: testing || st['ready'] != true ? null : _test),
            if (testing) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kAccent)),
            if (testText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Glass(child: Text(testText))),
            if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('上次出错：$err', style: const TextStyle(color: kAccent))),
            if ('${st['broken'] ?? ''}'.isNotEmpty || st['gpuBroken'] == true)
              TextButton(
                  onPressed: () async {
                    await Guard.brainReset();
                    await _refresh();
                    if (context.mounted) toast(context, '已经清掉了出错记录，可以再试一次。');
                  },
                  child: const Text('重新尝试（清掉出错记录）')),
            const SectionLabel('最近的判断'),
            if (log.isEmpty) const Glass(child: Muted('还没有。打开本地大脑、开着守护用一会儿手机，这里就会有记录。')),
            if (log.isNotEmpty)
              GroupList(children: [
                for (final e in log)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_hm(e)} · ${e['label'] ?? ''} · ${e['doing'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Muted('${categoryNames[e['cat']] ?? '其他'}${e['action'] == 'lock' ? '，先带你离开了' : ''}（${((e['ms'] ?? 0) / 1000).toStringAsFixed(1)} 秒）'),
                      ]),
                    ),
                  ),
              ]),
          ],
      ],
    );
  }

  String _hm(Map e) {
    final d = DateTime.fromMillisecondsSinceEpoch(e['t'] is int ? e['t'] as int : 0);
    return '${pad2(d.hour)}:${pad2(d.minute)}';
  }

  Widget _model(Map m, String rec) {
    final id = '${m['id']}';
    final b = widget.store.brain;
    final using = active == id;
    final gb = ((m['size'] ?? 0) / 1e9).toStringAsFixed(1);
    final downloading = m['downloading'] == true;
    final total = m['total'] is int && (m['total'] as int) > 0 ? m['total'] as int : (m['size'] is int ? m['size'] as int : 1);
    final got = m['bytes'] is int ? m['bytes'] as int : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${m['name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            if (rec == id) const Text('推荐', style: TextStyle(color: kAccent, fontWeight: FontWeight.w700)),
          ]),
          Muted('${m['desc']}  大小约 $gb GB。'),
          if (downloading) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: got / total, color: kAccent, backgroundColor: kAccent.withValues(alpha: 0.12)),
            const SizedBox(height: 4),
            Muted('${(got / 1e9).toStringAsFixed(2)} / ${(total / 1e9).toStringAsFixed(2)} GB${m['paused'] != null ? ' · ${m['paused']}' : ''}'),
          ],
          if (m['error'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${m['error']}', style: const TextStyle(color: kAccent))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (m['downloaded'] == true && !using) PrimaryButton('用这个', expand: false, height: 44, onPressed: () => _set(() => b.model = id)),
            if (m['downloaded'] == true && using) const Pill('正在用', color: kAccent, filled: true),
            if (m['downloaded'] != true && !downloading) PrimaryButton('下载', expand: false, height: 44, onPressed: () => _download(id)),
            if (downloading)
              GlassButton('取消下载', expand: false, height: 44, onPressed: () async {
                await Guard.modelCancel(id);
                await _refresh();
              }),
            if (m['downloaded'] == true || (m['error'] != null && !downloading))
              TextButton(
                  onPressed: () async {
                    await Guard.modelDelete(id);
                    await _refresh();
                  },
                  child: const Text('删除')),
            if (m['downloaded'] != true && !using) TextButton(onPressed: () => _set(() => b.model = id), child: const Text('下载好后用这个')),
          ]),
        ]),
      ),
    );
  }
}
