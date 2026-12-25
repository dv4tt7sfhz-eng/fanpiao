// 照你的记录，每天给一条能做的事：你最常在几点、因为什么伸手，就从知识库里挑一条对着它的。
// 全是纯函数，只在这台设备上算，同样的记录结果一样。
import 'dart:convert';

import 'package:flutter/services.dart';

import 'dates.dart';

const adviceRoads = ['tired', 'bored', 'avoid'];
const adviceNames = {'tired': '累', 'bored': '无聊', 'avoid': '躲事'};
const _stages = ['observe', 'build', 'firm', 'hold'];

/// 什么时候做才合适
enum Fit { any, night, day }

/// 知识库里每条「做法」压成一句「做什么」，用原标题对上（assets/tips.json 的 t）：几分钟、什么时候合适
const _short = <String, (String, int, Fit)>{
  '留一句「下一步」再切换': ('停下来之前，写一句回来先做什么', 5, Fit.any),
  '一半的分心来自自己': ('想切走时，先问一句：我要去干什么', 5, Fit.any),
  '把挂念的事写下来': ('用 2 分钟，把心里挂着的事写成清单', 5, Fit.any),
  '短暂换个目标能恢复': ('站起来看看窗外，伸个懒腰', 5, Fit.any),
  '带着好奇心学': ('学之前，先写一个想知道答案的问题', 5, Fit.any),
  '不确定的奖励最让人停不下来': ('想再划一条时，说一句：这是设计出来的', 5, Fit.any),
  '拿起手机前说出目的': ('拿起手机前，先说出要用它做什么', 5, Fit.any),
  '为无聊准备替代动作': ('定好无聊时做什么：喝水、看窗外、翻书', 5, Fit.any),
  '别把手机当唯一的安慰': ('心情不好时，先散散步或找人聊几句', 10, Fit.any),
  '多巴胺管「想要」不管「快乐」': ('刷完停一下，问问自己现在感觉怎样', 5, Fit.any),
  '看见进步最有动力': ('写下一件今天往前走了一步的事', 5, Fit.any),
  '先行动，动力随后': ('没动力的那件事，先做 5 分钟', 5, Fit.any),
  '拖延其实是在躲情绪': ('写下拖着的那件事，哪一部分最难受', 5, Fit.any),
  '原谅自己能减少拖延': ('写一句：下次我从哪一步开始', 5, Fit.any),
  '冲动冲浪': ('想刷时留意身体的感觉，等它慢慢退去', 5, Fit.any),
  '如果……就……计划': ('写下：想刷手机时，我先做 3 个深呼吸', 5, Fit.any),
  '把诱惑想得抽象一点': ('把短视频想成「别人设计好的广告流」', 5, Fit.any),
  '动一动能压住冲动': ('想刷时去走一圈，或做几个深蹲', 5, Fit.any),
  '给坏习惯找替代动作': ('想刷时站起来倒杯水，或拿起书', 5, Fit.any),
  '越压抑越会冒出来': ('挑一件具体的事，把注意力放上去', 10, Fit.any),
  '想想「为什么」': ('想刷时问一句：这件事我为什么要做', 5, Fit.any),
  '提前想好失败后怎么补': ('写下：哪天没做到，第二天我会做什么', 5, Fit.any),
  '换只手打断习惯': ('把手机换到另一边口袋', 5, Fit.any),
  '想象过程比想象结果有用': ('用 1 分钟，想一遍做这件事的每一步', 5, Fit.any),
  '模糊的任务最容易拖': ('把拖着的那件事，拆到清楚的第一步', 5, Fit.any),
  '睡前写明天的待办': ('睡前花 5 分钟，写下明天要做的事', 5, Fit.night),
  '睡不着就起床': ('睡不着就换个地方看看书，困了再回来', 10, Fit.night),
  '睡不着别一直看时间': ('睡前把时钟转过去，手机放远', 5, Fit.night),
  '担忧和解决问题不一样': ('写下担心的事，再写现在能做的一步', 5, Fit.any),
  '渐进式肌肉放松': ('睡前从脚到头，每处绷紧 5 秒再放松', 10, Fit.night),
  '写下最坏、最可能、最好的结果': ('写下那件事最坏、最可能、最好的结果', 5, Fit.any),
  '给情绪起名字': ('给现在的心情起个名字，说出来', 5, Fit.any),
  '换个角度看': ('问自己一句：这件事还能怎么理解', 5, Fit.any),
  '反刍和反思不同': ('原地打转时，问一句：下一步能做什么', 5, Fit.any),
  '退一步看自己': ('想象是一个朋友遇到了这件事', 5, Fit.any),
  '情绪不等于事实': ('说一句：感觉很糟，事情未必真的糟', 5, Fit.any),
  '找证据': ('写下一个坏念头，再写支持和反对的证据', 10, Fit.any),
  '接纳情绪': ('对自己说：难受是正常的，允许它在', 5, Fit.any),
  '「我注意到我有个想法」': ('坏念头前面加一句：我注意到我有个想法', 5, Fit.any),
  '正念是什么': ('花几分钟，只感受自己的呼吸', 5, Fit.any),
  '慢呼吸让人平静': ('吸气 4 秒、呼气 6 秒，做几分钟', 5, Fit.any),
  '循环叹息': ('鼻子吸一口再补一小口，用嘴慢慢呼出', 5, Fit.any),
  '身体扫描': ('睡前躺好，从脚趾慢慢感觉到头顶', 10, Fit.night),
  '慌的时候呼吸太快会更慌': ('慌的时候放慢呼吸，呼气再长一点', 5, Fit.any),
  '打开App前先呼吸一次': ('打开想刷的软件前，先做一次深呼吸', 5, Fit.any),
  '三分钟呼吸空间': ('停下来，做 3 分钟呼吸练习', 5, Fit.any),
  '无聊是一个信号': ('无聊时问一句：我真正想做的是什么', 5, Fit.any),
  '注意力恢复理论': ('累了去看看树和天空', 10, Fit.day),
  '安静休息帮助记忆': ('学完新东西，闭眼休息几分钟', 5, Fit.any),
  '刷手机不是休息': ('休息时放下手机，看看远处、喝口水', 5, Fit.any),
  '自然声音': ('听几分钟自然的声音', 5, Fit.any),
  '柔和的吸引让大脑休息': ('休息时看一会儿云和树', 5, Fit.day),
  '对自己友善一点': ('像安慰朋友那样，对自己说一句话', 5, Fit.any),
  '鼓励自己有用': ('开始之前，对自己说一句鼓励的话', 5, Fit.any),
  '心理灵活性': ('难受时问一句：带着它，我能做什么', 5, Fit.any),
  '学会和不确定相处': ('没有确定答案的那件事，先动手做一步', 5, Fit.any),
};

