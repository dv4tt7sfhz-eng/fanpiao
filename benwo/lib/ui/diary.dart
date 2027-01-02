// 「今天看了什么」：一天按时段摆开，点一下写成日记。日记可以自己改，只存在这台设备上。
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../ai/diary.dart';
import '../core/care.dart';
import '../core/dates.dart';
import '../core/more_models.dart';
import '../core/store.dart';
import '../guard/guard.dart';
import 'care.dart';
import 'common.dart';

class DiaryPage extends StatefulWidget {
  final AppStore store;
  const DiaryPage({super.key, required this.store});
  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  AppStore get s => widget.store;
  // 过了半夜还没睡，看的多半还是「今天」这一天的事
  late String day = DateTime.now().hour < 5 ? addDays(todayStr(), -1) : todayStr();
  Map<String, dynamic> data = {};
  bool loaded = false, busy = false;
  final text = TextEditingController(), think = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fill();
    _load();
  }

  @override
  void dispose() {
    text.dispose();
    think.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final d = await Guard.data();
    if (!mounted) return;
    setState(() {
      data = d;
      loaded = true;
    });
  }

  /// 改了还没存的：换一天看、再换回来，字还在
  final _draft = <String, (String, String)>{};
  void _hold() {
    if (_dirty) {
      _draft[day] = (text.text, think.text);
    } else {
      _draft.remove(day);
    }
  }

  void _fill() {
    final x = s.diaryOf(day), d = _draft[day];
    text.text = d?.$1 ?? x?.text ?? '';
    think.text = d?.$2 ?? x?.think ?? '';
  }

  void _pick(String d) => setState(() {
        _hold();
        day = d;
        _fill();
      });

  bool get _dirty {
    final x = s.diaryOf(day);
    return x != null && (text.text.trim() != x.text || think.text.trim() != x.think);
  }

  /// 第一次交给云端之前，把要发的字原样摆出来
  Future<bool> _ask(String out) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(c).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('把这几行发给 AI 来写？', style: Tx.title3.copyWith(color: Bw.of(c).ink)),
          const SizedBox(height: 4),
          Text('只发下面这些字。App 名字、截图、聊天和复盘都不发。', style: Tx.footnote.copyWith(color: Bw.of(c).ink2)),
          const SizedBox(height: 14),
          Glass(child: Text(out, style: Tx.callout.copyWith(color: Bw.of(c).ink, height: 1.7))),
          const SizedBox(height: 14),
          PrimaryButton('发给 AI', onPressed: () => Navigator.pop(c, true)),
          const SizedBox(height: 8),
          GlassButton('不发', onPressed: () => Navigator.pop(c, false)),
        ]),
      ),
    );
    return ok == true;
  }

  Future<void> _write() async {
    if (s.llm.ready && !s.diaryAsked) {
      if (!await _ask(Diary.outline(s, data, day)) || !mounted) return;
      s.diaryAsked = true;
    }
    final d = day;
    setState(() => busy = true);
    // 改了没存的字也算在原来那篇里，放回去的时候才不会少
    _hold();
    final kept = s.diaryOf(d), mod = _draft[d];
    final old = kept == null || mod == null ? kept : DayDiary(date: kept.date, text: mod.$1.trim(), t: kept.t, ai: kept.ai, ask: kept.ask, think: mod.$2.trim());
    final (x, msg) = await Diary.write(s, data, d);
    // 重写的是日记那一段，自己答过的「想一想」连同那个问题留着
    final mine = day == d ? think.text.trim() : (_draft[d]?.$2.trim() ?? old?.think ?? '');
    if (old != null && mine.isNotEmpty) {
      x.ask = old.ask;
      x.think = mine;
    }
    await s.saveDiary(x);
    _draft.remove(d);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (day == d) _fill();
    });
    if (old == null) {
      if (msg.isNotEmpty) toast(context, msg);
      return;
    }
    // 重写会换掉原来那篇，里面可能有自己改过的字：能放回去
    _undo(msg.isEmpty ? '重写好了' : msg, old);
  }

  void _undo(String say, DayDiary x) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(say),
      action: SnackBarAction(
          label: '放回原来的',
          onPressed: () async {
            await s.saveDiary(x);
            _draft.remove(x.date);
            if (mounted) setState(() => x.date == day ? _fill() : null);
          }),
    ));

  Future<void> _keep() async {
    final x = s.diaryOf(day), v = text.text.trim(), a = think.text.trim();
    if (x == null) return;
    if (v.isEmpty && a.isEmpty) return _drop(x);
    await s.saveDiary(DayDiary(date: x.date, text: v, t: DateTime.now().millisecondsSinceEpoch, ai: x.ai, ask: x.ask, think: a));
    _draft.remove(day);
    if (!mounted) return;
    setState(() {});
    FocusScope.of(context).unfocus();
    if (careFor('$v $a') case final say?) return showCare(context, say);
    toast(context, '存好了。');
  }

  Future<void> _drop(DayDiary x) async {
    s.diaries.removeWhere((y) => y.date == x.date);
    await s.save();
    _draft.remove(x.date);
    if (!mounted) return;
    setState(() => x.date == day ? _fill() : null);
    _undo('${mdCn(x.date)}的日记删掉了', x);
  }

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context), now = todayStr(), parts = Diary.parts(data, day), topic = Diary.topics(data, day), did = Diary.done(s, day);
    final mine = s.diaryOf(day), empty = parts.isEmpty && topic.isEmpty && did.isEmpty;
    final past = s.diaries.where((x) => x.date != day).take(14).toList();
    Widget row(String name, String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 56, child: Text(name, style: Tx.callout.copyWith(color: t.ink2))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (a.isNotEmpty) Text(a, style: Tx.callout.copyWith(color: t.ink)),
                if (b.isNotEmpty) Text(b, style: Tx.footnote.copyWith(color: t.ink2)),
              ]),
            ),
          ]),
        );
    return AskLeave(
      dirty: () => _dirty || _draft.isNotEmpty,
      child: ScenePage(
        title: day == now ? '今天看了什么' : '${day == addDays(now, -1) ? '昨天' : mdCn(day)}看了什么',
        onRefresh: _load,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (n, d) in [('今天', now), ('昨天', addDays(now, -1))]) Pick(height: 44, label: Text(n), selected: day == d, onSelected: (_) => busy ? null : _pick(d)),
          ]),
          const SizedBox(height: R.gap),
          if (loaded && empty)
            Glass(child: Text(Guard.ios ? '还没记到什么。共享屏幕开着的时候，才看得见。' : '还没记到什么。守护开着的时候，才看得见。', style: Tx.callout.copyWith(color: t.ink)))
          else if (loaded)
            Glass(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              child: Column(children: [
                for (final p in parts) row(p.name, p.mins, p.saw.join('、')),
                if (topic.isNotEmpty) row('多半是', topic, ''),
                if (did.isNotEmpty) row('做了', did.join('\n'), ''),
              ]),
            ),
          if (mine != null) ...[
            const SectionLabel('日记'),
            TextField(controller: text, maxLines: null, minLines: 3, onChanged: (_) => setState(() {}), style: Tx.callout.copyWith(color: t.ink, height: 1.7)),
            if (mine.ask.isNotEmpty) ...[
              const SectionLabel('想一想'),
              Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text(mine.ask, style: Tx.headline.copyWith(color: t.ink, shadows: kOnScene))),
              TextField(controller: think, maxLines: null, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: '写一句就行，不写也行'), style: Tx.callout.copyWith(color: t.ink, height: 1.7)),
              const SizedBox(height: 6),
              const Hint('只留在这台设备上，不发给 AI。'),
            ],
            const SizedBox(height: 10),
            if (_dirty) ...[PrimaryButton('存好', onPressed: _keep), const SizedBox(height: 10)],
          ] else
            const SizedBox(height: 16),
          if (!empty) ...[
            if (mine == null) PrimaryButton(busy ? '正在写…' : '写成日记', onPressed: busy ? null : _write) else GlassButton(busy ? '正在写…' : '重写一篇', onPressed: busy ? null : _write),
            if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kAccent)),
            const SizedBox(height: 6),
            if (s.llm.ready) More(Diary.outline(s, data, day), label: '发给 AI 的字') else const Hint('没填云端 AI，会照记录写一篇。'),
          ],
          if (past.isNotEmpty) ...[
            const SectionLabel('以前的日记'),
            GroupList(children: [
              for (final x in past)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${mdCn(x.date)} ${weekdayCn(x.date)}', style: Tx.footnote.copyWith(color: t.ink2)),
                        const SizedBox(height: 2),
                        Text(x.text, style: Tx.callout.copyWith(color: t.ink, height: 1.6)),
                        if (x.think.isNotEmpty) Text('${x.ask}\n${x.think}', style: Tx.footnote.copyWith(color: t.ink2, height: 1.6)),
                      ]),
                    ),
                    IconButton(icon: Icon(CupertinoIcons.xmark, color: t.ink2, size: 18), tooltip: '删掉这篇', onPressed: () => _drop(x)),
                  ]),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}
