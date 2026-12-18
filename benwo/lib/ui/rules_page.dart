// 脑科学锁机规则（安卓）：规则全部来自「脑科学 1000 条」，每条知识都挂在一条规则上。
// 规则看你在用哪类 App、连续用了多久、几点了、离睡觉多久、最近拿起手机几次……所以是灵活的：
// 同样刷抖音，下午十分钟没事，半夜就会被拦。每条规则都能开关、改数字、看它的依据。
import 'package:material_ui/material_ui.dart';

import '../core/rulebook.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';
import 'library.dart';

const _limitCats = ['shortvideo', 'feed', 'video', 'game', 'shopping'];

class RulesPage extends StatefulWidget {
  final AppStore store;
  const RulesPage({super.key, required this.store});
  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  List<BrainRule> rules = [];

  /// 近 7 天：每条规则触发了几次、你说拦错了几次
  Map<String, int> fired = {}, wrong = {};

  @override
  void initState() {
    super.initState();
    RuleBook.all().then((r) {
      if (mounted) setState(() => rules = r);
    });
    if (Guard.android) _counts();
  }

  Future<void> _counts() async {
    final d = await Guard.data();
    final since = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final f = <String, int>{}, w = <String, int>{};
    for (final e in (d['events'] is List ? d['events'] as List : []).whereType<Map>()) {
      if ((e['t'] is int ? e['t'] as int : 0) < since) continue;
      final r = '${e['rule'] ?? ''}';
      if (r.isEmpty) continue;
      if (e['kind'] == 'wrong') {
        w[r] = (w[r] ?? 0) + 1;
      } else {
        f[r] = (f[r] ?? 0) + 1;
      }
    }
    if (mounted) {
      setState(() {
        fired = f;
        wrong = w;
      });
    }
  }

  /// 选了一个毛病：打开并收紧相关规则；取消：把它改过的数字恢复成默认
  void _toggleProblem(Problem p, bool on) {
    final g = widget.store.guard;
    if (on) {
      g.problems.add(p.id);
      p.rules.forEach((id, m) {
        g.setRule(id, 'on', true);
        m.forEach((k, v) => g.setRule(id, k, v));
      });
      if (p.id == 'adult') {
        g.adultBlock = true;
        g.nsfwImage = true;
        g.sensitivity = 'high';
        g.setRule('incognito', 'on', true);
      }
    } else {
      g.problems.remove(p.id);
      p.rules.forEach((id, m) {
        m.forEach((k, v) {
          if (g.rules[id]?[k] == v) g.rules[id]!.remove(k);
        });
      });
      if (p.id == 'adult' && g.sensitivity == 'high') g.sensitivity = 'mid';
    }
    _save();
  }

