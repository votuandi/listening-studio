import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/voice_pack_status.dart';
import '../features/dev/components_screen.dart';
import '../features/dev/database_screen.dart';
import '../features/dev/text_prep_screen.dart';
import '../features/dev/tts_screen.dart';
import '../features/dictionary/dictionary_screen.dart';
import '../features/editor/editor_screen.dart';
import '../features/library/library_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/player/player_screen.dart';
import '../features/render/render_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/voice_packs/manage_voice_packs_screen.dart';
import '../features/voice_packs/voice_pack_screen.dart';
import '../features/voices/voices_screen.dart';
import 'app_shell.dart';
import 'flavor.dart';
import 'ui_preferences.dart';

abstract final class AppRoutes {
  static const library = '/library';
  static const voices = '/voices';
  static const settings = '/settings';

  /// Giới thiệu lần đầu; màn chọn gói mở tiếp từ đây là bước cuối của nó.
  static const onboarding = '/onboarding';
  static const onboardingVoicePacks = '/onboarding/voice-packs';

  /// Màn chọn gói mở lại từ Thư viện.
  static const voicePacks = '/voice-packs';

  /// Quản lý gói đã tải, mở từ Cài đặt.
  static const manageVoicePacks = '/settings/voice-packs';

  /// Từ điển phát âm, mở từ Cài đặt.
  static const dictionary = '/settings/dictionary';

  /// Màn soạn của một bài; [isNew] thì đặt con trỏ sẵn để gõ.
  static String editor(int projectId, {bool isNew = false}) =>
      '/projects/$projectId${isNew ? '?$_newProject' : ''}';
  static const _newProject = 'new';

  /// Màn tiến trình tạo bài nghe của một bài.
  static String render(int projectId) => '/projects/$projectId/render';

  /// Nghe bài đã tạo.
  static String player(int projectId) => '/projects/$projectId/player';

  /// Bốn trang dưới chỉ có ở flavor dev.
  static const devComponents = '/dev/components';
  static const devDatabase = '/dev/db';
  static const devTts = '/dev/tts';
  static const devTextPrep = '/dev/textprep';
}

/// Giới thiệu hiện khi máy chưa có gói giọng và giáo viên chưa bấm "Để sau";
/// lần mở đầu tiên luôn thoả cả hai.
final showOnboardingProvider = Provider<bool>(
  (ref) =>
      ref.watch(activeVoicePackProvider) == null &&
      !ref.watch(uiPreferencesProvider).voicePackPostponed,
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    // Chỉ xét lúc mở app: tải xong hay bấm "Để sau" không được dựng lại router.
    initialLocation: ref.read(showOnboardingProvider)
        ? AppRoutes.onboarding
        : AppRoutes.library,
    // Đường dẫn không tồn tại thì về Thư viện thay cho trang lỗi tiếng Anh.
    onException: (context, state, router) => router.go(AppRoutes.library),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.library,
                builder: (context, state) => const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.voices,
                builder: (context, state) => const VoicesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
        routes: [
          GoRoute(
            path: 'voice-packs',
            builder: (context, state) =>
                const VoicePackScreen(isOnboarding: true),
          ),
        ],
      ),
      _projectRoute(
        '/projects/:id',
        (projectId, state) => EditorScreen(
          projectId: projectId,
          isNew: state.uri.queryParameters.containsKey(AppRoutes._newProject),
        ),
      ),
      _projectRoute(
        '/projects/:id/render',
        (projectId, _) => RenderScreen(projectId),
      ),
      _projectRoute(
        '/projects/:id/player',
        (projectId, _) => PlayerScreen(projectId),
      ),
      GoRoute(
        path: AppRoutes.voicePacks,
        builder: (context, state) => const VoicePackScreen(),
      ),
      GoRoute(
        path: AppRoutes.manageVoicePacks,
        builder: (context, state) => const ManageVoicePacksScreen(),
      ),
      GoRoute(
        path: AppRoutes.dictionary,
        builder: (context, state) => const DictionaryScreen(),
      ),
      if (ref.watch(flavorProvider) == Flavor.dev) ...[
        GoRoute(
          path: AppRoutes.devComponents,
          builder: (context, state) => const ComponentsScreen(),
        ),
        GoRoute(
          path: AppRoutes.devDatabase,
          builder: (context, state) => const DatabaseScreen(),
        ),
        GoRoute(
          path: AppRoutes.devTts,
          builder: (context, state) => const TtsScreen(),
        ),
        GoRoute(
          path: AppRoutes.devTextPrep,
          builder: (context, state) => const TextPrepScreen(),
        ),
      ],
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Màn của một bài. Id hỏng thì về Thư viện như đường dẫn không tồn tại.
GoRoute _projectRoute(
  String path,
  Widget Function(int projectId, GoRouterState state) builder,
) => GoRoute(
  path: path,
  redirect: (context, state) =>
      int.tryParse(state.pathParameters['id']!) == null
      ? AppRoutes.library
      : null,
  builder: (context, state) =>
      builder(int.parse(state.pathParameters['id']!), state),
);
