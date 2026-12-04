import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 图标取色：显式指定优先；否则深色用 onSurface、浅色用 text1，
/// 避免默认的深色 token 在深色底上变成黑图标。
Color resolveDesignIconColor(BuildContext context, Color? explicit) {
  if (explicit != null) return explicit;
  final ThemeData theme = Theme.of(context);
  return theme.brightness == Brightness.dark
      ? theme.colorScheme.onSurface
      : const Color(0xFF1C1E2B);
}

/// 设计稿图标统一入口：渲染 `assets/icons/` 下的 SVG。
/// 名字带子目录，如 `common/back`。
///
/// 走 `SvgTheme.currentColor` 着色，等效稿子的 `currentColor`：
/// 单色图标整体换色；shield-fill 这类多色图标只换主体、白色细节保留
/// （`colorFilter` 的 srcIn 会把整张图染成同色，白勾会消失，做不到这点）。
class DesignIcon extends StatelessWidget {
  const DesignIcon(this.name, {super.key, this.size = 20, this.color});

  /// 相对 `assets/icons/` 的路径，不带扩展名，如 `common/back`。
  final String name;
  final double size;

  /// 显式指定的颜色。不传时按当前主题走：深色用 onSurface，
  /// 避免默认的深色 token 在深色底上变成黑图标。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: size,
      height: size,
      theme: SvgTheme(currentColor: resolveDesignIconColor(context, color)),
    );
  }
}
