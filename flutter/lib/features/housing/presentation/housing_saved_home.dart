import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/saved_home.dart';
import '../../../core/tracking/application_record.dart';
import 'housing_routes.dart';
import 'providers.dart';

/// 임대주택 관심 id 목록을 홈 스냅샷으로 읽는다.
SavedHomeSnapshot watchHousingSaved(WidgetRef ref, {required String section}) {
  final async = ref.watch(savedNoticesProvider);
  if (async.isLoading) return const SavedHomeSnapshot(active: true, loading: true);
  if (async.hasError) return const SavedHomeSnapshot(active: true, failed: true);
  final ids = async.requireValue;
  final count = ids.length;
  return SavedHomeSnapshot(
    active: true,
    count: count,
    waitingCount: waitingResultCount(ids, ref.watch(housingApplicationsProvider)),
    section: section,
    route: count > 0 ? HousingRoutes.saved : null,
  );
}
