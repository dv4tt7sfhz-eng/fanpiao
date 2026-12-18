// 锁机：专注（番茄钟式，一次只做一件事）、见面模式（和人在一起时放下手机）、定时锁机（比如睡觉、上课）。
// 安卓：开始后，除了允许的 App 和电话、短信、闹钟，别的都打不开（由无障碍服务拦截）。
// iPhone：开始后锁住你在「守护」里选的 App，结束后打开「本我」解锁。
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'apps_picker.dart';
import 'common.dart';
import 'library.dart';

/// 开始一次专注（可以带上今天的某个任务）
class FocusPage extends StatefulWidget {
  final AppStore store;
  final TaskItem? task;
  const FocusPage({super.key, required this.store, this.task});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  late final title = TextEditingController(text: widget.task?.title ?? '');
  late int minutes = _defaultMinutes();
  List<String> allow = [];
  String allowText = '只有电话、短信、闹钟';
  bool strict = false;

  /// 番茄钟循环：0 = 不循环，否则一共几轮（每轮专注 25 分钟、休息 5 分钟）
  int rounds = 0;

  int _defaultMinutes() {
    final m = widget.task?.min ?? 25;
    const opts = [15, 25, 45, 60, 90];
    return opts.reduce((a, b) => (a - m).abs() <= (b - m).abs() ? a : b);
  }

  Future<void> _pick() async {
    final r = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
        builder: (_) => AppsPickerPage(title: '专注时还能用的 App', selected: allow, hint: '只选学习真正要用的，比如词典、网课 App。电话、短信、闹钟不用选，一直都能用。')));
    if (r == null) return;
    allow = r;
    allowText = await appNames(r);
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    final s = widget.store;
    if (Guard.android) {
      final st = await Guard.status();
      if (st['accessibility'] != true && mounted) {
        final go = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
                  title: const Text('守护还没打开'),
                  content: const Text('没打开无障碍服务「本我守护」，专注时别的 App 不会被锁住。要先去打开吗？'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('先这样开始')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('去打开')),
                  ],
                ));
        if (go == true) {
          await Guard.open('accessibility');
          return;
        }
      }
    }
    var who = '';
    if (Guard.ios) {
      final st = await Guard.status();
      if (st['shielded'] != true) {
        await Guard.setShield(true);
        who = 'autoShield'; // 结束时自动解锁
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final total = rounds > 1 ? rounds * 25 + (rounds - 1) * 5 : minutes;
    s.session = LockSession(
        kind: 'focus',
        title: title.text.trim(),
        taskId: widget.task?.id ?? '',
        who: who,
        start: now,
        end: now + total * 60000,
        allow: allow,
        strict: strict,
        work: rounds > 1 ? 25 : 0,
        rest: rounds > 1 ? 5 : 0,
        rounds: rounds > 1 ? rounds : 0);
    await s.save();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SessionPage(store: s)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.store.session != null) return SessionPage(store: widget.store);
    final c = Bw.of(context);
    final total = rounds > 1 ? rounds * 25 + (rounds - 1) * 5 : minutes;
    return Tinted(color: Ac.pink, child: Scaffold(
      appBar: AppBar(title: const Text('专注')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        // 2.9.3：圆环里是会动的写实烛台（和其它页的 3D 主视觉统一），时长写在圆环下面
        Center(
          child: FocusRing(
            progress: 0,
            size: 230,
            center: ClipOval(
              child: Image.asset(scifi('focus'), width: 176, height: 176, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('$total', style: Tx.number(48, color: c.ink)),
          const SizedBox(width: 6),
          Text(rounds > 1 ? '分钟 · $rounds 轮' : '分钟', style: Tx.footnote.copyWith(color: c.ink2)),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('一次只做一件事。大脑在任务之间切换时，每切一次都要花时间重新进入状态；关掉干扰，专注一段时间，效率最高。',
              textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: c.ink2)),
        ),
        const SectionLabel('这次要做什么', top: 22),
        TextField(controller: title, decoration: const InputDecoration(hintText: '比如：背 30 个单词')),
        const SectionLabel('专注多久'),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [15, 25, 45, 60, 90]
                    .map((m) => ChoiceChip(
                        label: Text('$m 分钟'),
                        selected: rounds == 0 && minutes == m,
                        onSelected: (_) => setState(() {
                              minutes = m;
                              rounds = 0;
                            })))
                    .toList()),
            const SizedBox(height: 8),
            Text('刚开始练，25 分钟最合适；做完休息 5 分钟。', style: Tx.footnote.copyWith(color: c.ink2)),
            const SizedBox(height: 14),
            Text('或者：番茄钟循环（专注 25 分钟 + 休息 5 分钟）', style: Tx.headline.copyWith(color: c.ink)),
            const SizedBox(height: 8),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [2, 3, 4]
                    .map((n) => ChoiceChip(
                        label: Text('$n 轮（${n * 25 + (n - 1) * 5} 分钟）'), selected: rounds == n, onSelected: (v) => setState(() => rounds = v ? n : 0)))
                    .toList()),
            const SizedBox(height: 8),
            Text('休息的 5 分钟里不锁手机，到点会提醒你回来。大脑专注一段时间后，短暂休息能恢复注意力。', style: Tx.footnote.copyWith(color: c.ink2)),
          ]),
        ),
        if (Guard.android) ...[
          const SectionLabel('专注时还能用的 App'),
          GroupList(children: [
            GroupRow(
              leading: const Icon3D('icon_apps', fallback: Icons.apps_rounded, size: 36),
              title: allowText,
              onTap: _pick,
            ),
          ]),
        ],
        if (Guard.ios)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('iPhone 上会锁住你在「守护」里选的 App，结束后打开「本我」就会解锁。', style: Tx.footnote.copyWith(color: c.ink2)),
          ),
        const SizedBox(height: R.gap),
        Glass(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            title: const Text('严格模式'),
            subtitle: const Text('中途不能随便结束，设置里也关不掉守护。真有急事，要等 60 秒并输入确认的话。'),
            value: strict,
            onChanged: (v) => setState(() => strict = v),
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(rounds > 1 ? '开始专注（番茄钟 $rounds 轮）' : '开始专注 $minutes 分钟', icon: Icons.play_arrow_rounded, onPressed: _start),
      ]),
    ));
  }
}

