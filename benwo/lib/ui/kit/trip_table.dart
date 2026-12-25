// 由 tool/trip/build.py 生成
/// 有哪几段镜头（从哪_到哪）。反过来走就是倒着放
const tripShots = {
  'now_tired',
  'now_avoid',
  'tired_bored',
  'bored_avoid',
  'avoid_focus',
  'focus_mine',
  'mine_now',
  'now_bored',
  'now_focus',
  'tired_avoid',
  'tired_focus',
  'tired_mine',
  'bored_focus',
  'bored_mine',
  'avoid_mine',
};

/// 穿云的那几段，要多一张云
const tripClouds = {
  'tired_bored',
  'now_bored',
  'now_focus',
  'tired_avoid',
  'tired_focus',
  'tired_mine',
  'bored_focus',
  'bored_mine',
  'avoid_mine',
};

/// 每个地方的取景：中心，下面从哪暗到哪
const tripAim = {
  'now': (0.72, 0.45, 0.56, 0.9),
  'tired': (0.5, 0.5, 0.6, 0.96),
  'bored': (0.58, 0.555, 0.6, 0.92),
  'avoid': (0.55, 0.555, 0.62, 0.95),
  'focus': (0.5, 0.45, 0.62, 0.96),
  'mine': (0.5, 0.42, 0.54, 0.9),
  'now_w': (0.45, 0.5, 0.66, 1.06),
  'tired_w': (0.5, 0.5, 0.72, 1.1),
  'bored_w': (0.4, 0.5, 0.76, 1.1),
  'avoid_w': (0.5, 0.5, 0.82, 1.15),
  'focus_w': (0.42, 0.5, 0.82, 1.12),
  'mine_w': (0.45, 0.5, 0.74, 1.1),
};
