import 'package:flutter/material.dart';

/// 按压缩放 + 可选按压底色，对应设计稿 CSS 的 `:active` 态
/// （如 `.tb-btn:active { transform:scale(.88); background:var(--fill-2) }`）。
///
/// 稿子的按压反馈只有缩放和底色，没有水波纹，所以不用 InkWell。
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.95,
    this.pressedColor,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 按下时的缩放比，稿子各控件不同（按钮 .88 / 卡片 .97 / 列表项 .985）。
  final double scale;

  /// 按下时垫在内容下面的底色，无则只缩放。
  final Color? pressedColor;

  /// 按压底色的圆角，不给则铺满。
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = widget.pressedColor == null
        ? widget.child
        : DecoratedBox(
            decoration: BoxDecoration(
              color: _pressed ? widget.pressedColor : null,
              borderRadius: widget.borderRadius,
            ),
            child: widget.child,
          );

    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: GestureDetector(
        // opaque：整块区域（含图标/文字周围的 Padding 空白）都可点。
        // 默认 deferToChild 时只有非空子级响应，小按钮会显得"点不中"。
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed ? widget.scale : 1,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: content,
        ),
      ),
    );
  }
}
