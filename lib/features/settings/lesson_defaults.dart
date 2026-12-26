import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/lesson_settings.dart';

/// Nhịp đọc của bài mới, trong Cài đặt chung (US-36).
final lessonDefaultsProvider = StreamProvider.autoDispose<LessonSettings>(
  (ref) => ref.watch(appSettingsRepositoryProvider).watchLessonDefaults(),
  retry: (_, _) => null,
);
