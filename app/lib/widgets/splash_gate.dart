import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_logo.dart';

/// Écran d'accueil animé (logo qui apparaît, halo doré, étincelles) affiché
/// par-dessus l'application pendant ~2 s, puis qui s'efface en fondu. L'app
/// se charge en dessous pendant ce temps : l'animation ne retarde rien.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  bool _done = false;
  bool _started = false;

  // Le logo est décodé avant de lancer l'animation : pas de pastille vide
  // pendant les premières images.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    precacheImage(const AssetImage('assets/images/logo.png'), context).catchError((Object _) {}).whenComplete(() {
      if (!mounted) return;
      _controller.forward().whenComplete(() {
        if (mounted) setState(() => _done = true);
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
    if (_done || MediaQuery.of(context).disableAnimations) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final exit = const Interval(0.82, 1.0, curve: Curves.easeInCubic).transform(_controller.value);
              return IgnorePointer(
                ignoring: exit > 0.5,
                child: Opacity(
                  opacity: (1 - exit).clamp(0.0, 1.0),
                  child: _SplashContent(t: _controller.value),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SplashContent extends StatelessWidget {
  const _SplashContent({required this.t});

  final double t;

  static const _sparkles = [
    (Alignment(-0.78, -0.62), 16.0, 0.0),
    (Alignment(0.82, -0.48), 22.0, 0.25),
    (Alignment(-0.6, 0.58), 20.0, 0.5),
    (Alignment(0.7, 0.66), 14.0, 0.75),
    (Alignment(0.1, -0.82), 12.0, 0.4),
    (Alignment(-0.15, 0.82), 18.0, 0.1),
  ];

  double _seg(double begin, double end, [Curve curve = Curves.easeOut]) {
    return Interval(begin, end, curve: curve).transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final logoScale = 0.4 + 0.6 * _seg(0.0, 0.32, Curves.easeOutBack);
    final logoOpacity = _seg(0.0, 0.18).clamp(0.0, 1.0);
    final ring = _seg(0.12, 0.62, Curves.easeOutCubic);
    final text = _seg(0.34, 0.62, Curves.easeOutCubic).clamp(0.0, 1.0);
    final exit = _seg(0.82, 1.0, Curves.easeInCubic);

    return Transform.scale(
      scale: 1 + 0.08 * exit,
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.gradientHero),
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (alignment, size, phase) in _sparkles)
              Align(
                alignment: alignment,
                child: Opacity(
                  opacity: (logoOpacity * (0.12 + 0.4 * (0.5 + 0.5 * math.sin(2 * math.pi * (t * 2.2 + phase)))))
                      .clamp(0.0, 1.0),
                  child: Icon(Icons.auto_awesome_rounded, size: size, color: AppColors.gold),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity: ((1 - ring) * 0.8).clamp(0.0, 1.0),
                        child: Container(
                          width: 130 + 130 * ring,
                          height: 130 + 130 * ring,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.gold, width: 2.5),
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: logoOpacity,
                        child: Transform.scale(scale: logoScale, child: const AppLogo(size: 128)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: text,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - text)),
                    child: const Column(
                      children: [
                        Text(
                          'CHRIST VAINQUEUR',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'CENTRE DE PRIÈRE',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
