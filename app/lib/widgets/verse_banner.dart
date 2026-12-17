import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../models/daily_verse.dart';
import '../theme/app_theme.dart';

/// Bandeau du verset du jour : dégradé qui ondule lentement, étoile qui tourne,
/// et changement de verset en fondu (par ex. à minuit, quand le jour change).
class VerseBanner extends StatefulWidget {
  const VerseBanner({super.key, required this.verse});

  final DailyVerse verse;

  @override
  State<VerseBanner> createState() => _VerseBannerState();
}

class _VerseBannerState extends State<VerseBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _ambient =
      AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    final verse = widget.verse;
    await Clipboard.setData(ClipboardData(text: '« ${verse.text} »\n— ${verse.reference}'));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verset copié')));
  }

  @override
  Widget build(BuildContext context) {
    final verse = widget.verse;
    final dateLabel = DateFormat('EEEE d MMMM', 'fr_FR').format(verse.date);

    final content = Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: AppColors.gold, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'VERSET DU JOUR',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.4,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      dateLabel,
                      style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _copy,
                tooltip: 'Copier le verset',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 650),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: Column(
              key: ValueKey('${verse.reference}|${verse.text}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '«\u00a0${verse.text}\u00a0»',
                  style: GoogleFonts.playfairDisplay(
                    color: Colors.white,
                    fontSize: 17.5,
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '— ${verse.reference}',
                  style: const TextStyle(color: AppColors.gold, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return AnimatedBuilder(
      animation: _ambient,
      child: content,
      builder: (context, child) {
        final angle = _ambient.value * 2 * math.pi;
        return Container(
          margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + 0.5 * math.cos(angle), -1 + 0.5 * math.sin(angle)),
              end: Alignment(1 - 0.5 * math.cos(angle), 1 - 0.5 * math.sin(angle)),
              colors: const [AppColors.primary, Color(0xFF2A3B8F), Color(0xFF3E2E7A)],
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -14,
                top: -14,
                child: Transform.rotate(
                  angle: angle,
                  child: Icon(Icons.auto_awesome_rounded, size: 110, color: Colors.white.withValues(alpha: 0.06)),
                ),
              ),
              child!,
            ],
          ),
        );
      },
    );
  }
}