/// 见面模式：和人在一起时，把手机放一边
class MeetPage extends StatefulWidget {
  final AppStore store;
  final String who;
  const MeetPage({super.key, required this.store, this.who = ''});
  @override
  State<MeetPage> createState() => _MeetPageState();
}

class _MeetPageState extends State<MeetPage> {
  late final who = TextEditingController(text: widget.who);
  int minutes = 60;
  List<String> allow = [];
  String allowText = '';

  @override
  void initState() {
    super.initState();
    if (Guard.android) {
      Guard.listApps().then((apps) async {
        allow = apps.where((a) => meetFriendly.contains(a.pkg)).map((a) => a.pkg).toList();
        allowText = await appNames(allow);
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _pick() async {
    final r = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
        builder: (_) => AppsPickerPage(title: '见面时还能用的 App', selected: allow, hint: '一般只要付款、地图、相机就够了。')));
    if (r == null) return;
    allow = r;
    allowText = await appNames(r);
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    final s = widget.store;
    var mark = '';
    if (Guard.ios) {
      final st = await Guard.status();
      if (st['shielded'] != true) {
        await Guard.setShield(true);
        mark = 'autoShield';
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    s.session = LockSession(kind: 'meet', title: who.text.trim(), who: mark, start: now, end: now + minutes * 60000, allow: allow);
    await s.save();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SessionPage(store: s)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.store.session != null) return SessionPage(store: widget.store);
    final s = widget.store;
    final week = s.weekStats();
    final c = Bw.of(context);
    return Tinted(color: Ac.green, child: Scaffold(
      appBar: AppBar(title: const Text('见面模式')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        const Center(child: Hero3D('meet_bubbles', size: 200, fallback: GlassToken(icon: Icons.forum_rounded, size: 110))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text('和朋友、家人见面时打开它：手机会先锁住，只留下付款、地图、相机。面对面能看到表情、听到语气，这是文字和视频给不了的；常和人见面，也是保护大脑、对抗孤独和焦虑最有效的方法之一。',
              textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: c.ink2)),
        ),
        const SizedBox(height: 10),
        Center(child: Pill('这周见面 ${week['meetCount']} 次 · 一共 ${week['meetMin']} 分钟', icon: Icons.favorite_rounded, color: Ac.pink, filled: true)),
        const SectionLabel('和谁见面'),
        TextField(controller: who, decoration: const InputDecoration(hintText: '名字（可以不写）')),
        if (s.people.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: s.people.map((p) => ActionChip(label: Text(p.name), onPressed: () => setState(() => who.text = p.name))).toList()),
        ],
        const SectionLabel('大概多久'),
        Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [30, 60, 90, 120, 180]
                .map((m) => ChoiceChip(
                    label: Text(m < 60 ? '$m 分钟' : '${m / 60 == (m ~/ 60) ? m ~/ 60 : m / 60} 小时'), selected: minutes == m, onSelected: (_) => setState(() => minutes = m)))
                .toList()),
        if (Guard.android) ...[
          const SectionLabel('见面时还能用的 App'),
          GroupList(children: [
            GroupRow(
              leading: const Icon3D('icon_apps', fallback: Icons.apps_rounded, size: 36),
              title: allowText.isEmpty ? '只有电话、短信、闹钟' : allowText,
              onTap: _pick,
            ),
          ]),
        ],
        const SizedBox(height: 20),
        PrimaryButton('开始见面', icon: Icons.play_arrow_rounded, onPressed: _start),
        const SizedBox(height: 10),
        Text('小技巧：把手机扣在桌上或放进包里；多问对方的事，认真听完再说。', textAlign: TextAlign.center, style: Tx.footnote.copyWith(color: c.ink3)),
      ]),
    ));
  }
}

