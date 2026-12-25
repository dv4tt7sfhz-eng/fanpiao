import 'dart:typed_data';

import 'package:benwo/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('几张灰的照片拼成一张，每张都在自己的颜色里', () {
    Uint8List g(int v) => Uint8List.fromList([v, v, v, 255, v + 1, v + 1, v + 1, 255]);
    expect(LampArt.mix([g(10), g(20), g(30)], 2), [10, 20, 30, 255, 11, 21, 31, 255]);
    expect(LampArt.mix([g(10), g(20)], 2), [10, 20, 0, 255, 11, 21, 0, 255]);
  });
}
