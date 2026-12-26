import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/character.dart';
import '../../domain/segment.dart';

/// Nhân vật của một bài, theo thứ tự trên dải chip.
final projectCharactersProvider = StreamProvider.autoDispose
    .family<List<Character>, int>(
      (ref, projectId) =>
          ref.watch(characterRepositoryProvider).watchByProject(projectId),
      retry: (_, _) => null,
    );

/// Lượt thoại của một bài, theo thứ tự đọc.
final projectTurnsProvider = StreamProvider.autoDispose
    .family<List<Segment>, int>(
      (ref, projectId) =>
          ref.watch(segmentRepositoryProvider).watchByProject(projectId),
      retry: (_, _) => null,
    );
