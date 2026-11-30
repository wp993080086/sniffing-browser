import 'package:flutter/material.dart';

/// 稿子 `.dlg-mask`：rgba(23,24,43,.5)。全站弹窗统一用它做遮罩。
const Color dlgMaskColor = Color(0x8017182B);

/// 全站统一的确认弹窗。
///
/// 取消固定 TextButton、确认固定 FilledButton（危险操作压色阶），
/// 遮罩统一稿子 `.dlg-mask` 色，弹窗默认整屏居中。
/// 返回 true 表示用户点了确认。
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  required String confirmText,
}) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    barrierColor: dlgMaskColor,
    builder: (BuildContext context) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return ok ?? false;
}
