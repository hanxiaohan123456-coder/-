import 'dart:ui';

import 'package:flutter/material.dart';

class CrystalPalette {
  final String name;
  final Color highlight;
  final Color base;
  final Color activeHighlight;
  final Color activeBase;
  final Color border;
  final Color ink;
  final Color shadow;

  const CrystalPalette({
    required this.name,
    required this.highlight,
    required this.base,
    required this.activeHighlight,
    required this.activeBase,
    required this.border,
    required this.ink,
    required this.shadow,
  });

  static const values = [
    CrystalPalette(
      name: '冰蓝清透',
      highlight: Color(0x8CFFFFFF),
      base: Color(0x5CB9E1FA),
      activeHighlight: Color(0xB8FFFFFF),
      activeBase: Color(0x6E72D4F7),
      border: Color(0x9EFFFFFF),
      ink: Color(0xFF075985),
      shadow: Color(0x3365B7EB),
    ),
    CrystalPalette(
      name: '紫罗兰水晶',
      highlight: Color(0x80FFFFFF),
      base: Color(0x55D8D0F8),
      activeHighlight: Color(0xAEFFFFFF),
      activeBase: Color(0x70B8A8EE),
      border: Color(0x92FFFFFF),
      ink: Color(0xFF4C1D95),
      shadow: Color(0x337C3AED),
    ),
    CrystalPalette(
      name: '粉桃水晶',
      highlight: Color(0x8CFFFFFF),
      base: Color(0x58FAD1E6),
      activeHighlight: Color(0xB8FFFFFF),
      activeBase: Color(0x72F2A0C8),
      border: Color(0x9AFFFFFF),
      ink: Color(0xFF9D174D),
      shadow: Color(0x30DD4A91),
    ),
    CrystalPalette(
      name: '翡翠青绿',
      highlight: Color(0x80FFFFFF),
      base: Color(0x50A6E7C7),
      activeHighlight: Color(0xAEFFFFFF),
      activeBase: Color(0x6B63D4AA),
      border: Color(0x92FFFFFF),
      ink: Color(0xFF065F46),
      shadow: Color(0x302CB88A),
    ),
    CrystalPalette(
      name: '琥珀金',
      highlight: Color(0x8CFFFFFF),
      base: Color(0x58F8DB79),
      activeHighlight: Color(0xB8FFFFFF),
      activeBase: Color(0x70EFC34D),
      border: Color(0x9EFFFFFF),
      ink: Color(0xFF92400E),
      shadow: Color(0x33E7A523),
    ),
    CrystalPalette(
      name: '墨黑夜光',
      highlight: Color(0x42FFFFFF),
      base: Color(0x3A718096),
      activeHighlight: Color(0x65FFFFFF),
      activeBase: Color(0x607A8AA2),
      border: Color(0x70FFFFFF),
      ink: Color(0xFFF8FAFC),
      shadow: Color(0x66020816),
    ),
  ];
}

class CrystalButtonColors {
  final Color start;
  final Color end;
  final Color border;
  final Color foreground;
  final Color shadow;
  final double radius;

  const CrystalButtonColors({
    required this.start,
    required this.end,
    required this.border,
    required this.foreground,
    required this.shadow,
    required this.radius,
  });
}

/// 纯计算：设置页预览和全局按钮共用同一份结果。
CrystalButtonColors crystalButtonColors({
  required CrystalPalette palette,
  required double opacity,
  required bool rounded,
  required bool active,
}) {
  final alpha = opacity.clamp(0.0, 1.0).toDouble();
  Color fade(Color color, double factor) => color.withValues(
        alpha: (color.a * alpha * factor).clamp(0.0, 1.0).toDouble(),
      );
  return CrystalButtonColors(
    start: fade(active ? palette.activeHighlight : palette.highlight, 1),
    end: fade(active ? palette.activeBase : palette.base, 1),
    border: palette.border.withValues(alpha: (0.45 + alpha * 0.5).clamp(0, 1)),
    foreground: palette.ink,
    shadow: fade(palette.shadow, active ? 1.25 : 0.85),
    radius: rounded ? 22 : 3,
  );
}

class CrystalButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final CrystalPalette palette;
  final double opacity;
  final bool rounded;
  final bool active;
  final VoidCallback? onTap;
  final double minHeight;

  const CrystalButton({
    super.key,
    required this.label,
    this.icon,
    required this.palette,
    required this.opacity,
    required this.rounded,
    this.active = false,
    required this.onTap,
    this.minHeight = 56,
  });

  @override
  Widget build(BuildContext context) {
    final colors = crystalButtonColors(
      palette: palette,
      opacity: opacity,
      rounded: rounded,
      active: active,
    );
    final radius = BorderRadius.circular(colors.radius);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: BoxConstraints(minHeight: minHeight),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: active ? 20 : 14,
              offset: Offset(0, active ? 8 : 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: colors.border),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.start, colors.end],
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        left: 8,
                        right: 8,
                        top: 2,
                        height: minHeight * .34,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: radius,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: opacity * .38),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (icon != null) ...[
                              Icon(icon, color: colors.foreground, size: 21),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.foreground,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  shadows: palette.name == '墨黑夜光'
                                      ? const [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 4,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
