import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/recent/recent_home.dart';
import 'benefits_routes.dart';
import 'providers.dart';

/// 청년 혜택 최근 본을 홈 스냅샷으로 읽는다.
RecentHomeSnapshot watchBenefitsRecent(WidgetRef ref, {required String section}) {
  final entries = ref.watch(benefitsRecentViewsProvider);
  return RecentHomeSnapshot(
    active: true,
    count: entries.length,
    section: section,
    route: entries.isEmpty ? null : BenefitsRoutes.base,
    items: [
      for (final entry in entries.take(3))
        RecentHomeItem(title: entry.title, route: BenefitsRoutes.program(entry.id)),
    ],
  );
}