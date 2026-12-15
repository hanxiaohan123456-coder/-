import 'dart:io';

import 'package:flutter/material.dart';

import 'app_settings.dart';

class AppBackground extends StatelessWidget {
  final Widget? child;

  const AppBackground({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final alpha = settings.backgroundOpacity.clamp(0.0, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFFF4F7FB)),
            if (alpha > 0)
              Opacity(
                opacity: alpha * 0.72,
                child: BackgroundPicture(
                  path: settings.customBackgroundPath,
                  fit: BoxFit.cover,
                ),
              ),
            ColoredBox(
              color: Colors.white.withValues(alpha: 0.18 + (1 - alpha) * 0.14),
            ),
            if (child != null) child!,
          ],
        );
      },
    );
  }
}

class BackgroundPicture extends StatelessWidget {
  final String? path;
  final BoxFit fit;

  const BackgroundPicture({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      'assets/backgrounds/default_background.png',
      fit: fit,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
    if (path == null) return fallback;
    return Image.file(
      File(path!),
      fit: fit,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
