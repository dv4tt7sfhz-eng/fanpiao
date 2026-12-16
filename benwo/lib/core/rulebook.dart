// 脑科学锁机规则：「脑科学 1000 条」全部挂在这些规则上（assets/rulebook.json，由 tool/make_rulebook.py 生成）。
// 每条知识只属于一条规则。规则拦你、锁住或提醒你的时候，会说出是哪条规则，
// 并从这条规则的知识里轮流拿一条给你看：证据「强」的先出现，然后「中」，最后「弱」。
// 安卓上真正判断和拦截的是原生的 RuleBook.kt / RuleEngine.kt，这里负责显示和设置。
import 'dart:convert';

import 'package:flutter/services.dart';

class RuleParam {
  final String k, label;
  final int def;
  final List<int> opts;
  const RuleParam(this.k, this.label, this.def, this.opts);
}

class BrainRule {
  final String id, name, group, act, when, does;
  final List<RuleParam> params;

  /// 挂在这条规则上的知识（在 1000 条里的位置，从 0 开始），证据强的在前
  final List<int> tips;
  const BrainRule(this.id, this.name, this.group, this.act, this.when, this.does, this.params, this.tips);
}

class RuleBook {
  static List<BrainRule>? _rules;
  static List<String> groups = [];
  static final Map<int, String> _ruleOfTip = {};

  /// 有自己设置的规则（开关不在规则页上）：守护名单、额度、连续休息、屏蔽页面、专注、见面、严格锁机
  static const own = {'open', 'limit', 'rest', 'page', 'session', 'meet', 'protect'};

  /// 测试时直接给内容
  static void use(String raw) {
    final m = jsonDecode(raw) as Map;
    groups = (m['groups'] as List? ?? []).map((e) => '$e').toList();
    _ruleOfTip.clear();
    _rules = (m['rules'] as List? ?? []).whereType<Map>().map((r) {
      final params = (r['params'] as List? ?? [])
          .whereType<Map>()
          .map((p) => RuleParam('${p['k']}', '${p['label']}', p['def'] is int ? p['def'] as int : 0,
              (p['opts'] as List? ?? []).map((e) => e is int ? e : int.tryParse('$e') ?? 0).toList()))
          .toList();
      final tips = (r['tips'] as List? ?? []).map((e) => e is int ? e : int.tryParse('$e') ?? 0).toList();
      final id = '${r['id']}';
      for (final t in tips) {
        _ruleOfTip[t] = id;
      }
      return BrainRule(id, '${r['name']}', '${r['group']}', '${r['act']}', '${r['when']}', '${r['does']}', params, tips);
    }).toList();
  }

  static Future<List<BrainRule>> all() async {
    if (_rules != null) return _rules!;
    try {
      use(await rootBundle.loadString('assets/rulebook.json'));
    } catch (_) {
      _rules = [];
    }
    return _rules!;
  }

  static BrainRule? byId(String id) {
    for (final r in _rules ?? const <BrainRule>[]) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// 这条知识挂在哪条规则上（要先 all()）
  static BrainRule? ofTip(int i) {
    final id = _ruleOfTip[i];
    return id == null ? null : byId(id);
  }

  static int param(BrainRule r, Map<String, dynamic> cfg, String k) {
    final v = cfg[k];
    if (v is int) return v;
    for (final p in r.params) {
      if (p.k == k) return p.def;
    }
    return 0;
  }

  /// 把「{wait} 分钟」换成你设的数字
  static String fill(BrainRule r, Map<String, dynamic> cfg, String t) {
    var s = t;
    for (final p in r.params) {
      s = s.replaceAll('{${p.k}}', '${param(r, cfg, p.k)}');
    }
    return s;
  }
}

String actName(String a) =>
    const {'nudge': '提醒一句', 'wait': '等 10 秒', 'reason': '写理由', 'lock': '锁住', 'rest': '强制休息', 'back': '退出页面'}[a] ?? a;

/// 你最想改的毛病 → 打开并收紧哪些规则（数字都在规则自己的选项里）
class Problem {
  final String id, name, why;
  final Map<String, Map<String, int>> rules;
  const Problem(this.id, this.name, this.why, this.rules);
}

const problems = [
  Problem('night', '晚上停不下来', '过了睡觉时间再刷 10 分钟就锁到早上；睡前一个半小时开始提醒', {
    'night': {'lock': 10},
    'windDown': {'before': 90},
  }),
  Problem('scroll', '一刷就停不下来', '短视频、信息流刷 10 分钟就等 10 秒，20 分钟要写理由；视频 30 分钟', {
    'scroll': {'wait': 10, 'reason': 20},
    'video': {'wait': 30, 'reason': 60},
    'game': {'wait': 20, 'reason': 45},
  }),
  Problem('pickup', '老是拿起手机', '30 分钟里亮屏 6 次就要等 10 秒；离开又回来第 2 次就拦', {
    'pickup': {'n': 6},
    'boredom': {'n': 2},
  }),
  Problem('adult', '色情内容', '灵敏度调到高；识别到后 30 分钟打不开；无痕窗口一律不让用', {
    'adult': {'block': 30},
  }),
  Problem('focus', '学习时分心', '任务落后刷 5 分钟就等 10 秒；5 分钟切换 8 次就提醒', {
    'taskFirst': {'wait': 5, 'reason': 15},
    'switch': {'n': 8},
    'prime': {'min': 5},
  }),
  Problem('morning', '起床就刷', '起床后一个半小时里打开短视频、信息流、新闻要等 10 秒', {
    'morning': {'after': 90},
  }),
  Problem('mood', '心情不好就刷', '复盘里心情低落时，刷 10 分钟就提醒你换个方式', {
    'mood': {'min': 10},
  }),
];
