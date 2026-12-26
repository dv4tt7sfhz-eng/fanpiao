// 大五人格测试：用的是国际人格题库 IPIP 的 50 题版（Goldberg 1992，公开、免费使用），中文是我们自己翻译的。
// 大五人格是心理学里研究最多、最可靠的人格模型。五个方面没有好坏，只是不同；
// 「本我」帮你找到最不擅长的一面，用每天的小挑战慢慢练，2~3 个月后重测，看看变化。

class BfItem {
  final String text, trait;
  final bool plus; // true=越符合分越高；false=反着算
  const BfItem(this.text, this.trait, this.plus);
}

class BfTrait {
  final String key, name, short, high, low, grow, why;
  const BfTrait(this.key, this.name, this.short, this.high, this.low, this.grow, this.why);
}

const bfAnswers = ['很不符合', '有点不符合', '说不清', '有点符合', '很符合'];

const bfItems = <BfItem>[
  BfItem('我是聚会上活跃气氛的人。', 'E', true),
  BfItem('我不太关心别人。', 'A', false),
  BfItem('我总是提前做好准备。', 'C', true),
  BfItem('我很容易感到压力。', 'S', false),
  BfItem('我的词汇量很丰富。', 'O', true),
  BfItem('我话不多。', 'E', false),
  BfItem('我对别人感兴趣。', 'A', true),
  BfItem('我的东西经常乱放。', 'C', false),
  BfItem('大部分时间我都很放松。', 'S', true),
  BfItem('我很难理解抽象的概念。', 'O', false),
  BfItem('和别人在一起时，我感到自在。', 'E', true),
  BfItem('我会说伤人的话。', 'A', false),
  BfItem('我注意细节。', 'C', true),
  BfItem('我常常担心各种事。', 'S', false),
  BfItem('我的想象力很丰富。', 'O', true),
  BfItem('我喜欢待在不显眼的地方。', 'E', false),
  BfItem('我能体会别人的感受。', 'A', true),
  BfItem('我常把事情搞得一团糟。', 'C', false),
  BfItem('我很少感到心情低落。', 'S', true),
  BfItem('我对抽象的想法不感兴趣。', 'O', false),
  BfItem('我会主动和别人搭话。', 'E', true),
  BfItem('别人的烦恼，我不感兴趣。', 'A', false),
  BfItem('该做的事，我马上就去做。', 'C', true),
  BfItem('我很容易心烦意乱。', 'S', false),
  BfItem('我常有很好的点子。', 'O', true),
  BfItem('和别人在一起时，我没什么话可说。', 'E', false),
  BfItem('我心软。', 'A', true),
  BfItem('我常常忘了把东西放回原处。', 'C', false),
  BfItem('我很容易难过、不安。', 'S', false),
  BfItem('我的想象力不太好。', 'O', false),
  BfItem('聚会上，我会和很多不同的人聊天。', 'E', true),
  BfItem('我对别人其实没什么兴趣。', 'A', false),
  BfItem('我喜欢井井有条。', 'C', true),
  BfItem('我的心情经常变来变去。', 'S', false),
  BfItem('我理解东西很快。', 'O', true),
  BfItem('我不喜欢引起别人注意。', 'E', false),
  BfItem('我会抽出时间帮别人。', 'A', true),
  BfItem('我会逃避该尽的责任。', 'C', false),
  BfItem('我的情绪经常大起大落。', 'S', false),
  BfItem('说话写东西时，我会用一些比较难的词。', 'O', true),
  BfItem('成为大家注意的中心，我不介意。', 'E', true),
  BfItem('我能感受到别人的情绪。', 'A', true),
  BfItem('我按计划做事。', 'C', true),
  BfItem('我很容易烦躁。', 'S', false),
  BfItem('我会花时间琢磨事情。', 'O', true),
  BfItem('在陌生人面前，我很安静。', 'E', false),
  BfItem('我能让别人感到放松。', 'A', true),
  BfItem('做事时，我对自己要求很严格。', 'C', true),
  BfItem('我经常情绪低落。', 'S', false),
  BfItem('我脑子里有很多想法。', 'O', true),
];

