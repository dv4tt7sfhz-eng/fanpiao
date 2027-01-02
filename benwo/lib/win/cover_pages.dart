// 另外两种整屏：专注（或定时锁机）时点开了刷的东西；识别到成人内容。
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/more_models.dart';
import '../ui/common.dart';
import 'keys.dart';
import 'watch.dart';

class LockCover extends StatefulWidget {
  final LockSession? session;
  final LockSchedule? schedule;
  final String label;
  const LockCover({super.key, this.session, this.schedule, required this.label});
  @override
  State<LockCover> createState() => _LockCoverState();
}

class _LockCoverState extends State<LockCover> {
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // 到点了、番茄钟到了休息：自己让开
      if (_left(Win.clock()) <= 0) {
        timer?.cancel();
        Win.me.lockOver();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  int _left(DateTime now) {
    final s = widget.session;
    if (s != null) {
      final ms = now.millisecondsSinceEpoch;
      if (!s.cycle) return (s.end - ms) ~/ 1000;
      final p = s.phase(ms);
      return ms >= s.end || p.resting ? 0 : p.leftMs ~/ 1000;
    }
    final u = widget.schedule?.activeUntil(now);
    return u == null ? 0 : u.difference(now).inSeconds;
  }

  void _back() => Win.me.uncover(away: true);

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final s = widget.session, now = Win.clock();
    final left = _left(now);
    final clock = left >= 3600 ? '${left ~/ 3600}:${pad2(left % 3600 ~/ 60)}:${pad2(left % 60)}' : '${pad2(left ~/ 60)}:${pad2(left % 60)}';
    final title = s == null ? (widget.schedule?.name ?? '') : (s.title.isEmpty ? (s.kind == 'meet' ? '见面中' : '专注中') : s.title);
    return _Cover(
      scene: 'focus',
      onEsc: _back,
      children: [
        Text(title, style: Tx.title2.copyWith(color: t.ink, shadows: kOnScene)),
        const SizedBox(height: 8),
        Text(clock, style: Tx.number(108, color: t.ink, weight: FontWeight.w200).copyWith(shadows: kOnScene)),
        const SizedBox(height: 16),
        if (s != null) SizedBox(width: 300, child: ThinLine(s.cycle ? 1 - left / (s.work * 60) : 1 - left * 1000 / (s.end - s.start))),
        const SizedBox(height: 16),
        Text(s?.kind == 'save' ? '先歇一会儿，什么都不用做。时间到了自己会开。' : '${widget.label}这段时间先锁着。深呼吸一次，回到这件事上。', style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.78), shadows: kOnScene)),
        const SizedBox(height: 26),
        Reachable(_back, child: PrimaryButton(s?.kind == 'save' ? '好' : '回去做事', height: 60, onPressed: _back)),
      ],
    );
  }
}

class AdultCover extends StatelessWidget {
  const AdultCover({super.key});
  static void _surf() => Win.me.uncover(away: true, next: 'urge');
  static void _off() => Win.me.uncover(away: true);
  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    return _Cover(
      scene: 'urge',
      onEsc: _off,
      children: [
        Text('先离开这里', style: Tx.largeTitle.copyWith(color: t.ink, fontSize: 44, shadows: kOnScene)),
        const SizedBox(height: 12),
        Text('冲动像海浪，会升起来，也会自己退下去。站起来走两步，或者跟着浪呼吸 3 分钟。', style: Tx.body.copyWith(color: t.ink.withValues(alpha: 0.82), fontSize: 17, height: 1.7, shadows: kOnScene)),
        const SizedBox(height: 26),
        Reachable(_surf, child: PrimaryButton('冲动冲浪 3 分钟', height: 60, onPressed: _surf)),
        const SizedBox(height: 10),
        Reachable(_off, child: GlassButton('好了，关掉', color: t.ink, onPressed: _off)),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  final String scene;
  final VoidCallback onEsc;
  final List<Widget> children;
  const _Cover({required this.scene, required this.onEsc, required this.children});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= R.wide;
    final col = Align(
      alignment: wide ? const Alignment(0.80, 0.06) : Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children)),
      ),
    );
    return LampSpot(Spot.off, child: Focus(
      autofocus: true,
      onKeyEvent: (_, e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
          onEsc();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        onHover: (e) => Tilt.pointer(e.position, size),
        child: Scaffold(backgroundColor: Bw.of(context).canvas, body: Stack(fit: StackFit.expand, children: [SceneView(scene), col])),
      ),
    ));
  }
}