/// 知识库里一条「能做的」
class DoTip {
  final int id, min;
  final String title, ev, text;
  final List<String> roads, stages;
  final Fit fit;
  const DoTip(this.id, this.title, this.ev, this.text, this.roads, this.stages, {this.min = 5, this.fit = Fit.any});
}

/// tips = assets/tips.json，road = assets/road_tips.json。
/// 只留标了「能做」（do、both）而且可靠程度是强或中的；没压过短句的不用，原文太长，也可能有说教的字
List<DoTip> doTips(List tips, Map road) => [
      for (final o in (road['tips'] is List ? road['tips'] as List : const []).whereType<Map>())
        if (const ['do', 'both'].contains(o['k']) && o['i'] is int && (o['i'] as int) >= 0 && (o['i'] as int) < tips.length)
          if (tips[o['i'] as int] case final Map t when const ['强', '中'].contains(t['e']) && _short.containsKey(t['t']))
            DoTip(o['i'] as int, '${t['t']}', '${t['e']}', _short[t['t']]!.$1, [for (final x in o['r'] as List) '$x'], [for (final x in o['s'] as List) '$x'],
                min: _short[t['t']]!.$2, fit: _short[t['t']]!.$3)
    ];

class DoTips {
  static List<DoTip>? _all;

  /// 测试时直接给内容
  static void use(String tips, String road) => _all = doTips(jsonDecode(tips) as List, jsonDecode(road) as Map);

  static Future<List<DoTip>> all() async {
    if (_all != null) return _all!;
    try {
      use(await rootBundle.loadString('assets/tips.json'), await rootBundle.loadString('assets/road_tips.json'));
    } catch (_) {
      _all = [];
    }
    return _all!;
  }
}

