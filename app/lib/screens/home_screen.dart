import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin/admin_gate.dart';
import '../models/daily_verse.dart';
import '../models/news_article.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/news_card.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/social_links_row.dart';
import '../widgets/verse_banner.dart';
import 'news_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _logoTaps = 0;
  DateTime? _firstTapAt;

  late final AnimationController _ambient =
      AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  late final Stream<DailyVerse> _verseStream = FirestoreService.instance.watchDailyVerse();
  late final Stream<List<NewsArticle>> _newsStream = FirestoreService.instance.watchNews();

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Bonjour';
    if (hour < 18) return 'Bon après-midi';
    return 'Bonsoir';
  }

  // Geste secret : 5 tapotements sur le logo en moins de 3 secondes ouvrent
  // l'administration (code PIN requis ensuite). Rien n'indique ce geste à
  // l'écran, pour ne pas intriguer les visiteurs de l'app.
  void _onLogoTap() {
    final now = DateTime.now();
    if (_firstTapAt == null || now.difference(_firstTapAt!) > const Duration(seconds: 3)) {
      _firstTapAt = now;
      _logoTaps = 1;
    } else {
      _logoTaps++;
    }
    if (_logoTaps >= 5) {
      _logoTaps = 0;
      _firstTapAt = null;
      openAdmin(context);
    }
  }

  Widget _header() {
    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, child) {
        final wave = 0.5 + 0.5 * math.sin(_ambient.value * 2 * math.pi);
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + 0.7 * wave, -1),
              end: Alignment(1 - 0.7 * wave, 1),
              colors: const [AppColors.primary, Color(0xFF2A3B8F), Color(0xFF3E2E7A)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: 28,
                top: 46 + 8 * wave,
                child: Icon(Icons.auto_awesome_rounded, size: 20, color: AppColors.gold.withValues(alpha: 0.45)),
              ),
              Positioned(
                right: 74,
                top: 92 - 6 * wave,
                child: Icon(Icons.auto_awesome_rounded, size: 12, color: Colors.white.withValues(alpha: 0.3)),
              ),
              child!,
            ],
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onLogoTap,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.5, end: 1.0),
                duration: const Duration(milliseconds: 800),
                curve: Curves.elasticOut,
                builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                child: const AppLogo(size: 56),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 750),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(offset: Offset(0, 14 * (1 - value)), child: child),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _greeting,
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                    const Text(
                      'Christ Vainqueur',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const Text(
                      'CENTRE DE PRIÈRE',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: 132,
            backgroundColor: AppColors.primary,
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: _header(),
            ),
          ),
          SliverToBoxAdapter(
            child: StreamBuilder<DailyVerse>(
              stream: _verseStream,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
                    child: SizedBox(height: 150, child: SizedBox.expand(child: ShimmerBox(radius: AppRadius.lg))),
                  );
                }
                return FadeSlideIn(child: VerseBanner(verse: snapshot.data!));
              },
            ),
          ),
          const SliverToBoxAdapter(child: SocialLinksRow()),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Actualités',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          StreamBuilder<List<NewsArticle>>(
            stream: _newsStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(child: SkeletonCardList(count: 2));
              }
              final articles = snapshot.data ?? const [];
              if (articles.isEmpty) {
                return SliverToBoxAdapter(
                  child: FadeSlideIn(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.newspaper_outlined, size: 40, color: Colors.grey[300]),
                            const SizedBox(height: 12),
                            const Text(
                              "Aucune actualité pour le moment.\nRevenez bientôt !",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
              return SliverList.builder(
                itemCount: articles.length,
                itemBuilder: (context, index) {
                  final article = articles[index];
                  return FadeSlideIn(
                    delay: Duration(milliseconds: 60 * index),
                    child: NewsCard(
                      article: article,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => NewsDetailScreen(article: article),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ],
      ),
    );
  }
}
