import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/recent/recent_home.dart';
import 'finance_routes.dart';
import 'providers.dart';

/// 청년 주거·자금 최근 본을 홈 스냅샷으로 읽는다.
RecentHomeSnapshot watchFinanceRecent(WidgetRef ref, {required String section}) {
  final entries = ref.watch(financeRecentViewsProvider);
  return RecentHomeSnapshot(
    active: true,
    count: entries.length,
    section: section,
    route: entries.isEmpty ? null : FinanceRoutes.base,
    items: [
      for (final entry in entries.take(3))
        RecentHomeItem(title: entry.title, route: FinanceRoutes.scheme(entry.id)),
    ],
  );
}