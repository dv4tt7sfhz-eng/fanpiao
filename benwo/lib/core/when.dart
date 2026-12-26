// 从一句话里认出几点：复盘的「明天第一件事」用。只在这台设备上认，不问 AI。
import 'dates.dart';

const _late = {'下午', '傍晚', '晚上', '夜里', '晚'};

/// 后面跟着这些字的是数量，不是分钟：「8 点 30 个单词」
const _unit = r'(?!\d|\s*(?:个|分钟|页|遍|道|篇|题|张|章|次|组|公里|米|字|词|句))';
final _clock = RegExp(r'(明天|今天|[明今](?=早|晚))?\s*(凌晨|早上|早晨|清晨|上午|早|中午|下午|傍晚|晚上|夜里|晚)?\s*'
    r'(?:(\d{1,2}|二?十[一二三四五六七八九]?|[一二两三四五六七八九])\s*点(?!心|子|东西|建议|意见|感想|想法|收获|体会|评|赞)钟?'
    r'\s*(?:(半)(?!小时|个)|(一刻|三刻)|(\d{1,2}|零[一二三四五六七八九]|[二三四五]?十[一二三四五六七八九]?)'
    '$_unit'
    r'分?)?|(\d{1,2})[:：]([0-5]\d)(?!\d))');

int _num(String s) {
  final n = int.tryParse(s);
  if (n != null) return n;
  int one(String c) => c == '两' ? 2 : '零一二三四五六七八九'.indexOf(c);
  final i = s.indexOf('十');
  if (i < 0) return one(s[s.length - 1]);
  return (i == 0 ? 1 : one(s[0])) * 10 + (s.length == i + 1 ? 0 : one(s[i + 1]));
}

int _mins(String hm) => int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));

/// 这一处写的是几点；不像钟点返回 null。sure：前面已经认出「8 点到」，不用再猜
String? _read(RegExpMatch m, String text, String wake, {bool sure = false}) {
  final part = m[2] ?? '', colon = m[7] != null, raw = m[3] ?? m[7]!;
  if (!sure && !colon && part.isEmpty && m[1] == null) {
    // 「学一点」「写 3 点感想」里的点不是钟点
    final before = text.substring(0, m.start).trimRight(), apart = before.length < m.start || m[0]!.startsWith(' ');
    if (raw == '一' || RegExp(r'[写做列记说想读看有改提第.\d]$').hasMatch(before)) return null;
    if (int.tryParse(raw) == null && before.isNotEmpty && !apart && !RegExp(r'[，,。；;、：:在到约]$').hasMatch(before)) return null;
  }
  var h = _num(raw);
  final min = colon
      ? int.parse(m[8]!)
      : m[4] != null
          ? 30
          : m[5] != null
              ? (m[5] == '一刻' ? 15 : 45)
              : (m[6] == null ? 0 : _num(m[6]!));
  if (h > 24 || min > 59) return null;
  if (_late.contains(part)) {
    if (h == 12 && part != '下午') return '23:59';
    if (h < 12 && (h >= 5 || part == '下午' || part == '傍晚')) h += 12;
  } else if (part == '中午') {
    if (h < 3) h += 12;
  } else if (part == '凌晨') {
    if (h == 12) h = 0;
  } else if (!sure && part.isEmpty && h > 0 && h < 6 && !raw.startsWith('0') && '${pad2(h)}:${pad2(min)}'.compareTo(wake) < 0) {
    h += 12; // 「3 点写作业」说的是下午，凌晨那会儿还没起床
  }
  return h == 24 ? '23:59' : '${pad2(h)}:${pad2(min)}';
}

/// 「晚上九点半背单词」→ 21:30、背单词、20 分钟；「8 点到 9 点」就按那么长。没写几点时 at 是空的
({String at, String title, int min}) readWhen(String text, {String wake = '07:00'}) {
  final t = text.replaceAll(RegExp(r'\s+'), ' ').trim(), all = _clock.allMatches(t).toList(), edge = RegExp(r'^[\s，,。、：:；;]+|[\s，,。、：:；;]+$');
  for (var i = 0; i < all.length; i++) {
    final at = _read(all[i], t, wake);
    if (at == null) continue;
    var end = all[i].end, min = 20;
    if (i + 1 < all.length && RegExp(r'^\s*[-–—~～到至]+\s*$').hasMatch(t.substring(end, all[i + 1].start))) {
      final to = _read(all[i + 1], t, wake, sure: true);
      var len = to == null ? 0 : _mins(to) - _mins(at);
      if (len < 0) len += 720; // 「晚上 8 点到 9 点」，后面那个省了「晚上」
      if (len >= 5 && len <= 240) min = len;
      end = all[i + 1].end;
    }
    final a = t.substring(0, all[i].start).replaceAll(edge, '').replaceFirst(RegExp(r'^(明天|明早|明晚)$'), ''), b = t.substring(end).replaceAll(edge, '');
    // 钟点夹在句子中间（「去上 8 点的课」）就整句留着，抠掉会读不通
    return (at: at, title: a.isNotEmpty && b.isNotEmpty || '$a$b'.isEmpty || b.startsWith('的') ? t : '$a$b', min: min);
  }
  return (at: '', title: t, min: 20);
}

/// 一句话里写的每一段时间：「8:00-12:00、14:00-17:30」→ 两段。from、to 是一天里的第几分钟（跨过半夜时 to 比 1440 大），
/// start、end 是在字里的位置。只写了一个钟点的不算一段
List<({int from, int to, int start, int end})> readRanges(String text, {String wake = '07:00'}) {
  final all = _clock.allMatches(text).toList(), out = <({int from, int to, int start, int end})>[];
  for (var i = 0; i + 1 < all.length; i++) {
    if (!RegExp(r'^\s*[-–—~～到至]+\s*$').hasMatch(text.substring(all[i].end, all[i + 1].start))) continue;
    final a = _read(all[i], text, wake, sure: true), b = _read(all[i + 1], text, wake, sure: true);
    if (a == null || b == null) continue;
    var from = _mins(a), to = _mins(b);
    // 「14 点到 5 点半」「晚上 8 点到 9 点」：后面那个省了「下午」；还对不上就是过了半夜
    if (to <= from && to + 720 > from && all[i + 1][2] == null && from >= 720 && to + 720 <= 1440) to += 720;
    if (to <= from) to += 1440;
    // 「2 点到 4 点」这么说的是下午
    if (all[i][2] == null && all[i][7] == null && !(all[i][3] ?? '').startsWith('0') && from < 360 && a.compareTo(wake) < 0 && to - from < 720) {
      from += 720;
      to += 720;
    }
    // 「下午 2:00-3:40、4:00-5:40」「8:00-11:40 2:00-5:30」：后一段比前一段还早，是省了「下午」「晚上」。中间换了一天、换了一句就不算
    final last = out.lastOrNull;
    if (last != null && all[i][2] == null && !(all[i][3] ?? all[i][7] ?? '').startsWith('0') && from < 720 && from < last.to && from + 720 >= last.to && to + 720 <= 1440 &&
        !RegExp('[周；;。\\n]|星期|礼拜|每天|平时|工作日').hasMatch(text.substring(last.end, all[i].start))) {
      from += 720;
      to += 720;
    }
    out.add((from: from, to: to, start: all[i].start, end: all[i + 1].end));
    i++;
  }
  return out;
}
