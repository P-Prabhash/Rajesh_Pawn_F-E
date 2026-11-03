// lib/widgets/app_logo.dart

import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final BoxFit fit;

  const AppLogo({
    super.key,
    this.size = 40.0,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Image.asset(
          'assets/images/app_logo.png',
          width: size,
          height: size,
          fit: fit,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: const Color(0xFFC000DC),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFFFFD700),
                  width: size * 0.06,
                ),
              ),
              child: Center(
                child: Text(
                  '🕉️',
                  style: TextStyle(
                    fontSize: size * 0.5,
                    height: 1.0,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
