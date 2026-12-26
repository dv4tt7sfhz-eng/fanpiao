// 冷静期：把守护改松（关掉规则、调高数字、关掉色情识别、从名单里删 App……）要等几个小时才生效；改严马上生效。
// 脑科学 1000 条「冷静时提前做决定」「冷静时会低估冲动」：冲动的时候最想做的，就是把拦着自己的东西关掉。
// 做法：每次保存时比较改之前和改之后的守护设置，改松的部分先改回去，排进「待生效」，到点自动生效，也可以撤回。
import 'rulebook.dart';

class PendingChange {
  final String path;
  final dynamic value;
  final int at;
  final String desc;
  const PendingChange(this.path, this.value, this.at, this.desc);
  Map<String, dynamic> toJson() => {'path': path, 'value': value, 'at': at, 'desc': desc};
  factory PendingChange.fromJson(Map m) =>
      PendingChange('${m['path']}', m['value'], m['at'] is int ? m['at'] as int : 0, '${m['desc'] ?? ''}');
}

/// 睡觉的那一段（起、止都是 HH:MM，可以跨过半夜；一样就是没有）
class Night {
  final int from, to;
  const Night(this.from, this.to);
  factory Night.of(String sleep, String wake) => Night(_hm(sleep, 1410), _hm(wake, 420));
  static int _hm(String s, int d) {
    final p = s.split(':').map(int.tryParse).toList();
    return p.length == 2 && p[0] != null && p[1] != null ? (p[0]! * 60 + p[1]!) % 1440 : d;
  }

  bool has(int m) => from == to ? false : (from < to ? m >= from && m < to : m >= from || m < to);

  /// 有没有哪一分钟本来算睡觉、改了以后不算了
  bool looserThan(Night old) => Iterable<int>.generate(1440).any((m) => old.has(m) && !has(m));

  /// [t] 落在这一段里的话，这一段什么时候完；不在里面就是它自己
  DateTime after(DateTime t) {
    final m = t.hour * 60 + t.minute;
    if (!has(m)) return t;
    return DateTime(t.year, t.month, t.day + (m >= to ? 1 : 0), to ~/ 60, to % 60);
  }

  static String text(String sleep, String wake) => sleep == wake ? '没有' : '$sleep–$wake';
}

class Cooldown {
  static const _sens = {'low': 0, 'mid': 1, 'high': 2};
  static const _mode = {'loose': 0, 'normal': 1, 'auto': 1, 'strict': 2};
  static const _bools = {
    'adultBlock': '识别到色情内容时拦住',
    'nsfwImage': '用截图识别色情画面',
    'sample': '每 30 秒识别你在干什么',
    'watchBuiltIn': '内置的重点盯防名单',
    'protectGuard': '设置保护',
  };
  static const _lists = {'packages': '刷的 App', 'watch': '重点盯防', 'pages': '屏蔽页面'};

  /// 规则里的数字：越大越宽松的（等多久、刷多久、几次）
  static const looserUp = {'wait', 'reason', 'min', 'n', 'nudge', 'lock'};

  /// 越小越宽松的（起床后多久内、睡前多久、放行后多久内）
  static const looserDown = {'after', 'before', 'gap'};

  static void put(Map<String, dynamic> m, String path, dynamic v) {
    final ks = path.split('.');
    Map cur = m;
    for (final k in ks.take(ks.length - 1)) {
      cur = (cur[k] is Map ? cur[k] : (cur[k] = <String, dynamic>{})) as Map;
    }
    cur[ks.last] = v;
  }

  static String keyOf(dynamic x) => x is Map ? '${x['pkg']}|${x['word']}' : '$x';

  static PendingChange follow(PendingChange p, Map<String, dynamic> old, Map<String, dynamic> now) {
    if (!_lists.containsKey(p.path) && p.path != 'skipApps') return p;
    final o = old[p.path] is List ? old[p.path] as List : const [], n = now[p.path] is List ? now[p.path] as List : const [];
    final ok = o.map(keyOf).toSet(), nk = n.map(keyOf).toSet();
    final v = [...(p.value is List ? p.value as List : const [])]..removeWhere((x) => ok.contains(keyOf(x)) && !nk.contains(keyOf(x)));
    final have = v.map(keyOf).toSet();
    v.addAll(n.where((x) => !ok.contains(keyOf(x)) && !have.contains(keyOf(x))));
    return PendingChange(p.path, v, p.at, p.desc);
  }

