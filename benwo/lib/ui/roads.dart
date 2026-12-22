// 「三条路」几个页面共用的东西：常量、顶上的大图、记录小圆点、挑学习 App。
import 'package:material_ui/material_ui.dart';

import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';

const roadIds = ['tired', 'bored', 'avoid'];
const roadNames = {'tired': '累', 'bored': '无聊', 'avoid': '躲事'};
const roadNeeds = {'tired': '你要的是休息。', 'bored': '你要的是投入。', 'avoid': '你要的是好受一点。'};
const stageNames = ['观察', '建立', '巩固', '守住'];

/// 原生部分还没给数据时（iPhone、头一次打开）用的三条路，和安卓端 Roads.kt 里的一致
const fallbackHabits = {
  'tired': [
    {'k': 'rain', 'name': '听雨声', 'tiny': '听 1 分钟雨声', 'kind': 'sound'},
    {'k': 'eyes', 'name': '闭眼休息', 'tiny': '闭眼 1 分钟', 'kind': 'timer'},
    {'k': 'stretch', 'name': '拉伸', 'tiny': '拉伸 1 分钟', 'kind': 'timer'},
  ],
  'bored': [
    {'k': 'read', 'name': '读书', 'tiny': '读 1 页', 'kind': 'read'},
    {'k': 'photo', 'name': '出去拍照片', 'tiny': '去拍 1 张照片', 'kind': 'camera'},
    {'k': 'app', 'name': '打开学习 App', 'tiny': '学 2 分钟', 'kind': 'app'},
  ],
  'avoid': [
    {'k': 'start', 'name': '只写开头', 'tiny': '只写 2 分钟', 'kind': 'timer'},
    {'k': 'step', 'name': '写下第一步', 'tiny': '写下第一步', 'kind': 'step'},
    {'k': 'desk', 'name': '收拾桌面', 'tiny': '收拾桌面 2 分钟', 'kind': 'timer'},
  ],
};

int asInt(dynamic v, [int d = 0]) => v is int ? v : (v is num ? v.toInt() : d);
Map asMap(dynamic v) => v is Map ? v : const {};
List<Map> asMaps(dynamic v) => v is List ? v.whereType<Map>().toList() : const [];

Map? roadOf(Map data, String id) => asMaps(data['roads']).where((r) => r['id'] == id).firstOrNull;

List<Map> habitsOf(Map data, String road) {
  final a = asMaps(asMap(data['habits'])[road]);
  return a.isEmpty ? fallbackHabits[road]!.cast<Map>() : a;
}

/// 打开一个选 App 的页面，只要一个：取最后选的那个。没选返回 null
Future<AppInfo?> pickStudyApp(BuildContext context, String current) async {
  final picked = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
      builder: (_) => AppsPickerPage(title: '打开哪个 App', selected: [if (current.isNotEmpty) current], hint: '选一个。选了几个时，用最后选的那个。')));
  if (picked == null || picked.isEmpty) return null;
  final pkg = picked.last;
  final apps = await Guard.listApps();
  return apps.where((a) => a.pkg == pkg).firstOrNull ?? AppInfo(pkg, pkg, 'other');
}

Future<String> appLabel(String pkg) async {
  if (pkg.isEmpty) return '';
  final apps = await Guard.listApps();
  return apps.where((a) => a.pkg == pkg).firstOrNull?.label ?? pkg;
}

/// 页面顶上的大图，往下渐渐融进底色。图没有时是一块石墨色渐变
class RoadPicture extends StatelessWidget {
  final String name; // tired / bored / avoid
  final double height;
  final Widget child;
  const RoadPicture({super.key, required this.name, required this.height, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(alignment: Alignment.bottomLeft, children: [
        Positioned.fill(
          child: Image.asset(
            'assets/road/$name.webp',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B2F35), Color(0xFF15171A)]))),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.4, 0.75, 1],
                colors: [t.canvas.withValues(alpha: 0.15), t.canvas.withValues(alpha: 0.2), t.canvas.withValues(alpha: 0.8), t.canvas],
              ),
            ),
          ),
        ),
        SizedBox(width: double.infinity, child: Padding(padding: const EdgeInsets.fromLTRB(R.page + 4, 90, R.page + 4, 4), child: child)),
      ]),
    );
  }
}

/// 最近的结果，最多 10 个：实心亮 = 自己走的，实心暗 = 走了新路或离开，空心圈 = 走了旧路
class ResultDots extends StatelessWidget {
  final List<String> last;
  const ResultDots(this.last, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final list = last.length > 10 ? last.sublist(last.length - 10) : last;
    final self = list.where((x) => x == 'self').length, old = list.where((x) => x == 'old').length;
    return Semantics(
      label: '最近 ${list.length} 次：自己走 $self 次，走旧路 $old 次',
      child: Wrap(spacing: 5, runSpacing: 5, children: [
        for (final r in list)
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: r == 'self' ? kAccent : (r == 'old' ? null : t.ink3),
              border: r == 'old' ? Border.all(color: t.ink3, width: 1.4) : null,
            ),
          ),
      ]),
    );
  }
}