/// rhythm 是 12 格（每两小时）× [累, 无聊, 躲事]
List<List<int>> rhythmOf(dynamic v) => List.generate(12, (i) {
      final row = v is List && i < v.length && v[i] is List ? v[i] as List : const [];
      return List.generate(3, (j) => j < row.length && row[j] is num ? (row[j] as num).toInt() : 0);
    });

/// 最常伸手的那一格和那时最多的原因；不到 5 次说明还不认识你，返回 null
({int slot, String road})? peakOf(List<List<int>> r) {
  final totals = [for (final x in r) x[0] + x[1] + x[2]];
  if (totals.fold(0, (a, b) => a + b) < 5) return null;
  var i = 0, j = 0;
  for (var k = 1; k < 12; k++) {
    if (totals[k] > totals[i]) i = k;
  }
  for (var k = 1; k < 3; k++) {
    if (r[i][k] > r[i][j]) j = k;
  }
  return (slot: i, road: adviceRoads[j]);
}

String peakText(int slot, String road) => '你最常在 ${slot * 2} 点到 ${slot * 2 + 2} 点伸手，多半因为${adviceNames[road]}。';

/// 一条路：走到第几阶段，这周自己走开、走新路、直接离开、还是进去各几次
typedef RoadWeek = ({int stage, int self, int fresh, int left, int old});

Map<String, RoadWeek> roadWeeks(Map roads) {
  int n(dynamic m, String k) => m is Map && m[k] is num ? (m[k] as num).toInt() : 0;
  return {
    for (final r in (roads['roads'] is List ? roads['roads'] as List : const []).whereType<Map>())
      '${r['id']}': (stage: n(r, 'stage'), self: n(r['week'], 'self'), fresh: n(r['week'], 'new'), left: n(r['week'], 'left'), old: n(r['week'], 'old'))
  };
}

/// 给过的一条：哪天、第几条、对着哪条路和哪一格
class Given {
  final String date, road;
  final int id, slot;
  const Given(this.date, this.id, this.road, this.slot);
  Map<String, dynamic> toJson() => {'date': date, 'id': id, 'road': road, 'slot': slot};
  factory Given.fromJson(Map m) => Given('${m['date'] ?? ''}', m['id'] is int ? m['id'] as int : -1, '${m['road'] ?? ''}', m['slot'] is int ? m['slot'] as int : 0);
}

class Advice {
  final DoTip tip;
  final String road;
  final int slot;
  const Advice(this.tip, this.road, this.slot);
  String get why => peakText(slot, road);

  /// 晚上六点以后（和半夜）那几格说「今晚」
  String get when => slot >= 9 || slot < 2 ? '今晚试试' : '今天试试';

  /// 放进今天时排在几点：那一格刚开始的时候；半夜那两格算睡前
  String get at => slot < 2 ? '23:30' : '${pad2(slot * 2)}:00';
}

/// 挑一条：对着最常伸手的那一格和原因，合这条路现在的阶段，最近给过的不再给。都给过了返回 null
Advice? pickAdvice(List<DoTip> all, {required List<List<int>> rhythm, required Map<String, RoadWeek> roads, required String date, Iterable<int> recent = const []}) {
  final p = peakOf(rhythm);
  if (p == null) return null;
  final w = roads[p.road];
  var stage = w == null ? 1 : w.stage.clamp(0, 3);
  // 走到后面的阶段了，这周却还是进去的多：回到「建立」那一档，从最小的做起
  if (w != null && stage > 1 && w.old > w.self + w.fresh + w.left) stage = 1;
  final now = p.slot >= 10 || p.slot < 2 ? Fit.night : (p.slot >= 3 && p.slot < 9 ? Fit.day : Fit.any);
  final fit = [for (final t in all) if (t.roads.contains(p.road) && (t.fit == Fit.any || t.fit == now) && !recent.contains(t.id)) t]..sort((a, b) => a.id - b.id);
  final here = [for (final t in fit) if (t.stages.contains(_stages[stage])) t], l = here.isEmpty ? fit : here;
  return l.isEmpty ? null : Advice(l[(daysBetween('2026-01-01', date) * 7 + p.slot) % l.length], p.road, p.slot);
}
