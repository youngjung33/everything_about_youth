import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/recent/recent_home.dart';
import 'housing_routes.dart';
import 'providers.dart';

/// 임대주택 최근 본을 홈 스냅샷으로 읽는다.
RecentHomeSnapshot watchHousingRecent(WidgetRef ref, {required String section}) {
  final entries = ref.watch(housingRecentViewsProvider);
  return RecentHomeSnapshot(
    active: true,
    count: entries.length,
    section: section,
    route: entries.isEmpty ? null : HousingRoutes.base,
    items: [
      for (final entry in entries.take(3))
        RecentHomeItem(title: entry.title, route: HousingRoutes.notice(entry.id)),
    ],
  );
}
