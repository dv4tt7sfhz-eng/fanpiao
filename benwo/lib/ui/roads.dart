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
      builder: (_) => AppsPickerPage(title: Guard.win ? '打开哪个软件' : '打开哪个 App', selected: [if (current.isNotEmpty) current], hint: '选一个。选了几个时，用最后选的那个。')));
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

/// 一条路的卡片：里面就是那个地方，正在动
class RoadCard extends StatelessWidget {
  final String id, stage, todo;
  final List<String> last;
  final String note;
  final bool live;
  final VoidCallback onStart;
  final VoidCallback? onTap;
  const RoadCard({super.key, required this.id, this.stage = '', required this.todo, this.last = const [], this.note = '', this.live = true, required this.onStart, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    const shape = RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(30)));
    return Press(
      onTap: onTap,
      scale: 0.985,
      child: DecoratedBox(
        decoration: const ShapeDecoration(shape: shape, shadows: [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 14))]),
        position: DecorationPosition.background,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: const ShapeDecoration(shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(30)), side: BorderSide(color: Color(0x33FFFFFF), width: 0.8))),
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: shape),
            child: Stack(fit: StackFit.expand, children: [
              Hero(tag: 'road-$id', child: SceneView(id, fit: SceneFit.card, play: live, focus: const {'tired': Offset(0.5, 0.34), 'bored': Offset(0.56, 0.50), 'avoid': Offset(0.5, 0.42)}[id])),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(roadNames[id] ?? '', style: Tx.title2.copyWith(color: t.ink, fontSize: 26, shadows: kOnScene)),
                    const Spacer(),
                    if (stage.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                        decoration: const ShapeDecoration(shape: StadiumBorder(), color: Color(0x66101215)),
                        child: Text(stage, style: Tx.caption.copyWith(color: t.ink)),
                      ),
                  ]),
                  const Spacer(),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        if (note.isNotEmpty)
                          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.footnote.copyWith(color: t.ink.withValues(alpha: 0.82), shadows: kOnScene)))
                        else if (last.isNotEmpty)
                          Padding(padding: const EdgeInsets.only(bottom: 9), child: ResultDots(last)),
                        Text(todo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.headline.copyWith(color: t.ink, shadows: kOnScene)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    PrimaryButton('开始', expand: false, height: 44, onPressed: onStart),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 最近的结果，最多 10 个：实心亮 = 自己走的，实心暗 = 走了新路或离开，空心圈 = 走了旧路
class ResultDots extends StatelessWidget {
  final List<String> last;
  const ResultDots(this.last, {super.key});

  @override
  Widget build(BuildContext context) {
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
              color: r == 'self' ? Colors.white : (r == 'old' ? null : const Color(0x73FFFFFF)),
              border: r == 'old' ? Border.all(color: const Color(0x8CFFFFFF), width: 1.3) : null,
            ),
          ),
      ]),
    );
  }
}
