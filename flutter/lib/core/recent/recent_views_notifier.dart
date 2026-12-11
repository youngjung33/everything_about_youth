import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'recent_views_store.dart';

/// 서비스별 최근 본 목록. 서브클래스가 [store] 만 넘긴다.
abstract class RecentViewsNotifier extends Notifier<List<RecentViewEntry>> {
  RecentViewsStore get store;

  @override
  List<RecentViewEntry> build() {
    final current = store.current;
    if (store.isLoaded) return current;
    // ignore: discarded_futures
    Future.microtask(() async {
      final loaded = await store.load();
      if (!ref.mounted) return;
      state = loaded;
    });
    return current;
  }

  /// 상세를 열었을 때 부른다.
  Future<void> touch(String id, String title) async {
    await store.touch(id, title);
    if (ref.mounted) state = store.current;
  }
}
