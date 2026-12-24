import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/flavor.dart';

/// Màn đầu tiên, còn trống. US-04 thêm điều hướng, US-11 thêm danh sách bài.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(ref.watch(flavorProvider).appName)),
    );
  }
}