  Widget _problems() {
    final g = widget.store.guard;
    return Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('你最想改哪些？', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Muted('选了以后，相关的规则会自动打开、收紧。可以多选，随时能改。'),
        const SizedBox(height: 8),
        Wrap(
            spacing: 6,
            runSpacing: 6,
            children: problems
                .map((p) => FilterChip(label: Text(p.name), selected: g.problems.contains(p.id), onSelected: (v) => _toggleProblem(p, v)))
                .toList()),
        ...problems.where((p) => g.problems.contains(p.id)).map((p) => Padding(padding: const EdgeInsets.only(top: 6), child: Muted('· ${p.name}：${p.why}'))),
      ]),
    );
  }

  Future<void> _save() async {
    await widget.store.save();
    if (mounted) setState(() {});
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
      builder: (c) => AlertDialog(
        title: Text('屏蔽「$label」里的页面'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('写一个只会出现在那个页面上的词。比如屏蔽微信的视频号，可以写那个页面顶部一定会出现的字。'),
          const SizedBox(height: 10),
          TextField(controller: word, decoration: const InputDecoration(hintText: '比如：视频号')),
          const SizedBox(height: 8),
          const Muted('页面上出现这个词时，本我会自动按返回键退出。写得太常见（比如「我」）会误伤别的页面。'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('添加')),
        ],
      ),
    );
    if (ok != true || word.text.trim().isEmpty) return;
    widget.store.guard.pages.add({'pkg': pkg, 'label': label, 'word': word.text.trim()});
    await _save();
  }

  bool _on(BrainRule r) => r.id == 'adult' ? widget.store.guard.adultBlock : widget.store.guard.ruleOn(r.id);

  void _setOn(BrainRule r, bool v) {
    if (r.id == 'adult') {
      widget.store.guard.adultBlock = v;
    } else {
      widget.store.guard.setRule(r.id, 'on', v);
    }
    _save();
  }

  /// 规则下面的小字：这条规则要用到的你的信息
  String? _needs(BrainRule r) {
    final p = widget.store.profile;
    switch (r.id) {
      case 'night':
      case 'windDown':
      case 'morning':
        return p == null ? '先在目标里填好作息（几点睡、几点起），这条规则才会生效。' : '你的作息：${p.sleep} 睡觉，${p.wake} 起床。';
      case 'prime':
        return p == null ? '先在目标里填好作息，这条规则才会生效。' : '你精力最好的时段：${p.focus}。';
      case 'mood':
        return '心情来自每天晚上的复盘（1~2 分算低落）。';
      case 'taskFirst':
        return '「过了时间」是指今天计划里的任务到点了还没打勾。';
      case 'open':
        return '守护名单在「守护」页第四步里选，现在选了 ${widget.store.guard.packages.length} 个。';
      case 'session':
      case 'meet':
        return '在「今天」页点「专注做」或「见面模式」开始。';
      case 'adult':
        return '在「守护」页可以调灵敏度；刷推特、浏览器这类 App 时每 2 秒查一次画面，一滑动就查。';
      case 'incognito':
        return '只管浏览器。无痕窗口截图是一片黑，本我没法判断里面有没有色情内容。';
      default:
        return null;
    }
  }

  /// 自动调过的记录和「固定」开关
  List<Widget> _adaptNote(BrainRule r) {
    final g = widget.store.guard;
    if (!g.autoAdapt || r.params.isEmpty || RuleBook.own.contains(r.id) || r.id == 'adult' || r.id == 'incognito') return [];
    Map<String, dynamic>? last;
    for (final x in widget.store.adaptLog) {
      if (x['rule'] == r.id) {
        last = x;
        break;
      }
    }
    return [
      if (last != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Muted('${last['date']} 自动${last['loose'] == true ? '放松' : '收紧'}：${last['change']}（${last['why']}）'),
        ),
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('固定这条的数字，不自动调'),
          value: g.ruleCfg(r.id)['pin'] == true,
          onChanged: (v) {
            g.setRule(r.id, 'pin', v == true);
            _save();
          },
        ),
      ),
    ];
  }

  Widget _chips(List<int> opts, int value, String Function(int) label, void Function(int) pick) => Wrap(
      spacing: 6,
      children: opts.map((m) => ChoiceChip(label: Text(label(m)), selected: value == m, onSelected: (_) => pick(m))).toList());

  List<Widget> _extra(BrainRule r) {
    final g = widget.store.guard;
    switch (r.id) {
      case 'limit':
        return [
          const SizedBox(height: 6),
          ..._limitCats.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(categoryNames[c] ?? c, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  _chips([0, 15, 30, 60, 90, 120], g.limits[c] ?? 0, (m) => m == 0 ? '不限' : '$m 分钟', (m) {
                    g.limits[c] = m;
                    _save();
                  }),
                ]),
              )),
        ];
      case 'rest':
        return [
          const SizedBox(height: 6),
          const Text('连续刷多久', style: TextStyle(fontWeight: FontWeight.w700)),
          _chips([0, 10, 15, 20, 30, 45], g.contPlay, (m) => m == 0 ? '不限' : '$m 分钟', (m) {
            g.contPlay = m;
            _save();
          }),
          if (g.contPlay > 0) ...[
            const SizedBox(height: 6),
            const Text('然后休息多久', style: TextStyle(fontWeight: FontWeight.w700)),
            _chips([5, 10, 15, 20, 30], g.contRest, (m) => '$m 分钟', (m) {
              g.contRest = m;
              _save();
            }),
          ],
        ];
      case 'page':
        return [
          ...g.pages.map((x) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${x['label']} · 「${x['word']}」'),
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: '删除',
                    onPressed: () {
                      g.pages.remove(x);
                      _save();
                    }),
              )),
          OutlinedButton(onPressed: _addPage, child: const Text('添加要屏蔽的页面')),
        ];
      default:
        return [];
    }
  }

  Widget _card(BrainRule r) {
    final g = widget.store.guard;
    final cfg = g.ruleCfg(r.id);
    final switchable = !RuleBook.own.contains(r.id) || r.id == 'adult';
    final on = !switchable || _on(r);
    final needs = _needs(r);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(r.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            if (switchable) Switch(value: on, onChanged: (v) => _setOn(r, v)),
          ]),
          const SizedBox(height: 2),
          Text('什么时候：${RuleBook.fill(r, cfg, r.when)}'),
          const SizedBox(height: 2),
          Text('会怎样：${RuleBook.fill(r, cfg, r.does)}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (needs != null) ...[const SizedBox(height: 4), Muted(needs)],
          ..._adaptNote(r),
          if ((fired[r.id] ?? 0) > 0 || (wrong[r.id] ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('近 7 天触发 ${fired[r.id] ?? 0} 次${(wrong[r.id] ?? 0) > 0 ? '，你说拦错了 ${wrong[r.id]} 次' : ''}',
                  style: const TextStyle(color: Ac.indigo, fontWeight: FontWeight.w600)),
            ),
          if (on)
            ...r.params.map((p) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    _chips(p.opts, RuleBook.param(r, cfg, p.k), (m) => r.id == 'night' && m == 0 ? '不锁' : '$m', (m) {
                      g.setRule(r.id, p.k, m);
                      _save();
                    }),
                  ]),
                )),
          ..._extra(r),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RuleTipsPage(rule: r))),
              child: Text('依据：${r.tips.length} 条脑科学 ›'),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = rules.fold<int>(0, (a, r) => a + r.tips.length);
    return Tinted(color: Ac.indigo, child: Scaffold(
      appBar: AppBar(title: const Text('脑科学锁机规则')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        Muted(rules.isEmpty
            ? '正在读取规则…'
            : '这 ${rules.length} 条锁机规则全部来自「脑科学 1000 条」：$total 条知识，每一条都挂在一条规则上。规则拦你、提醒你的时候，会告诉你是哪条规则、依据哪条知识。'),
        const SizedBox(height: 6),
        const Muted('规则会看你在用哪类 App、连续用了多久、几点了、离睡觉还有多久、最近拿起手机几次。所以是灵活的：同样刷抖音，下午十分钟没事，半夜就会被拦。真有急事，大多数规则都可以等一等、写理由再用一会儿。'),
        const SizedBox(height: 6),
        const Muted('最重能到哪一步，还受「松紧模式」限制：宽松最多等 10 秒，正常最多写理由（深夜锁机除外），严格可以锁住。'),
        const SizedBox(height: 12),
        _problems(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('让规则自动调松紧'),
          subtitle: const Muted('每天看一次这周的情况：你说「拦错了」2 次以上，就放松一档；被拦下后写理由绕过去 5 次以上，就收紧一档。同一条 3 天内只调一次。成人内容不会自动放松。'),
          value: widget.store.guard.autoAdapt,
          onChanged: (v) {
            widget.store.guard.autoAdapt = v;
            _save();
          },
        ),
        for (final grp in RuleBook.groups) ...[
          H2(grp),
          ...rules.where((r) => r.group == grp).map(_card),
        ],
      ]),
    ));
  }
}

/// 一条规则的全部依据
class RuleTipsPage extends StatefulWidget {
  final BrainRule rule;
  const RuleTipsPage({super.key, required this.rule});
  @override
  State<RuleTipsPage> createState() => _RuleTipsPageState();
}

class _RuleTipsPageState extends State<RuleTipsPage> {
  List<Tip> all = [];

  @override
  void initState() {
    super.initState();
    Tips.all().then((a) {
      if (mounted) setState(() => all = a);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.rule;
    return Tinted(color: Ac.indigo, child: Scaffold(
      appBar: AppBar(title: Text(r.name)),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        itemCount: r.tips.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Muted('这条规则有 ${r.tips.length} 条依据。规则每触发一次，拦截页上就换下一条；证据「强」的先出现，「弱」的标成「你可能不知道」，只当参考。'),
            );
          }
          final n = r.tips[i - 1];
          if (n >= all.length) return const SizedBox();
          return Padding(padding: const EdgeInsets.only(bottom: 10), child: Box(child: TipView(t: all[n], no: n + 1)));
        },
      ),
    ));
  }
}