const bfTraits = <String, BfTrait>{
  'O': BfTrait('O', '开放性', '好奇和尝新', '你好奇心强，喜欢新想法、新体验，想象力丰富。', '你更喜欢熟悉、实际的东西，做事踏实，不爱折腾。',
      '每天试一点新东西：新的歌、新的路、新的领域。', '大脑在接触新鲜事物时最活跃，经常尝新能让思考更灵活。'),
  'C': BfTrait('C', '尽责性', '计划和执行', '你做事有计划、守时、靠得住，能管住自己。', '你更随性、灵活，但容易拖延、丢三落四。',
      '每天练一个小小的「说到做到」：准时开始、东西归位、做完一件拖着的事。', '尽责性是和成绩、健康关系最大的人格特点，而且可以靠习惯慢慢练出来。'),
  'E': BfTrait('E', '外向性', '主动连接', '你喜欢和人在一起，说话主动，从社交中获得能量。', '你更喜欢安静和独处，在人多的地方容易累。',
      '每天一个小小的主动：打招呼、多聊一句、约人见面。', '和人面对面的连接，是保护大脑、对抗孤独和焦虑最有效的方法之一。'),
  'A': BfTrait('A', '宜人性', '体谅和合作', '你待人友善、愿意帮忙，容易和人合作。', '你更直接、坚持自己的看法，有时会让人觉得不好接近。',
      '每天练一点体谅：认真听、具体地夸、帮一个小忙。', '会体谅人的人，关系更稳，合作更顺，自己也更快乐。'),
  'S': BfTrait('S', '情绪稳定性', '情绪稳定', '你大部分时候很平静，压力来了也能稳住。', '你感受很敏锐，但也容易紧张、担心、心情起伏。',
      '每天练一个稳住情绪的小方法：慢呼吸、写下烦恼、散步、早点睡。', '情绪稳定不是不难过，而是难过之后能更快回来，这完全可以练。'),
};

const bfOrder = ['O', 'C', 'E', 'A', 'S'];

/// answers：50 个答案，每个是 1~5；返回每个方面 0~100 的分数
Map<String, int> bfScore(List<int> answers) {
  final sum = <String, int>{for (final k in bfOrder) k: 0};
  for (var i = 0; i < bfItems.length && i < answers.length; i++) {
    final a = answers[i].clamp(1, 5);
    final it = bfItems[i];
    sum[it.trait] = sum[it.trait]! + (it.plus ? a : 6 - a);
  }
  return sum.map((k, v) => MapEntry(k, ((v - 10) * 100 / 40).round().clamp(0, 100)));
}

/// 每一面大家大概都得多少分。本来就不一样高：体谅别人的分普遍高，情绪稳的分普遍低，直接比分数会冤枉人。
/// 从 IPIP 大五量表 633 个中国人的数据换算；题目是我们自己翻译的，以后有了自己的数据再换
const bfMean = {'O': 63, 'C': 60, 'E': 51, 'A': 66, 'S': 44};

/// 最不擅长的一面：和大家的平均比，低得最多的那个
String bfWeakest(Map<String, int> s) {
  var best = 'C';
  var low = 101;
  for (final k in bfOrder) {
    if (s[k] == null) continue;
    final v = s[k]! - bfMean[k]!;
    if (v < low) {
      low = v;
      best = k;
    }
  }
  return best;
}

/// 和一般人比着说：差不到 15 分就说差不多，不硬往哪一头说
String bfSay(BfTrait t, int v) {
  final m = bfMean[t.key]!;
  if (v - m >= 15) return '比一般人高（一般人 $m）：${t.high}';
  if (m - v >= 15) return '比一般人低（一般人 $m）：${t.low}';
  return '和一般人差不多（一般人 $m），两边都有一点。';
}
