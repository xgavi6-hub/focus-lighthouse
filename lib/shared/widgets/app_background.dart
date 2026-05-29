import 'package:flutter/material.dart';

class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Background image (brightness +10%, saturation +5%)
        Positioned.fill(
          child: ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              1.15, -0.02, -0.02, 0, 0,
              -0.02, 1.15, -0.02, 0, 0,
              -0.02, -0.02, 1.15, 0, 0,
              0, 0, 0, 1, 0,
            ]),
            child: Image.asset(
              'assets/images/picture1.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
        // Dark gradient overlay — top light, bottom dark
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0x1A000000),
                  Color(0x66000000),
                  Color(0xAA000000),
                  Color(0xDD000000),
                ],
                stops: [0.0, 0.3, 0.55, 0.78, 1.0],
              ),
            ),
          ),
        ),
        // Page content
        child,
      ],
    );
  }
}
