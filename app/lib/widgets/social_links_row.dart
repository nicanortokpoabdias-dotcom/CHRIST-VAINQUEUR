import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import 'fade_slide_in.dart';
import 'pressable_scale.dart';

class SocialLinksRow extends StatelessWidget {
  const SocialLinksRow({super.key});

  static const _links = [
    (
      label: 'YouTube',
      icon: Icons.play_arrow_rounded,
      color: Color(0xFFFF0000),
      badge: true,
      url: 'https://www.youtube.com/@christvainqueur3138',
    ),
    (
      label: 'TikTok',
      icon: Icons.music_note_rounded,
      color: Color(0xFF111111),
      badge: true,
      url: 'https://tiktok.com/@christvainqueurofficiel1',
    ),
    (
      label: 'Facebook',
      icon: Icons.facebook,
      color: Color(0xFF1877F2),
      badge: false,
      url: 'https://www.facebook.com/share/1LbA7XqV4W/',
    ),
  ];

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          for (var i = 0; i < _links.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FadeSlideIn(
                  delay: Duration(milliseconds: 120 + 90 * i),
                  child: PressableScale(
                    haptic: true,
                    onTap: () => _open(_links[i].url),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: Colors.grey.withValues(alpha: 0.18)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _links[i].badge
                              ? Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(color: _links[i].color, shape: BoxShape.circle),
                                  child: Icon(_links[i].icon, color: Colors.white, size: 19),
                                )
                              : Icon(_links[i].icon, color: _links[i].color, size: 30),
                          const SizedBox(height: 6),
                          Text(
                            _links[i].label,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
