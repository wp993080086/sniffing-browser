import 'dart:math' as math show pi;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 渐变 Logo：72×72 圆角方块 + 白色雷达图标，对应稿子 `.logo`。
/// 起始页与开屏共用这一个组件，保证两处样式永远一致。
///
/// 雷达图标用 [CustomPainter] 自绘而不过 [DesignIcon]（flutter_svg 异步
/// 加载 asset）：开屏首帧必须立刻画得出来——SVG 从磁盘加载解析的那一帧
/// logo 是空的，用户看到的就是白屏。自绘矢量在第一帧就完整。
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 72});

  /// 默认 72 用于首页；开屏可传更小的尺寸，避免启动页 logo 过大。
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        // 稿子的品牌渐变：自下而上 accent → brand
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[AppColors.accent5, AppColors.brand5],
        ),
        borderRadius: BorderRadius.all(Radius.circular(24)),
        // 稿子 --shadow-brand: 0 6px 18px rgba(132,101,255,.38)
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x618465FF),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: CustomPaint(
        size: Size(size / 2, size / 2),
        painter: const _RadarPainter(),
      ),
    );
  }
}

/// 稿子 `#i-radar`：24×24、stroke 1.8 圆角线帽的双层 3/4 圆弧 + 中心圆点。
class _RadarPainter extends CustomPainter {
  const _RadarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / 24;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * s
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final Offset center = Offset(12 * s, 12 * s);
    Rect arcRect(double radius) =>
        Rect.fromCircle(center: center, radius: radius * s);
    // 内弧 r=3.5、外弧 r=8.5：都从顶部 (-π/2) 逆时针扫 3/4 圈到右侧（0）
    canvas.drawArc(arcRect(3.5), -math.pi / 2, -3 * math.pi / 2, false, stroke);
    canvas.drawArc(arcRect(8.5), -math.pi / 2, -3 * math.pi / 2, false, stroke);
    canvas.drawCircle(center, 1.6 * s, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
