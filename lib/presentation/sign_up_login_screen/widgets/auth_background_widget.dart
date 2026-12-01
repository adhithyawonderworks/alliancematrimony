import 'dart:math';
import 'package:flutter/material.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class _Heart {
  double x, y, size, opacity, speedX, speedY;
  _Heart({
    required this.x,
    required this.y,
    required this.size,
    required this.opacity,
    required this.speedX,
    required this.speedY,
  });
}

class AuthBackgroundWidget extends StatefulWidget {
  const AuthBackgroundWidget({super.key});

  @override
  State<AuthBackgroundWidget> createState() => _AuthBackgroundWidgetState();
}

class _AuthBackgroundWidgetState extends State<AuthBackgroundWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<_Heart> _hearts;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _hearts = List.generate(
      24,
      (_) => _Heart(
        x: _random.nextDouble(),
        y: _random.nextDouble(),
        size: _random.nextDouble() * 5 + 10,
        opacity: _random.nextDouble() * 0.32 + 0.14,
        speedX: (_random.nextDouble() - 0.5) * 0.0005,
        speedY: (_random.nextDouble() - 0.5) * 0.0005,
      ),
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _controller.addListener(() {
      setState(() {
        for (final heart in _hearts) {
          heart.x += heart.speedX;
          heart.y += heart.speedY;
          if (heart.x < 0 || heart.x > 1) heart.speedX = -heart.speedX;
          if (heart.y < 0 || heart.y > 1) heart.speedY = -heart.speedY;
        }
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return SizedBox(
      width: size.width,
      height: size.height,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.3),
                radius: 1.2,
                colors: AppColors.isLight
                    ? [const Color(0xFFFFF1F4), AppColors.bg]
                    : [const Color(0xFF2A1020), AppColors.bg],
              ),
            ),
          ),
          ..._hearts.map(
            (heart) => Positioned(
              left: heart.x * size.width,
              top: heart.y * size.height,
              child: Icon(
                Icons.favorite_rounded,
                size: heart.size,
                color: const Color(0xFFC8556A).withValues(alpha: heart.opacity),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
