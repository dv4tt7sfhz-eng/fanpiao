// 本我：在碎片化的时代，帮你达成目标、守护大脑。
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart' show SystemChrome, SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'core/models.dart';
import 'core/store.dart';
import 'guard/guard.dart';
import 'ui/common.dart';
import 'ui/home.dart';
import 'win/heal.dart';
import 'win/watch.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // 要在任何人读设置之前
  if (Guard.win) await heal();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final store = AppStore();
  // 跟着 Windows 开机起来的：窗口还没露面，灯球先不画。露面时 HomeShell 叫醒它
  if (args.contains('--hide')) Lamp.me.sleep(true);
  runApp(BenwoApp(store: store));
  await SharedPreferences.getInstance().then((p) async {
    if (p.getBool('sceneStill') == true) SceneView.stillness.value = true;
    // --demo：打包机器上截图用，当作设置已经走完（安卓上写在设置文件里）
    final demo = args.contains('--demo') || p.getBool('demo') == true;
    if (demo) TripArt.note = Guard.win ? Win.log : debugPrint;
    if (Guard.win) await Win.me.start(demo: demo);
    await store.load();
    if (demo) {
      store.profile ??= Profile();
      store.roadsReady = true;
      await store.save();
    }
  });
}

class BenwoApp extends StatelessWidget {
  final AppStore store;
  const BenwoApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '本我',
        navigatorKey: Win.nav,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        // 日期、时间这些系统弹窗也用中文
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        navigatorObservers: [Lamp.routes],
        // 灯球垫在所有页面后面，换页面它一直在；电脑上跟着鼠标轻轻偏一点
        builder: (c, child) {
          final all = LampStage(child: child!);
          return Guard.win ? Listener(behavior: HitTestBehavior.translucent, onPointerHover: (e) {
            Lamp.me.sleep(false); // 鼠标都在上面了，肯定看得见
            Tilt.pointer(e.position, MediaQuery.sizeOf(c));
          }, child: all) : all;
        },
        home: ListenableBuilder(listenable: store, builder: (_, _) => HomeShell(store: store)),
      );
}
