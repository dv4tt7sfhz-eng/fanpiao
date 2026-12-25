// 本我：在碎片化的时代，帮你达成目标、守护大脑。
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart' show SystemChrome, SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'core/store.dart';
import 'ui/common.dart';
import 'ui/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final store = AppStore();
  runApp(BenwoApp(store: store));
  store.load();
}

class BenwoApp extends StatelessWidget {
  final AppStore store;
  const BenwoApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '本我',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        // 日期、时间这些系统弹窗也用中文
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: ListenableBuilder(listenable: store, builder: (_, _) => HomeShell(store: store)),
      );
}
