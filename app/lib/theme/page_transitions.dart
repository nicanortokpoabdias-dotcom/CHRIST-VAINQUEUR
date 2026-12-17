import 'package:flutter/material.dart';

/// Transition entre écrans : le nouvel écran apparaît en fondu en montant
/// légèrement avec un petit zoom, tandis que l'écran précédent s'estompe.
class FadeSlideUpPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeSlideUpPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final behind = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);

    return FadeTransition(
      opacity: Tween<double>(begin: 1.0, end: 0.9).animate(behind),
      child: FadeTransition(
        opacity: enter,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(enter),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1.0).animate(enter),
            child: child,
          ),
        ),
      ),
    );
  }
}
