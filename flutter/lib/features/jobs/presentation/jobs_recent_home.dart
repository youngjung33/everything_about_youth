import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/recent/recent_home.dart';
import 'jobs_routes.dart';
import 'providers.dart';

/// 일자리 최근 본을 홈 스냅샷으로 읽는다.
RecentHomeSnapshot watchJobsRecent(WidgetRef ref, {required String section}) {
  final entries = ref.watch(jobsRecentViewsProvider);
  return RecentHomeSnapshot(
    active: true,
    count: entries.length,
    section: section,
    route: entries.isEmpty ? null : JobsRoutes.base,
    items: [
      for (final entry in entries.take(3))
        RecentHomeItem(title: entry.title, route: JobsRoutes.posting(entry.id)),
    ],
  );
}