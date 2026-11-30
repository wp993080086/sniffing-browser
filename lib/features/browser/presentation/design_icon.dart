import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 设计稿图标统一入口：渲染 `assets/icons/` 下的 SVG。
///
/// 走 `SvgTheme.currentColor` 着色，等效稿子的 `currentColor`：
/// 单色图标整体换色；shield-fill 这类多色图标只换主体、白色细节保留
/// （`colorFilter` 的 srcIn 会把整张图染成同色，白勾会消失，做不到这点）。
class DesignIcon extends StatelessWidget {
  const DesignIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color = const Color(0xFF1C1E2B),
  });

  /// `assets/icons/` 下的文件名，不带扩展名。
  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: size,
      height: size,
      theme: SvgTheme(currentColor: color),
    );
  }
}
