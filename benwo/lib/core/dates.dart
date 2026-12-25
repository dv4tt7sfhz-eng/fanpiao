// 日期小工具：全部用本地时间，日期统一写成 2026-12-15 这种格式。
String pad2(int n) => n.toString().padLeft(2, '0');

String ymd(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

final _ymd = RegExp(r'^\d{4}-\d{2}-\d{2}$');
bool isYmd(String s) => _ymd.hasMatch(s);

DateTime parseYmd(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String addDays(String s, int n) {
  final d = parseYmd(s);
  return ymd(DateTime(d.year, d.month, d.day + n));
}

String todayStr() => ymd(DateTime.now());

const _wd = ['一', '二', '三', '四', '五', '六', '日'];

/// 周一=0 … 周日=6
int weekIndex(String s) => parseYmd(s).weekday - 1;

String weekdayCn(String s) => '周${_wd[weekIndex(s)]}';

String mdCn(String s) {
  final d = parseYmd(s);
  return '${d.month}月${d.day}日';
}

String hmOf(DateTime n) => '${pad2(n.hour)}:${pad2(n.minute)}';

/// 放到马上：下一个整十分；快半夜了就 23:59，不绕到零点
String soonHm(DateTime n) {
  final a = addMin('${pad2(n.hour)}:${pad2(n.minute ~/ 10 * 10)}', 10);
  return a.compareTo(hmOf(n)) < 0 ? '23:59' : a;
}

String addMin(String hm, int m) {
  final p = hm.split(':').map(int.parse).toList();
  final t = p[0] * 60 + p[1] + m;
  return '${pad2((t ~/ 60) % 24)}:${pad2(t % 60)}';
}

int daysBetween(String a, String b) =>
    (parseYmd(b).difference(parseYmd(a)).inHours / 24).round();

String datesText(String start, int n) =>
    List.generate(n, (i) => '${addDays(start, i)}（${weekdayCn(addDays(start, i))}）').join('、');