/// 进行中的专注 / 见面：倒计时、能用的 App、提前结束、结束后记一笔
class SessionPage extends StatefulWidget {
  final AppStore store;
  const SessionPage({super.key, required this.store});
  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Timer? timer;
  List<AppInfo> apps = [];
  String noise = 'off';
  int feel = 4;
  bool taskDone = true;
  final note = TextEditingController();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    if (Guard.android) {
      Guard.listApps().then((a) {
        if (mounted) setState(() => apps = a.where((x) => widget.store.session?.allow.contains(x.pkg) == true).toList());
      });
      Guard.noiseType().then((t) {
        if (mounted) setState(() => noise = t);
      });
    }
  }

  Future<void> _noise(String t) async {
    final r = await Guard.noise(t);
    if (mounted) setState(() => noise = r);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _unshieldIfAuto(LockSession s) async {
    if (Guard.ios && s.who == 'autoShield') await Guard.setShield(false);
  }

  Future<void> _endEarly(LockSession s) async {
    final ctl = TextEditingController();
    var wait = s.strict ? 60 : 0;
    Timer? t;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        t ??= Timer.periodic(const Duration(seconds: 1), (_) {
          if (wait > 0) set(() => wait--);
        });
        final need = s.strict ? '我确定要提前结束' : '';
        final can = wait <= 0 && (s.strict ? ctl.text.trim() == need : ctl.text.trim().length >= 4);
        return AlertDialog(
          title: const Text('提前结束？'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.strict ? '这是严格模式。真的遇到急事：等 60 秒，再输入「我确定要提前结束」。' : '写下为什么要提前结束（至少4个字）。下次可以把时间定短一点。'),
            const SizedBox(height: 10),
            TextField(controller: ctl, onChanged: (_) => set(() {}), decoration: InputDecoration(hintText: s.strict ? need : '理由')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('继续坚持')),
            TextButton(onPressed: can ? () => Navigator.pop(c, true) : null, child: Text(wait > 0 ? '再等 $wait 秒' : '结束')),
          ],
        );
      }),
    );
    t?.cancel();
    if (ok != true) return;
    widget.store.finishSession(completed: false, note: ctl.text.trim());
    await Guard.noise('off');
    await _unshieldIfAuto(s);
    await widget.store.save();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _finish(LockSession s) async {
    final st = widget.store;
    if (s.kind == 'focus' && taskDone && s.taskId.isNotEmpty) {
      for (final g in st.goals) {
        for (final d in g.plan?.days ?? <DayPlan>[]) {
          for (final k in d.tasks) {
            if (k.id == s.taskId && !k.done) {
              k.done = true;
              k.skip = false;
              k.doneAt = DateTime.now().millisecondsSinceEpoch;
            }
          }
        }
      }
    }
    st.finishSession(completed: true, at: s.end, note: note.text.trim(), feel: s.kind == 'meet' ? feel : 0);
    if (s.kind == 'meet') {
      st.notes.insert(0, Note(t: DateTime.now().millisecondsSinceEpoch, kind: 'meet', text: [s.title, note.text.trim()].where((x) => x.isNotEmpty).join('：'), minutes: s.minutes));
    }
    await Guard.noise('off');
    await _unshieldIfAuto(s);
    await st.save();
    if (!mounted) return;
    toast(context, s.kind == 'meet' ? '记下了。和人在一起的时间，是给大脑最好的营养。' : '完成一次专注！起来走一走，喝口水。');
    Navigator.of(context).pop();
  }

  /// 这一段（专注或休息）已经过去的比例
  double _progress(LockSession s, int nowMs, ({int round, bool resting, int leftMs})? ph) {
    if (ph != null) {
      final segMs = (ph.resting ? s.rest : s.work) * 60000;
      return segMs <= 0 ? 0 : 1 - ph.leftMs / segMs;
    }
    final total = s.end - s.start;
    return total <= 0 ? 0 : (nowMs - s.start) / total;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store.session;
    if (s == null) {
      return Tinted(color: Ac.pink, child: Scaffold(appBar: AppBar(), body: const Center(child: Text('已经结束了'))));
    }
    final meet = s.kind == 'meet';
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ph = s.cycle ? s.phase(nowMs) : null;
    // 番茄钟：显示这一段（专注或休息）还剩多久；不循环：显示整个还剩多久
    final left = ph != null && nowMs < s.end ? (ph.leftMs / 1000).ceil() : ((s.end - nowMs) / 1000).ceil();
    final over = nowMs >= s.end;
    final hh = left ~/ 3600, mm = (left % 3600) ~/ 60, ss = left % 60;
    final clock = hh > 0 ? '$hh:${pad2(mm)}:${pad2(ss)}' : '${pad2(mm)}:${pad2(ss)}';
    final resting = ph?.resting == true && !over;
    return Tinted(color: Ac.pink, child: Scaffold(
      appBar: AppBar(title: Text(meet ? '见面中' : (resting ? '休息中' : '专注中'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        if (meet) Text(s.title.isEmpty ? '把手机放一边，看着对方说话。' : '正在和 ${s.title} 见面', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        if (!meet && s.title.isNotEmpty) Text(s.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        if (ph != null && !over)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('番茄钟 第 ${ph.round}/${s.rounds} 轮 · ${resting ? '休息 ${s.rest} 分钟' : '专注 ${s.work} 分钟'}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: FocusRing(
              size: 280,
              color: resting ? kGood : Ac.pink,
              progress: over ? 1 : _progress(s, nowMs, ph),
              center: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(over ? '时间到' : clock, style: Tx.number(over ? 40 : 52, color: resting ? kGood : Bw.of(context).ink)),
                if (!over) Text(resting ? '休息' : (meet ? '见面' : '专注'), style: Tx.footnote.copyWith(color: Bw.of(context).ink2)),
              ]),
            ),
          ),
        ),
        if (resting) ...[
          const Muted('休息时间，手机没有锁。起来走一走、喝口水、看看远处；别刷短视频，那不算休息。到点会提醒你回来。'),
          const SizedBox(height: 12),
          const LockTipCard(rule: 'studyBreak'),
          const SizedBox(height: 24),
          TextButton(onPressed: () => _endEarly(s), child: const Text('不做了，结束这次专注')),
        ],
        if (!over && !resting) ...[
          Muted(meet ? '手机已经锁住了，只留下你允许的 App。' : '别的 App 已经锁住了。想看手机的时候，先深呼吸一次，回到这件事上。'),
          const SizedBox(height: 12),
          LockTipCard(rule: meet ? 'meet' : 'session'),
          if (!meet && Guard.android) ...[
            const H2('背景声'),
            Wrap(
                spacing: 8,
                children: const {'off': '不要', 'white': '白噪音', 'pink': '雨声', 'brown': '海浪'}
                    .entries
                    .map((e) => ChoiceChip(label: Text(e.value), selected: noise == e.key, onSelected: (_) => _noise(e.key)))
                    .toList()),
            const SizedBox(height: 4),
            const Muted('有的人听着更专心，有的人反而分心，研究结论不一。试一次，觉得有用再用。音量用手机的音量键调。'),
          ],
          if (apps.isNotEmpty) ...[
            const H2('现在可以用'),
            Wrap(spacing: 8, runSpacing: 8, children: apps.map((a) => OutlinedButton(onPressed: () => Guard.launch(a.pkg), child: Text(a.label))).toList()),
          ],
          const SizedBox(height: 24),
          TextButton(onPressed: () => _endEarly(s), child: Text(s.strict ? '紧急情况，提前结束' : '提前结束')),
        ],
        if (over) ...[
          if (!meet && s.taskId.isNotEmpty)
            CheckboxListTile(contentPadding: EdgeInsets.zero, value: taskDone, onChanged: (v) => setState(() => taskDone = v == true), title: const Text('这个任务做完了')),
          if (meet) ...[
            const H2('聊得怎么样'),
            Wrap(
                spacing: 8,
                children: [1, 2, 3, 4, 5]
                    .map((v) => ChoiceChip(label: Text(const ['', '不太好', '一般', '还行', '挺好', '特别好'][v]), selected: feel == v, onSelected: (_) => setState(() => feel = v)))
                    .toList()),
          ],
          const SizedBox(height: 12),
          TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: meet ? '记一句今天聊了什么（可以不写）' : '记一句收获（可以不写）')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => _finish(s), child: const Text('记下来')),
          if (!meet) ...[
            const SizedBox(height: 6),
            const Muted('记下来以后，可以在「成长」页生成专注分享卡。'),
          ],
        ],
      ]),
    ));
  }
}

