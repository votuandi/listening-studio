import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/dev/components_screen.dart';
import '../features/dev/database_screen.dart';
import '../features/library/library_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/voices/voices_screen.dart';
import 'app_shell.dart';
import 'flavor.dart';

abstract final class AppRoutes {
  static const library = '/library';
  static const voices = '/voices';
  static const settings = '/settings';

  /// Hai trang dưới chỉ có ở flavor dev.
  static const devComponents = '/dev/components';
  static const devDatabase = '/dev/db';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.library,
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
      if (ref.watch(flavorProvider) == Flavor.dev) ...[
        GoRoute(
          path: AppRoutes.devComponents,
          builder: (context, state) => const ComponentsScreen(),
        ),
        GoRoute(
          path: AppRoutes.devDatabase,
          builder: (context, state) => const DatabaseScreen(),
        ),
      ],
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
