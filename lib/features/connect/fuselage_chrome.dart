import 'package:flutter/material.dart';
import 'package:lars_frontend/core/layout/lars_layout.dart';

/// LARS image behind Connect and the vehicle page.
class FuselageBackground extends StatelessWidget {
  const FuselageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/Suspended Yellow Load Stabilization Beam.png',
          key: const Key('fuselage-background-image'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xB3061210), Color(0x73061210), Color(0x99061210)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66061210), Color(0x33061210), Color(0xB3061210)],
            ),
          ),
        ),
      ],
    );
  }
}

class FuselageLogo extends StatelessWidget {
  const FuselageLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/fuselage_logo.png',
      key: const Key('fuselage-logo'),
      height: larsFillsPhoneHeight(context) ? 28 : 42,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Fuselage Innovations',
    );
  }
}