/// 定时锁机列表
class SchedulesPage extends StatefulWidget {
  final AppStore store;
  const SchedulesPage({super.key, required this.store});
  @override
  State<SchedulesPage> createState() => _SchedulesPageState();
}

class _SchedulesPageState extends State<SchedulesPage> {
  Future<void> _edit(LockSchedule x, {bool isNew = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleEditPage(store: widget.store, item: x, isNew: isNew)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return Tinted(color: Ac.pink, child: Scaffold(
      appBar: AppBar(title: const Text('定时锁机')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        const Muted('到了设定的时间，手机自动锁住，只留下你允许的 App 和电话、短信、闹钟。最常用的是「睡觉」：睡前 1 小时不碰手机，睡得更好，第二天注意力也更好。'),
        if (!Guard.android) const Padding(padding: EdgeInsets.only(top: 10), child: Muted('iPhone 暂时不支持定时锁机。')),
        const SizedBox(height: 12),
        ...s.schedules.map((x) => Card(
              elevation: 0,
              color: cardColor(context),
              child: ListTile(
                title: Text(x.name),
                subtitle: Muted('${x.daysText()} ${x.start}~${x.end}${x.strict ? ' · 严格' : ''}'),
                trailing: Switch(
                    value: x.on,
                    onChanged: (v) async {
                      x.on = v;
                      await s.save();
                      setState(() {});
                    }),
                onTap: () => _edit(x),
              ),
            )),
        const H2('添加'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(onPressed: () => _edit(LockSchedule(name: '睡觉', start: '23:00', end: '07:00'), isNew: true), child: const Text('睡觉 23:00~07:00')),
          OutlinedButton(
              onPressed: () => _edit(LockSchedule(name: '上课', start: '08:00', end: '11:40', days: [1, 2, 3, 4, 5]), isNew: true), child: const Text('上课（工作日上午）')),
          OutlinedButton(onPressed: () => _edit(LockSchedule(name: '晚自习', start: '19:00', end: '21:00', days: [1, 2, 3, 4, 5]), isNew: true), child: const Text('晚自习')),
          OutlinedButton(onPressed: () => _edit(LockSchedule(name: '我的锁机时间', start: '14:00', end: '16:00'), isNew: true), child: const Text('自定义')),
        ]),
      ]),
    ));
  }
}

