import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/saved_home.dart';
import '../../../core/tracking/application_record.dart';
import 'living_routes.dart';
import 'providers.dart';

/// 이사·생활 관심 id 목록을 홈 스냅샷으로 읽는다.
SavedHomeSnapshot watchLivingSaved(WidgetRef ref, {required String section}) {
  final async = ref.watch(savedGuidesProvider);
  if (async.isLoading) return const SavedHomeSnapshot(active: true, loading: true);
  if (async.hasError) return const SavedHomeSnapshot(active: true, failed: true);
  final ids = async.requireValue;
  final count = ids.length;
  return SavedHomeSnapshot(
    active: true,
    count: count,
    waitingCount: waitingResultCount(ids, ref.watch(livingApplicationsProvider)),
    section: section,
    route: count > 0 ? LivingRoutes.saved : null,
  );
}
