import 'package:material_ui/material_ui.dart';

import 'dialog.dart';

/// 写了字、改了东西还没存就按返回：问一句，不让字白写
class AskLeave extends StatelessWidget {
  final bool Function() dirty;
  final Widget child;
  final String title, text, stay;
  const AskLeave({super.key, required this.dirty, required this.child, this.title = '还没保存', this.text = '现在走，刚写的就没有了。', this.stay = '接着写'});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) async {
          if (did) return;
          final nav = Navigator.of(context);
          if (!dirty()) return nav.pop();
          // 亮着的那个按钮是「接着写」：丢字的那个不该最显眼
          final go = await showDialog<bool>(
            context: context,
            builder: (c) => MetalDialog(
              title: Text(title),
              content: Text(text),
              actions: [TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('不要了')), TextButton(onPressed: () => Navigator.pop(c, false), child: Text(stay))],
            ),
          );
          if (go == true && nav.mounted) nav.pop();
        },
        child: child,
      );
}

/// 问一句「确定吗」。点旁边关掉算不
Future<bool> sure(BuildContext context, String title, String text, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => MetalDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)), // 亮面上写红字看不清，就用黑字
        ],
      ),
    ) ==
    true;
