// 电脑版的所有记录都在一个设置文件里，插件是整份原地重写的：写到一半断电、蓝屏，文件就坏了，以后每次打开都是空的。
// 每次打开先看一眼：好的就留一份备份，坏的就拿备份顶上（坏的那份改名留着，不删）。
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const _name = 'shared_preferences';

bool _good(File f) {
  try {
    final m = jsonDecode(f.readAsStringSync());
    return m is Map && m.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// 返回做了什么：kept 留了备份、healed 用备份顶上了、lost 坏了又没有备份、new 还没有文件
String healIn(String dir, {bool onlyKeep = false}) {
  final sep = Platform.pathSeparator, f = File('$dir$sep$_name.json'), b = File('$dir$sep$_name.bak');
  if (_good(f)) {
    File('${b.path}.tmp')
      ..writeAsBytesSync(f.readAsBytesSync(), flush: true)
      ..renameSync(b.path);
    return 'kept';
  }
  if (onlyKeep) return 'skip'; // 开着的时候只留备份，不动正在用的那份
  if (!f.existsSync()) return 'new';
  f.renameSync('$dir$sep$_name.bad');
  if (!_good(b)) return 'lost';
  b.copySync(f.path);
  return 'healed';
}

Future<String> heal({bool onlyKeep = false}) async {
  try {
    return healIn((await getApplicationSupportDirectory()).path, onlyKeep: onlyKeep);
  } catch (_) {
    return 'skip';
  }
}
