// 在复盘、新目标里写了很难受的话：先停下来，给一个能打的电话。
import 'package:material_ui/material_ui.dart';

import '../core/care.dart';
import '../guard/guard.dart';
import 'common.dart';

Future<void> showCare(BuildContext context, String say) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('先停一下'),
      content: Text(say),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('知道了')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('打 $careLine')),
      ],
    ),
  );
  if (ok == true && !await Guard.dial(careLine) && context.mounted) toast(context, '用手机打 $careLine。');
}
