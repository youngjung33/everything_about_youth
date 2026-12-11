import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/recent/recent_home.dart';
import 'living_routes.dart';
import 'providers.dart';

/// 이사·생활 최근 본을 홈 스냅샷으로 읽는다.
RecentHomeSnapshot watchLivingRecent(WidgetRef ref, {required String section}) {
  final entries = ref.watch(livingRecentViewsProvider);
  return RecentHomeSnapshot(
    active: true,
    count: entries.length,
    section: section,
    route: entries.isEmpty ? null : LivingRoutes.base,
    items: [
      for (final entry in entries.take(3))
        RecentHomeItem(title: entry.title, route: LivingRoutes.guide(entry.id)),
    ],
  );
}