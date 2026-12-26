// 一天里哪些时间是空的：从作息里那句「固定要做的事」认出上课、上班的时间，把计划放到空的地方。只在这台设备上认。
import 'dates.dart';
import 'models.dart';
import 'when.dart';

/// 固定要做的一段。from、to 是一天里的第几分钟，跨过半夜时 to 比 1440 大
class Busy {
  final Set<int> days; // 周一 = 1 … 周日 = 7
  final int from, to;
  const Busy(this.days, this.from, this.to);
}

const _cn = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '日': 7, '天': 7, '1': 1, '2': 2, '3': 3, '4': 4, '5': 5, '6': 6, '7': 7};
const _w = '(?:周|星期|礼拜)';
// 「周二1-2节」后面的数字是第几节课，不是周几：汉字和数字不混着认
String _run(String d) => '$_w$d(?:\\s*(?:[-–—~～到至]\\s*$_w?|[、，,和跟/&]?\\s*$_w?)$d)*';
final _dayWord = RegExp('每天|天天|平时|工作日|双休日|周末|${_run('[一二三四五六日天]')}|${_run(r'[1-7](?!\d*\s*[:：点节])')}');

Set<int> _daysOf(String w) {
  if (w == '每天' || w == '天天') return {1, 2, 3, 4, 5, 6, 7};
  if (w == '平时' || w == '工作日') return {1, 2, 3, 4, 5};
  if (w == '周末' || w == '双休日') return {6, 7};
  final out = <int>{};
  var last = 0, span = false;
  for (final c in w.replaceAll(RegExp('周|星期|礼拜'), '').split('')) {
    if ('-–—~～到至'.contains(c)) {
      span = true;
    } else if (_cn[c] case final int n) {
      if (span && last > 0) {
        for (var i = last; i != n; i = i % 7 + 1) {
          out.add(i);
        }
      }
      out.add(n);
      last = n;
      span = false;
    }
  }
  return out;
}

/// 「周一到周五 8:00-12:00、14:00-17:30 上课；周三晚上 7 点到 9 点社团」→ 三段。
/// 前面没说哪天就算每天；说过一次，后面的都跟着它，直到换一个说法或者换了一句
List<Busy> readBusy(String text, {String wake = '07:00'}) {
  final out = <Busy>[];
  for (final part in text.split(RegExp(r'[；;。\n]'))) {
    final days = _dayWord.allMatches(part).toList();
    for (final r in readRanges(part, wake: wake)) {
      final m = days.where((x) => x.start <= r.start).lastOrNull;
      out.add(Busy(m == null ? {1, 2, 3, 4, 5, 6, 7} : _daysOf(m[0]!), r.from, r.to));
    }
  }
  return out;
}

String _hm(int m) => '${pad2(m ~/ 60 % 24)}:${pad2(m % 60)}';
int minsOf(String hm) => int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));
final _isHm = RegExp(r'^\d{2}:\d{2}$');

String _dayText(Set<int> d) {
  const n = ['', '一', '二', '三', '四', '五', '六', '日'];
  if (d.length == 7) return '每天';
  final l = d.toList()..sort();
  if (l.length > 2 && l.last - l.first == l.length - 1) return '周${n[l.first]}到周${n[l.last]}';
  return '周${l.map((x) => n[x]).join('、')}';
}

/// 念给人看：认出来的是哪几段，好让他看看对不对
String busyText(List<Busy> all) {
  final by = <String, List<String>>{};
  for (final b in all) {
    (by[_dayText(b.days)] ??= []).add('${_hm(b.from)}–${_hm(b.to)}');
  }
  return by.entries.map((e) => '${e.key} ${e.value.join('、')}').join('；');
}

/// 一天里空着的时间
class FreeDay {
  /// 占着的，从早到晚：[从, 到)
  final List<(int, int)> _taken = [];
  final int open, close;
  FreeDay._(this.open, this.close);

  /// [date] 那天。起床后半小时开始，睡前半小时收工；早饭不管，午饭、晚饭各留半小时（作息里写了吃饭的就听他的）
  factory FreeDay.of(Profile? p, String date, {DateTime? now, bool fixed = true}) =>
      FreeDay._days(p, {parseYmd(date).weekday}, now: now != null && ymd(now) == date ? now : null, fixed: fixed);

  /// 一星期每天都空着的
  factory FreeDay.every(Profile? p) => FreeDay._days(p, const {1, 2, 3, 4, 5, 6, 7});

  factory FreeDay._days(Profile? p, Set<int> days, {DateTime? now, bool fixed = true}) {
    p ??= Profile();
    final wake = _isHm.hasMatch(p.wake) ? minsOf(p.wake) : 420, bed = _isHm.hasMatch(p.sleep) ? minsOf(p.sleep) : 1410;
    var from = wake + 30;
    // 过了半夜才睡：排到 23:50 为止，计划不跨天
    final to = bed <= wake ? 1430 : (bed - 30).clamp(from, 1430);
    if (now != null) from = from > now.hour * 60 + now.minute + 5 ? from : (now.hour * 60 + now.minute) ~/ 10 * 10 + 10;
    final f = FreeDay._(from, to);
    if (!fixed) return f;
    for (final b in readBusy(p.busy, wake: _isHm.hasMatch(p.wake) ? p.wake : '07:00')) {
      if (b.days.any(days.contains)) f.take(b.from, b.to.clamp(0, 1440));
      // 昨天开始、过了半夜的那一截
      if (b.to > 1440 && b.days.any((d) => days.contains(d % 7 + 1))) f.take(0, b.to - 1440);
    }
    // 写了几点吃饭就听他的；只提到饭、没写时间的（「在餐厅打工」「饭后散步」），照样留着
    final own = !RegExp('饭|餐').hasMatch(p.busy) ? const <Busy>[] : readBusy(p.busy, wake: _isHm.hasMatch(p.wake) ? p.wake : '07:00').where((b) => b.to - b.from <= 120).toList();
    if (!own.any((b) => b.from < 840 && b.to > 660)) f.take(720, 750);
    if (!own.any((b) => b.from < 1200 && b.to > 1020)) f.take(1080, 1110);
    return f;
  }

