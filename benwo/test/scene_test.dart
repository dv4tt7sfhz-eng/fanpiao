// 会动的画面：开着时一直在画，收掉以后不留计时器；「画面会动」关掉就停
import 'package:benwo/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('动起来、停下、收掉都干净', (t) async {
    SceneView.stillness.value = false;
    addTearDown(() => SceneView.stillness.value = true);
    Widget page(List<Widget> l, {bool on = true}) => MaterialApp(theme: buildTheme(Brightness.dark), home: TickerMode(enabled: on, child: Column(children: [for (final w in l) Expanded(child: w)])));
    await t.pumpWidget(page(const [SceneView('now'), SceneView('bored'), SceneView('water', next: 'tired')]));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    // 被别的页盖住时不画
    await t.pumpWidget(page(const [SceneView('now'), SceneView('bored')], on: false));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isFalse);
    SceneView.stillness.value = true;
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isFalse);
    SceneView.stillness.value = false;
    await t.pump(const Duration(milliseconds: 100));
    // 收掉以后还有计时器在跑，测试框架会报错
    await t.pumpWidget(const SizedBox());
  });
}
