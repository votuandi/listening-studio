import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import 'onboarding_illustrations.dart';

/// Hai màn giới thiệu; bước thứ ba là màn chọn gói giọng.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _introPages = 2;

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openVoicePacks() => context.go(AppRoutes.onboardingVoicePacks);

  void _showPage(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  void _next() =>
      _page == _introPages - 1 ? _openVoicePacks() : _showPage(_page + 1);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showPage(_page - 1);
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppBackgrounds.of(context).onboarding,
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: AppButton(
                      label: l10n.onboardingSkip,
                      variant: AppButtonVariant.ghost,
                      size: AppButtonSize.medium,
                      onPressed: _openVoicePacks,
                    ),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [
                      _IntroPage(
                        step: 1,
                        illustration: const DialogueIllustration(),
                        title: l10n.onboardingCreateTitle,
                        message: l10n.onboardingCreateMessage,
                      ),
                      _IntroPage(
                        step: 2,
                        illustration: const ExamIllustration(),
                        title: l10n.onboardingExamTitle,
                        message: l10n.onboardingExamMessage,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: AppButton(
                    label: l10n.onboardingNext,
                    size: AppButtonSize.large,
                    onPressed: _next,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.step,
    required this.illustration,
    required this.title,
    required this.message,
  });

  final int step;
  final Widget illustration;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        children: [
          // Hình chỉ để trang trí nên không phóng theo cỡ chữ hệ thống.
          ExcludeSemantics(
            child: MediaQuery.withNoTextScaling(
              child: FittedBox(fit: BoxFit.scaleDown, child: illustration),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _StepDots(step: step),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.step});

  static const _total = 3;

  final int step;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: AppLocalizations.of(context).onboardingStep(step, _total),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          for (var i = 1; i <= _total; i++)
            DecoratedBox(
              decoration: ShapeDecoration(
                color: i == step ? scheme.primary : scheme.outline,
                shape: const StadiumBorder(),
              ),
              child: SizedBox(width: i == step ? 28 : 8, height: 8),
            ),
        ],
      ),
    );
  }
}
