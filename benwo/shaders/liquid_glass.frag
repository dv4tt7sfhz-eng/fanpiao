// 液态玻璃（像 iOS 26）：中间几乎透明、看得清背后；越靠近边缘，背后的画面被折射得越弯，
// 边缘有一点色散（彩边）和高光。给 BackdropFilter 用。
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;     // 背景图大小（像素，Flutter 自动填）
uniform vec2 u_origin;   // 这块玻璃左上角在背景图里的位置（像素）
uniform vec2 u_glass;    // 这块玻璃的大小（像素）
uniform float u_radius;  // 圆角（像素）
uniform float u_bend;    // 折射强度（像素）
uniform sampler2D u_texture;

out vec4 fragColor;

float sdRoundRect(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 halfSize = u_glass * 0.5;
  vec2 p = frag - u_origin - halfSize;
  float d = sdRoundRect(p, halfSize, u_radius);
  if (d > 0.0) { fragColor = texture(u_texture, frag / u_size); return; }
  float band = max(u_radius, 1.0);
  float edge = 1.0 - smoothstep(0.0, band, -d);   // 0 = 中间，1 = 边缘
  // 圆角矩形的「法线」方向：沿着最近的边往外
  vec2 q = abs(p) - halfSize + u_radius;
  vec2 n = q.x > 0.0 && q.y > 0.0 ? normalize(q) * sign(p) : (q.x > q.y ? vec2(sign(p.x), 0.0) : vec2(0.0, sign(p.y)));
  vec2 off = -n * edge * edge * u_bend;
  float r = texture(u_texture, (frag + off * 1.08) / u_size).r;
  vec4 g = texture(u_texture, (frag + off) / u_size);
  float b = texture(u_texture, (frag + off * 0.92) / u_size).b;
  vec3 c = vec3(r, g.g, b);
  c += vec3(0.22) * pow(edge, 4.0);                // 边缘一圈亮
  fragColor = vec4(c, 1.0);
}