  void take(int from, int to) {
    if (to > from) _taken.add((from, to));
  }

  bool fits(int at, int min) => at >= open && at + min <= close && !_taken.any((x) => at < x.$2 && at + min > x.$1);

  /// 空着的一段一段
  List<(int, int)> get gaps {
    final l = [..._taken]..sort((a, b) => a.$1.compareTo(b.$1)), out = <(int, int)>[];
    var at = open;
    for (final (a, b) in l) {
      if (a > at) out.add((at, a < close ? a : close));
      if (b > at) at = b;
      if (at >= close) break;
    }
    if (at < close) out.add((at, close));
    return [for (final x in out) if (x.$2 > x.$1) x];
  }

  /// 离 [want] 最近、放得下 [min] 分钟的开始时间；放不下返回 null。一样近就挑晚一点的
  int? near(int want, int min) {
    int? best;
    for (final (a, b) in gaps) {
      if (b - a < min) continue;
      // 放得下的话，前后都留 5 分钟喘口气；开始的时间取整五分钟，好记
      final lo = a == open || b - a < min + 5 ? a : a + 5, up = (lo + 4) ~/ 5 * 5, first = up + min <= b ? up : lo;
      final last = b == close || b - min - 5 < first ? b - min : b - min - 5, y = want.clamp(first, last), x = y ~/ 5 * 5 < first ? y : y ~/ 5 * 5;
      if (best == null || (x - want).abs() <= (best - want).abs()) best = x;
    }
    return best;
  }
}

/// 这几天每天空着的时间，念给排计划的 AI：「2026-12-28 07:30–12:00、12:30–18:00」
String freeText(Profile? p, Iterable<String> dates, {DateTime? now}) => [
      for (final d in dates)
        '$d ${[for (final (a, b) in FreeDay.of(p, d, now: now).gaps) if (b - a >= 10) '${_hm(a)}–${_hm(b)}'].join('、')}'
    ].join('；');

/// 把这一天里计划排的、还没做的事挪到空着的时间：本来就空着的不动，撞上了就挪到最近的空档，先后次序不变。
/// 自己加的、每天固定的是他自己定的点，不动，也不和它们撞。
/// 整块放不下就缩短（最少 10 分钟）；一点空都没有的，不定时间。只改 src 是 plan 的。
/// fixed = false：他刚说了今天有变化，平常上课的时间不算数，只避开现在以前、睡觉和已经定好的
void fitDay(Profile? p, DayPlan d, {DateTime? now, bool fixed = true}) {
  final f = FreeDay.of(p, d.date, now: now, fixed: fixed);
  bool mine(TaskItem k) => k.src == 'plan' && !k.done && !k.skip;
  for (final k in d.tasks) {
    if (!mine(k) && !k.skip && k.at.isNotEmpty) f.take(minsOf(k.at), minsOf(k.at) + k.min);
  }
  final l = d.tasks.where(mine).toList()..sort((a, b) => (a.at.isEmpty ? '99' : a.at).compareTo(b.at.isEmpty ? '99' : b.at));
  var floor = 0;
  for (final k in l) {
    if (k.at.isEmpty) continue;
    final want = minsOf(k.at) < floor ? floor : minsOf(k.at);
    int? at = f.fits(want, k.min) ? want : f.near(want, k.min);
    // 挪到前一件的前面去了：只在后面找
    if (at != null && at < floor) {
      f.take(0, floor);
      at = f.near(want, k.min);
    }
    if (at == null) {
      final room = f.gaps.map((x) => x.$2 - x.$1).fold(0, (a, b) => a > b ? a : b) ~/ 5 * 5;
      if (room >= 10 && room < k.min) at = f.near(want, k.min = room);
    }
    if (at == null) {
      k.time = '--:--';
      continue;
    }
    k.time = _hm(at);
    f.take(at, at + k.min);
    floor = at + k.min;
  }
  d.tasks.sort((a, b) => (a.at.isEmpty ? '99' : a.at).compareTo(b.at.isEmpty ? '99' : b.at));
}

/// 新加一件事，他没说几点：挑一个空着的、离 [want] 最近的。day 是 今天／明天／后天 里的第几个，-1 是每天
String freeAt(Profile? p, String want, int min, {String? date, Iterable<TaskItem> have = const [], DateTime? now}) {
  final f = date == null ? FreeDay.every(p) : FreeDay.of(p, date, now: now);
  for (final k in have) {
    if (!k.done && !k.skip && k.at.isNotEmpty) f.take(minsOf(k.at), minsOf(k.at) + k.min);
  }
  final w = minsOf(want), at = f.fits(w, min) ? w : f.near(w, min);
  return at == null ? want : _hm(at);
}
