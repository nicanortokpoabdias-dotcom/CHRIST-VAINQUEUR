import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress);
  final double progress;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
  }
}

/// Bloc gris animé (reflet qui défile) utilisé comme "squelette" pendant le
/// chargement, à la place d'un cercle de progression.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({super.key, this.width, this.height, this.radius = AppRadius.sm});

  final double? width;
  final double? height;
  final double radius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final base = isDark ? const Color(0xFF232844) : const Color(0xFFE6E8F3);
    final highlight = isDark ? const Color(0xFF343A5E) : const Color(0xFFF6F7FC);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              colors: [base, highlight, base],
              stops: const [0.25, 0.5, 0.75],
              transform: _SlideGradient(_controller.value),
            ),
          ),
        );
      },
    );
  }
}

/// Liste de cartes "squelettes" affichée pendant le chargement des contenus.
class SkeletonCardList extends StatelessWidget {
  const SkeletonCardList({super.key, this.count = 3, this.withImage = true});

  final int count;
  final bool withImage;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(count, (index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (withImage) ...[
                const AspectRatio(
                  aspectRatio: 16 / 9,
                  child: SizedBox.expand(child: ShimmerBox(radius: AppRadius.md)),
                ),
                const SizedBox(height: 14),
              ],
              const ShimmerBox(width: 90, height: 14, radius: 8),
              const SizedBox(height: 12),
              const ShimmerBox(height: 16, radius: 8),
              const SizedBox(height: 8),
              const ShimmerBox(width: 220, height: 14, radius: 8),
            ],
          ),
        );
      }),
    );
  }
}
