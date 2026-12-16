// 规则自动调松紧：每天看一次近 7 天的拦截记录。
// · 你说「拦错了」2 次以上 → 这条规则放松一档（晚一点拦、次数多一点才拦），少冤枉你；
// · 被拦下后写理由绕过去 5 次以上 → 收紧一档（早一点拦），说明现在的门槛太容易跨过去。
// 同一条规则 3 天内只调一次；你点了「固定」的、成人内容和你自己定的规矩（额度、连续休息、屏蔽页面）不自动调。
import 'dates.dart';
import 'rulebook.dart';
import 'store.dart';

class RuleAdapt {
  /// 数字越大越宽松的（等多久、刷多久、几次）
  static const looserUp = {'wait', 'reason', 'min', 'n', 'nudge', 'lock'};

  /// 数字越小越宽松的（起床后多久内、睡前多久、放行后多久内）
  static const looserDown = {'after', 'before', 'gap'};

  /// 不自动调的规则
  static const skip = {'adult', 'incognito', 'page', 'limit', 'rest', 'session', 'meet', 'protect', 'open'};

  /// 往宽松（loose = true）或严格挪一档；挪不动就返回 null
  static int? step(RuleParam p, int v, bool loose) {
    final opts = p.opts.where((o) => !(p.k == 'lock' && o == 0)).toList()..sort();
    if (opts.isEmpty || (p.k == 'lock' && v == 0)) return null;
    final up = looserUp.contains(p.k) == loose;
    if (up) {
      for (final o in opts) {
        if (o > v) return o;
      }
    } else {
      for (final o in opts.reversed) {
        if (o < v) return o;
      }
    }
    return null;
  }

  /// 每天跑一次。返回这次调了几条
  static Future<int> daily(AppStore s, Map<String, dynamic> data, {DateTime? now}) async {
    final today = now == null ? todayStr() : '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (s.adaptDay == today) return 0;
    s.adaptDay = today;
    final g = s.guard;
    if (!g.autoAdapt) return 0;
    final rules = await RuleBook.all();
    final since = (now ?? DateTime.now()).subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final ev = (data['events'] is List ? data['events'] as List : []).whereType<Map>().where((e) => (e['t'] is int ? e['t'] as int : 0) >= since).toList();
    var changed = 0;
    for (final r in rules) {
      if (skip.contains(r.id) || r.params.isEmpty || !g.ruleOn(r.id) || g.ruleCfg(r.id)['pin'] == true) continue;
      final last = s.adaptLog.where((x) => x['rule'] == r.id).map((x) => '${x['date']}').fold<String>('', (a, b) => b.compareTo(a) > 0 ? b : a);
      if (last.isNotEmpty && daysBetween(last, today) < 3) continue;
      final wrong = ev.where((e) => e['kind'] == 'wrong' && e['rule'] == r.id).length;
      final passed = ev.where((e) => e['kind'] == 'pass' && e['rule'] == r.id).length;
      bool? loose;
      String why = '';
      if (wrong >= 2) {
        loose = true;
        why = '这周你说拦错了 $wrong 次';
      } else if (passed >= 5) {
        loose = false;
        why = '这周被拦下后写理由绕过去 $passed 次，说明门槛太容易跨过去';
      }
      if (loose == null) continue;
      final cfg = g.ruleCfg(r.id);
      final parts = <String>[];
      for (final p in r.params) {
        final v = RuleBook.param(r, cfg, p.k);
        final n = step(p, v, loose);
        if (n == null) continue;
        g.setRule(r.id, p.k, n);
        parts.add('${p.label.replaceAll(RegExp(r'（.*?）'), '')} $v → $n');
      }
      if (parts.isEmpty) continue;
      s.adaptLog.insert(0, {'date': today, 'rule': r.id, 'name': r.name, 'loose': loose, 'change': parts.join('；'), 'why': why});
      changed++;
    }
    if (s.adaptLog.length > 30) s.adaptLog = s.adaptLog.take(30).toList();
    return changed;
  }
}
