import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/voice_pack_status.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../domain/vietnamese_text.dart';

/// Mọi bài, mới sửa nằm trước. Lỗi thì màn hình có nút thử lại.
final projectSummariesProvider =
    StreamProvider.autoDispose<List<ProjectSummary>>(
      (ref) => ref
          .watch(projectRepositoryProvider)
          .watchAll(activeModelId: ref.watch(activeVoicePackProvider)?.modelId),
      retry: (_, _) => null,
    );

/// Đổi mỗi phút để nhãn "Sửa 5 phút trước" không bị cũ khi màn đang mở.
final minuteTickProvider = Provider.autoDispose<DateTime>((ref) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return DateTime.now();
});

enum LibrarySort { recentlyEdited, title, recentlyCreated }

/// Từ khoá, loại bài và thứ tự đang chọn ở Thư viện.
class LibraryFilter {
  const LibraryFilter({
    this.query = '',
    this.type,
    this.sort = LibrarySort.recentlyEdited,
  });

  final String query;

  /// Null là mọi loại.
  final ProjectType? type;
  final LibrarySort sort;

  /// [items] phải xếp sẵn mới sửa nằm trước.
  List<ProjectSummary> apply(List<ProjectSummary> items) {
    final needle = foldVietnamese(query.trim());
    final shown = [
      for (final item in items)
        if ((type == null || item.project.type == type) &&
            foldVietnamese(item.project.title).contains(needle))
          item,
    ];
    switch (sort) {
      case LibrarySort.recentlyEdited:
        break;
      case LibrarySort.title:
        shown.sort((a, b) {
          final order = compareVietnamese(a.project.title, b.project.title);
          return order != 0 ? order : b.project.id.compareTo(a.project.id);
        });
      case LibrarySort.recentlyCreated:
        shown.sort((a, b) {
          final order = b.project.createdAt.compareTo(a.project.createdAt);
          return order != 0 ? order : b.project.id.compareTo(a.project.id);
        });
    }
    return shown;
  }
}

class LibraryFilterController extends Notifier<LibraryFilter> {
  @override
  LibraryFilter build() => const LibraryFilter();

  void search(String query) =>
      state = LibraryFilter(query: query, type: state.type, sort: state.sort);

  void showType(ProjectType? type) =>
      state = LibraryFilter(query: state.query, type: type, sort: state.sort);

  void sortBy(LibrarySort sort) =>
      state = LibraryFilter(query: state.query, type: state.type, sort: sort);

  /// Bỏ từ khoá và loại đang lọc nếu chúng che mất bài mới thuộc [type].
  void reveal(ProjectType type) => state = LibraryFilter(
    type: state.type == type ? type : null,
    sort: state.sort,
  );
}

final libraryFilterProvider =
    NotifierProvider<LibraryFilterController, LibraryFilter>(
      LibraryFilterController.new,
    );
