import 'package:benwo/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('整屏盖住的页面收掉以后，光球回到首页（返回、直接拿掉都一样）', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      navigatorObservers: [Lamp.routes],
      builder: (_, c) => LampStage(child: c!),
      home: const LampSpot(Spot.home, child: SizedBox()),
    ));
    await t.pump();
    expect(Lamp.me.spot, Spot.home);
    Route<void> cover() => PageRouteBuilder(pageBuilder: (_, _, _) => const LampSpot(Spot.off, child: SizedBox()));
    var r = cover();
    nav.currentState!.push(r);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(Lamp.me.spot, Spot.off);
    nav.currentState!.removeRoute(r);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    expect(Lamp.me.spot, Spot.home, reason: '直接拿掉');
    r = cover();
    nav.currentState!.push(r);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(Lamp.me.spot, Spot.off);
    nav.currentState!.pop();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(Lamp.me.spot, Spot.home, reason: '返回');
  });

  testWidgets('开场的黑幕：图读不完也会让开，字和按钮照样能用', (t) async {
    SceneView.stillness.value = false;
    var hit = 0;
    await t.pumpWidget(MaterialApp(
      navigatorObservers: [Lamp.routes],
      builder: (_, c) => LampStage(child: c!),
      home: LampSpot(Spot.home, child: Center(child: TextButton(onPressed: () => hit++, child: const Text('点我')))),
    ));
    Finder veil() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_Dawn');
    expect(veil(), LampArt.ready.value ? anything : findsOneWidget);
    await t.tap(find.text('点我'));
    expect(hit, 1, reason: '黑幕不能挡手指');
    await t.pump(const Duration(milliseconds: 1600));
    if (!LampArt.ready.value) expect(veil(), findsNothing);
  });
}
