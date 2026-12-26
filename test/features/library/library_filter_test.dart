import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/features/library/library_controller.dart';

ProjectSummary _summary(
  int id,
  String title, {
  ProjectType type = ProjectType.passage,
  int createdDay = 1,
}) => ProjectSummary(
  project: Project(
    id: id,
    title: title,
    type: type,
    accent: ProjectAccent.us,
    settingsJson: '{}',
    createdAt: DateTime(2026, 12, createdDay),
    updatedAt: DateTime(2026, 12, 20),
  ),
  characterCount: 0,
  wordCount: 0,
);

void main() {
  // Thứ tự có sẵn là mới sửa.
  final items = [
    _summary(3, 'Unit 5 – Hotel', type: ProjectType.dialogue, createdDay: 2),
    _summary(1, 'Đồng hồ', createdDay: 3),
    _summary(4, 'Chợ sáng', createdDay: 3),
    _summary(2, 'UNIT 5 đọc hiểu'),
  ];
  List<int> ids(LibraryFilter filter) => [
    for (final item in filter.apply(items)) item.project.id,
  ];

  test('tìm không phân biệt hoa thường và cách mã hoá dấu', () {
    expect(ids(const LibraryFilter(query: 'unit 5')), [3, 2]);
    expect(ids(const LibraryFilter(query: '  Unit 5  ')), [3, 2]);
    expect(ids(const LibraryFilter(query: 'ĐỒNG')), [1]);
    expect(ids(const LibraryFilter(query: 'cho\u031B\u0323')), [4]);
    expect(ids(const LibraryFilter(query: 'unit 6')), isEmpty);
    // Ký tự đặc biệt của LIKE và regex chỉ là chữ thường.
    expect(ids(const LibraryFilter(query: '%')), isEmpty);
    expect(ids(const LibraryFilter(query: '.*')), isEmpty);
    expect(ids(const LibraryFilter(query: '   ')), [3, 1, 4, 2]);
  });

  test('loại bài kết hợp với từ khoá', () {
    expect(ids(const LibraryFilter(type: ProjectType.passage)), [1, 4, 2]);
    expect(
      ids(const LibraryFilter(type: ProjectType.dialogue, query: 'unit')),
      [3],
    );
  });

  test('ba thứ tự', () {
    expect(ids(const LibraryFilter()), [3, 1, 4, 2]);
    expect(ids(const LibraryFilter(sort: LibrarySort.title)), [4, 1, 2, 3]);
    // Cùng ngày tạo thì id lớn hơn là bài mới hơn.
    expect(ids(const LibraryFilter(sort: LibrarySort.recentlyCreated)), [
      4,
      1,
      3,
      2,
    ]);
  });
}
