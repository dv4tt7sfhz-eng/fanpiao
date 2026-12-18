// 本我：在碎片化的时代，帮你达成目标、守护大脑。
import 'package:material_ui/material_ui.dart';

import 'core/store.dart';
import 'ui/common.dart';
import 'ui/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
        // 科幻钛银风格只有深色：不跟随系统，始终是深空黑
        theme: buildTheme(Brightness.dark),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: ListenableBuilder(listenable: store, builder: (_, _) => HomeShell(store: store)),
      );
}
