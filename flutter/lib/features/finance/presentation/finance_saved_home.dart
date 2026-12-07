import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/saved_home.dart';
import 'finance_routes.dart';
import 'providers.dart';

/// 주거·자금 관심 id 목록을 홈 스냅샷으로 읽는다.
SavedHomeSnapshot watchFinanceSaved(WidgetRef ref, {required String section}) {
  final async = ref.watch(savedSchemesProvider);
  if (async.isLoading) return const SavedHomeSnapshot(active: true, loading: true);
  if (async.hasError) return const SavedHomeSnapshot(active: true, failed: true);
  final count = async.requireValue.length;
  return SavedHomeSnapshot(
    active: true,
    count: count,
    section: section,
    route: count > 0 ? FinanceRoutes.saved : null,
  );
}