class ScheduleEditPage extends StatefulWidget {
  final AppStore store;
  final LockSchedule item;
  final bool isNew;
  const ScheduleEditPage({super.key, required this.store, required this.item, this.isNew = false});
  @override
  State<ScheduleEditPage> createState() => _ScheduleEditPageState();
}

class _ScheduleEditPageState extends State<ScheduleEditPage> {
  late final name = TextEditingController(text: widget.item.name);
  late String start = widget.item.start, end = widget.item.end;
  late final Set<int> days = widget.item.days.toSet();
  late List<String> allow = [...widget.item.allow];
  late bool strict = widget.item.strict;
  String allowText = '';

  @override
  void initState() {
    super.initState();
    appNames(allow).then((t) {
      if (mounted) setState(() => allowText = t);
    });
  }

  Future<void> _time(bool isStart) async {
    final p = (isStart ? start : end).split(':');
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
    if (r == null) return;
    setState(() => isStart ? start = '${pad2(r.hour)}:${pad2(r.minute)}' : end = '${pad2(r.hour)}:${pad2(r.minute)}');
  }

  Future<void> _save() async {
    final x = widget.item
      ..name = name.text.trim().isEmpty ? '定时锁机' : name.text.trim()
      ..start = start
      ..end = end
      ..days = (days.toList()..sort())
      ..allow = allow
      ..strict = strict
      ..on = true;
    if (start == end) {
      toast(context, '开始和结束时间不能一样');
      return;
    }
    if (widget.isNew) widget.store.schedules.add(x);
    await widget.store.save();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const dn = ['一', '二', '三', '四', '五', '六', '日'];
    return Tinted(color: Ac.pink, child: Scaffold(
      appBar: AppBar(title: Text(widget.isNew ? '添加定时锁机' : '修改定时锁机'), actions: [
        if (!widget.isNew)
          IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '删除',
              onPressed: () async {
                widget.store.schedules.removeWhere((x) => x.id == widget.item.id);
                await widget.store.save();
                if (context.mounted) Navigator.of(context).pop();
              }),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: '名字')),
        const H2('时间'),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _time(true), child: Text('从 $start'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () => _time(false), child: Text('到 $end'))),
        ]),
        if (start.compareTo(end) > 0) const Padding(padding: EdgeInsets.only(top: 6), child: Muted('结束时间比开始早，表示到第二天。')),
        const H2('哪几天'),
        Wrap(
            spacing: 6,
            children: List.generate(
                7,
                (i) => FilterChip(
                    label: Text('周${dn[i]}'),
                    selected: days.contains(i + 1),
                    onSelected: (v) => setState(() => v ? days.add(i + 1) : (days.length > 1 ? days.remove(i + 1) : null))))),
        const H2('锁机时还能用的 App'),
        Text(allowText),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () async {
              final r = await Navigator.of(context)
                  .push<List<String>>(MaterialPageRoute(builder: (_) => AppsPickerPage(title: '锁机时还能用的 App', selected: allow)));
              if (r == null) return;
              allow = r;
              allowText = await appNames(r);
              if (mounted) setState(() {});
            },
            child: const Text('选择 App')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('严格模式'),
          subtitle: const Muted('锁机时只能跳过这一次，而且要等 60 秒、输入确认的话；设置里也关不掉守护。'),
          value: strict,
          onChanged: (v) => setState(() => strict = v),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ]),
    ));
  }
}
