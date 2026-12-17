import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/mini_player_bar.dart';
import '../widgets/modern_bottom_nav.dart';
import 'audio_screen.dart';
import 'events_screen.dart';
import 'home_screen.dart';
import 'videos_screen.dart';

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  final _controller = PageController();
  int _index = 0;

  static const _screens = [HomeScreen(), EventsScreen(), AudioScreen(), VideosScreen()];

  static const _items = [
    NavItem(Icons.newspaper_outlined, Icons.newspaper, 'Actualités'),
    NavItem(Icons.calendar_month_outlined, Icons.calendar_month, 'Programme'),
    NavItem(Icons.headphones_outlined, Icons.headphones, 'Prières'),
    NavItem(Icons.play_circle_outline_rounded, Icons.play_circle_rounded, 'Vidéos'),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
    _controller.animateToPage(
      i,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: PageView(
        controller: _controller,
        physics: const BouncingScrollPhysics(),
        onPageChanged: (i) {
          if (i != _index) setState(() => _index = i);
        },
        children: [
          for (var i = 0; i < _screens.length; i++)
            _TabPage(controller: _controller, index: i, child: _screens[i]),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayerBar(),
          ModernBottomNav(
            index: _index,
            items: _items,
            onTap: _select,
          ),
        ],
      ),
    );
  }
}

/// Garde chaque onglet en vie (position de défilement, données déjà chargées)
/// et l'anime pendant le glissement : l'onglet qui s'éloigne rétrécit et
/// s'estompe légèrement, celui qui arrive grandit en fondu.
class _TabPage extends StatefulWidget {
  const _TabPage({required this.controller, required this.index, required this.child});

  final PageController controller;
  final int index;
  final Widget child;

  @override
  State<_TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<_TabPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedBuilder(
      animation: widget.controller,
      child: widget.child,
      builder: (context, child) {
        final page = widget.controller.hasClients ? widget.controller.page : null;
        final distance = page == null ? 0.0 : (page - widget.index).abs().clamp(0.0, 1.0);
        return Opacity(
          opacity: 1 - 0.4 * distance,
          child: Transform.scale(scale: 1 - 0.05 * distance, child: child),
        );
      },
    );
  }
}
