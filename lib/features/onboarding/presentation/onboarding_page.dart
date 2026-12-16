import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../data/onboarding_store.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;
  bool _saving = false;
  String? _error;

  static const _slides = [
    _OnboardingSlide(
      icon: CupertinoIcons.heart_fill,
      eyebrow: 'LE BIEN SE PARTAGE',
      title: 'Des initiatives près de vous',
      description:
          'Découvrez les campagnes solidaires et les besoins des associations autour de vous.',
      color: AppColors.forest,
    ),
    _OnboardingSlide(
      icon: CupertinoIcons.hand_raised_fill,
      eyebrow: 'ENSEMBLE, PLUS LOIN',
      title: 'Participez à votre rythme',
      description:
          'Contribuez selon vos moyens et vos disponibilités, comme donateur ou bénévole.',
      color: AppColors.green,
    ),
    _OnboardingSlide(
      icon: CupertinoIcons.sparkles,
      eyebrow: 'VOTRE IMPACT, ENSEMBLE',
      title: 'Suivez votre impact',
      description:
          'Suivez concrètement l’impact de vos contributions et des actions solidaires.',
      color: AppColors.gold,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_page < _slides.length - 1) {
      await _controller.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(onboardingStoreProvider).complete();
      if (mounted) context.go('/login');
    } on StateError {
      if (mounted) {
        setState(() => _error = 'La présentation n’a pas pu être enregistrée.');
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Le stockage local est indisponible.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 28),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.heart_fill,
                        color: AppColors.forest,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'waqt al khayr',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.forest,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _saving ? null : () => _finishEarly(),
                        child: const Text('Passer'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _slides.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (context, index) =>
                          _OnboardingSlideView(slide: _slides[index]),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: _page == index ? 24 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: _page == index
                              ? AppColors.forest
                              : AppColors.line,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: 25),
                  FilledButton(
                    onPressed: _saving ? null : _continue,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            _page == _slides.length - 1
                                ? 'Commencer'
                                : 'Continuer',
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _finishEarly() async {
    setState(() => _saving = true);
    try {
      await ref.read(onboardingStoreProvider).complete();
      if (mounted) context.go('/login');
    } on StateError {
      if (mounted) {
        setState(() => _error = 'La présentation n’a pas pu être enregistrée.');
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Le stockage local est indisponible.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.color,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final Color color;
}

class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 460;
        final artSize = compact ? 152.0 : 208.0;
        final iconSize = artSize * 0.63;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: artSize,
              height: artSize,
              decoration: BoxDecoration(
                color: slide.color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: BoxDecoration(
                    color: slide.color,
                    borderRadius: BorderRadius.circular(artSize * 0.2),
                    boxShadow: [
                      BoxShadow(
                        color: slide.color.withValues(alpha: 0.2),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Icon(
                    slide.icon,
                    size: iconSize * 0.41,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 25 : 48),
            Text(
              slide.eyebrow,
              style: const TextStyle(
                color: AppColors.green,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              slide.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 14),
            Text(
              slide.description,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: AppColors.muted),
            ),
          ],
        );
      },
    );
  }
}