  /// 比较改之前（old）和改之后（now），返回改松了哪些（path → 新的值、说明）。now 里改松的地方会被改回旧值
  static List<PendingChange> split(Map<String, dynamic> old, Map<String, dynamic> now, int at) {
    final out = <PendingChange>[];
    void delay(String path, dynamic newValue, dynamic oldValue, String desc) {
      out.add(PendingChange(path, newValue, at, desc));
      put(now, path, oldValue);
    }

    _bools.forEach((k, name) {
      if (old[k] != false && now[k] == false) delay(k, false, old[k] ?? true, '关掉「$name」');
    });
    final os = _sens['${old['sensitivity'] ?? 'mid'}'] ?? 1, ns = _sens['${now['sensitivity'] ?? 'mid'}'] ?? 1;
    if (ns < os) delay('sensitivity', now['sensitivity'], old['sensitivity'], '灵敏度调低');
    final om = _mode['${old['mode'] ?? 'auto'}'] ?? 1, nm = _mode['${now['mode'] ?? 'auto'}'] ?? 1;
    if (nm < om) delay('mode', now['mode'], old['mode'], '松紧模式调松');
    final oc = old['coolHours'] is int ? old['coolHours'] as int : 0, nc = now['coolHours'] is int ? now['coolHours'] as int : 0;
    if (nc < oc) delay('coolHours', nc, oc, '冷静期从 $oc 小时改成 ${nc == 0 ? '关掉' : '$nc 小时'}');
    // 每日额度、连续使用就休息
    final ol = old['limits'] is Map ? old['limits'] as Map : const {}, nl = now['limits'] is Map ? now['limits'] as Map : const {};
    for (final c in {...ol.keys, ...nl.keys}) {
      final o = ol[c] is int ? ol[c] as int : 0, n = nl[c] is int ? nl[c] as int : 0;
      if (o > 0 && (n == 0 || n > o)) delay('limits.$c', n, o, '每日额度「${categoryLabel('$c')}」${n == 0 ? '改成不限' : '$o → $n 分钟'}');
    }
    final op = old['contPlay'] is int ? old['contPlay'] as int : 0, np = now['contPlay'] is int ? now['contPlay'] as int : 0;
    if (op > 0 && (np == 0 || np > op)) delay('contPlay', np, op, '连续刷多久就休息：${np == 0 ? '改成不限' : '$op → $np 分钟'}');
    final orr = old['contRest'] is int ? old['contRest'] as int : 10, nr = now['contRest'] is int ? now['contRest'] as int : 10;
    if (nr < orr) delay('contRest', nr, orr, '休息时间 $orr → $nr 分钟');
    // 名单：删掉的要等，新加的马上生效
    _lists.forEach((k, name) {
      final o = old[k] is List ? old[k] as List : const [], n = now[k] is List ? now[k] as List : const [];
      final nk = n.map(keyOf).toSet();
      final removed = o.where((x) => !nk.contains(keyOf(x))).toList();
      if (removed.isEmpty) return;
      final ok = o.map(keyOf).toSet();
      final keep = [...o, ...n.where((x) => !ok.contains(keyOf(x)))];
      delay(k, n, keep, '从「$name」里删掉 ${removed.length} 个');
    });
    // 「不算刷的 App」：和上面相反，新加的是改松（要等），拿掉是改严（马上生效）
    final os0 = old['skipApps'] is List ? old['skipApps'] as List : const [], ns0 = now['skipApps'] is List ? now['skipApps'] as List : const [];
    final had = os0.map(keyOf).toSet();
    final added = ns0.where((x) => !had.contains(keyOf(x))).toList();
    if (added.isNotEmpty) {
      delay('skipApps', ns0, ns0.where((x) => had.contains(keyOf(x))).toList(), '把 ${added.length} 个 App 从「刷的 App」里拿掉');
    }
    // 脑科学锁机规则：关掉、数字调松
    final orl = old['rules'] is Map ? old['rules'] as Map : const {}, nrl = now['rules'] is Map ? now['rules'] as Map : const {};
    for (final id in {...orl.keys, ...nrl.keys}.map((e) => '$e')) {
      final o = orl[id] is Map ? orl[id] as Map : const {}, n = nrl[id] is Map ? nrl[id] as Map : const {};
      final r = RuleBook.byId(id);
      final name = r?.name ?? id;
      if (o['on'] != false && n['on'] == false) delay('rules.$id.on', false, o['on'] ?? true, '关掉规则「$name」');
      if (r == null) continue;
      for (final p in r.params) {
        final ov = o[p.k] is int ? o[p.k] as int : p.def, nv = n[p.k] is int ? n[p.k] as int : p.def;
        if (ov == nv) continue;
        final looser = p.k == 'lock'
            ? (nv == 0 && ov != 0) || (ov != 0 && nv > ov)
            : looserUp.contains(p.k)
                ? nv > ov
                : looserDown.contains(p.k) && nv < ov;
        if (looser) delay('rules.$id.${p.k}', nv, ov, '「$name」${p.label.replaceAll(RegExp(r'（.*?）'), '')}：$ov → ${p.k == 'lock' && nv == 0 ? '不锁' : nv}');
      }
    }
    return out;
  }

  static String categoryLabel(String c) =>
      const {'shortvideo': '短视频', 'feed': '刷信息流', 'video': '长视频', 'game': '游戏', 'shopping': '购物'}[c] ?? c;
}
