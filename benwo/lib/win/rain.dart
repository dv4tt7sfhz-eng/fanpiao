/// 雨声和背景声：电脑现场算出来，写成一个 wav 循环放。算法和手机上的一样。
library;

import 'dart:math' as math;
import 'dart:typed_data';

class _Drops {
  final double rate;
  final math.Random r;
  double b0 = 0, b1 = 0, b2 = 0, low = 0, gust = 0.8, aim = 0.8;
  int left = 0;
  final amp = Float64List(14), dec = Float64List(14), ph = Float64List(14), step = Float64List(14);
  _Drops(this.rate, int seed) : r = math.Random(seed);

  double next() {
    final w = r.nextDouble() * 2 - 1;
    b0 = 0.99765 * b0 + w * 0.0990460;
    b1 = 0.96300 * b1 + w * 0.2965164;
    b2 = 0.57000 * b2 + w * 1.0526913;
    final pink = (b0 + b1 + b2 + w * 0.1848) * 0.2;
    low += (pink - low) * 0.03;
    if (--left <= 0) {
      left = rate.toInt() * (3 + r.nextInt(5));
      aim = 0.55 + r.nextDouble() * 0.45;
    }
    gust += (aim - gust) / (rate * 2.5);
    var v = (pink - low) * 0.85 * gust;
    if (r.nextDouble() < 42 / rate) {
      var k = 0;
      for (var i = 1; i < 14; i++) {
        if (amp[i] < amp[k]) k = i;
      }
      final q = r.nextDouble();
      amp[k] = 0.07 + 0.5 * q * q * q;
      dec[k] = math.exp(-1 / (rate * (0.0025 + 0.009 * r.nextDouble())));
      ph[k] = 0;
      step[k] = 2 * math.pi * (700 + 3800 * r.nextDouble()) / rate;
    }
    for (var k = 0; k < 14; k++) {
      if (amp[k] <= 0.0005) continue;
      v += math.sin(ph[k]) * amp[k] * gust;
      ph[k] += step[k];
      amp[k] *= dec[k];
    }
    return v * 0.8;
  }
}

/// 生成一段首尾接得上的立体声 wav。kind：rain 雨 / white 白噪音 / pink 雨声（柔和）/ brown 海浪
Uint8List noiseWav(String kind, {int seconds = 48, int rate = 44100, double gain = 0.5}) {
  final n = seconds * rate, x = 2 * rate; // 多算两秒，头尾交叠着混在一起，循环时听不出接缝
  final l = Float64List(n + x), r = Float64List(n + x);
  final rnd = math.Random(7);
  if (kind == 'rain') {
    final a = _Drops(rate.toDouble(), 11), b = _Drops(rate.toDouble(), 29), c = _Drops(rate.toDouble(), 47);
    for (var i = 0; i < n + x; i++) {
      final m = c.next();
      l[i] = a.next() * 0.72 + m * 0.5;
      r[i] = b.next() * 0.72 + m * 0.5;
    }
  } else {
    for (final o in [l, r]) {
      var b0 = 0.0, b1 = 0.0, b2 = 0.0, br = 0.0;
      for (var i = 0; i < n + x; i++) {
        final w = rnd.nextDouble() * 2 - 1;
        if (kind == 'white') {
          o[i] = w * 0.22;
        } else if (kind == 'brown') {
          br = (br + 0.02 * w) / 1.02;
          // 像海浪：慢慢涨落
          o[i] = br * 3.2 * (0.55 + 0.45 * math.sin(2 * math.pi * i / (rate * 8.0)));
        } else {
          b0 = 0.99765 * b0 + w * 0.0990460;
          b1 = 0.96300 * b1 + w * 0.2965164;
          b2 = 0.57000 * b2 + w * 1.0526913;
          o[i] = (b0 + b1 + b2 + w * 0.1848) * 0.16;
        }
      }
    }
  }
  final out = ByteData(44 + n * 4);
  void s(int at, String t) {
    for (var i = 0; i < t.length; i++) {
      out.setUint8(at + i, t.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  out.setUint32(4, 36 + n * 4, Endian.little);
  s(8, 'WAVEfmt ');
  out.setUint32(16, 16, Endian.little);
  out.setUint16(20, 1, Endian.little);
  out.setUint16(22, 2, Endian.little);
  out.setUint32(24, rate, Endian.little);
  out.setUint32(28, rate * 4, Endian.little);
  out.setUint16(32, 4, Endian.little);
  out.setUint16(34, 16, Endian.little);
  s(36, 'data');
  out.setUint32(40, n * 4, Endian.little);
  double soft(double v) => v / (1 + v.abs() * 0.35);
  for (var i = 0; i < n; i++) {
    var a = l[i], b = r[i];
    if (i < x) {
      final k = i / x, p = math.sqrt(k), q = math.sqrt(1 - k);
      a = a * p + l[n + i] * q;
      b = b * p + r[n + i] * q;
    }
    out.setInt16(44 + i * 4, (soft(a) * gain * 32767).round().clamp(-32767, 32767), Endian.little);
    out.setInt16(46 + i * 4, (soft(b) * gain * 32767).round().clamp(-32767, 32767), Endian.little);
  }
  return out.buffer.asUint8List();
}
