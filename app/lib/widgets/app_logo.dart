import 'package:flutter/material.dart';

/// Logo du centre sur une pastille blanche : ses éléments noirs et bleus
/// resteraient peu lisibles directement sur le dégradé bleu nuit de l'app.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 52, this.shadow = true});

  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.09),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: size * 0.3,
                  offset: Offset(0, size * 0.12),
                ),
              ]
            : null,
      ),
      child: Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Logo Christ Vainqueur',
      ),
    );
  }
}
