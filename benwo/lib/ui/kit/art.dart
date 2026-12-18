// 2.7 科幻钛银：大图卡片。一张生成的图铺满卡片，下面渐暗，字压在图上，边上一圈极细的银线。
import 'package:material_ui/material_ui.dart';

import 'depth.dart';
import 'glass.dart';
import 'tokens.dart';

class ImageCard extends StatelessWidget {
  final String image; // assets/scifi/ 里的名字
  final String title;
  final String? sub;
  final String? badge; // 右上角的小字（比如「这周 20 分」）
  final double height;
  final VoidCallback? onTap;
  final Alignment alignment;
  final TextStyle? titleStyle;
  const ImageCard({
    super.key,
    required this.image,
    required this.title,
    this.sub,
    this.badge,
    this.height = 170,
    this.onTap,
    this.alignment = const Alignment(0, -0.5),
    this.titleStyle,
  });

  @override
  Widget build(BuildContext context) {
    final t = Bw.of(context);
    final shape = squircle(R.card);
    const shadow = [Shadow(color: Color(0xCC000000), blurRadius: 12)];
    Widget card = SizedBox(
      height: height,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(R.card),
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(scifi(image), fit: BoxFit.cover, alignment: alignment, filterQuality: FilterQuality.medium, gaplessPlayback: true),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0x22000000), Color(0xE6000000)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          if (badge != null)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(side: BorderSide(color: Color(0x40DCE3EA), width: 0.6)),
                  color: const Color(0x99000000),
                ),
                child: Text(badge!, style: Tx.caption.copyWith(color: kRed)),
              ),
            ),
          Positioned(
            left: 14,
            right: 12,
            bottom: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: (titleStyle ?? Tx.headline).copyWith(color: t.ink, fontWeight: FontWeight.w700, shadows: shadow)),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Tx.caption.copyWith(color: const Color(0xFFB9C0C8), height: 1.35, shadows: shadow)),
              ],
            ]),
          ),
        ]),
      ),
    );
    card = CustomPaint(foregroundPainter: GlassEdgePainter(shape, t.edgeTop, t.edgeBottom), child: card);
    if (onTap != null) card = Press(onTap: onTap, child: card);
    return card;
  }
}

/// 今天的励志大图：每天换一张大自然的图和一句话
class DailyQuote extends StatelessWidget {
  final DateTime day;
  const DailyQuote({super.key, required this.day});

  static const _items = [
    ('n_hiker', '山顶的风景，只给一步一步走上来的人。'),
    ('n_snow', '慢一点没关系，别停下就好。'),
    ('n_forest', '光会穿过雾，你也会穿过今天。'),
    ('n_ocean', '潮水不急，但从来不会不来。'),
    ('n_milkyway', '你在做的小事，也在宇宙里发着光。'),
    ('p_run', '跑起来的时候，烦恼会被甩在身后。'),
    ('p_desk', '今晚多读的一页，是明天的底气。'),
  ];

  @override
  Widget build(BuildContext context) {
    final i = DateTime(day.year, day.month, day.day).difference(DateTime(2026)).inDays % _items.length;
    final (img, text) = _items[i];
    return ImageCard(image: img, title: text, sub: '今日一句', height: 150, alignment: const Alignment(0, -0.2), titleStyle: Tx.title3);
  }
}
