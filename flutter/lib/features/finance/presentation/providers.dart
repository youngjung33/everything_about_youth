import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_user_message.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/recent/recent_views_notifier.dart';
import '../../../core/recent/recent_views_store.dart';
import '../../../core/tracking/application_record.dart';
import '../../../core/tracking/application_tracker_notifier.dart';
import '../../../core/tracking/application_tracker_store.dart';
import '../domain/applicant_profile.dart';
import '../domain/failures.dart';
import '../domain/finance_filters.dart';
import '../domain/finance_meta.dart';
import '../domain/finance_scheme.dart';
import '../domain/scheme_list_state.dart';
import '../finance_container.dart';

/// 청년 주거·자금 **유일한 조립 Provider**. data·use case 는 [FinanceContainer] 에만 있다.
final financeContainerProvider = Provider<FinanceContainer>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cipher = ref.watch(fieldCipherProvider);
  if (ref.watch(localDataModeProvider)) {
    return FinanceContainer.local(prefs: prefs, cipher: cipher);
  }
  return FinanceContainer.live(
    apiClient: ref.watch(apiClientProvider),
    prefs: prefs,
    cipher: cipher,
  );
});

FinanceContainer _container(Ref ref) => ref.watch(financeContainerProvider);

final financeMetaProvider = FutureProvider<FinanceMeta>((ref) => _container(ref).loadFinanceMeta());

/// 지원자 프로필 입력값과 저장 상태(Riverpod).
class ProfileNotifier extends Notifier<ApplicantProfile> {
  bool _edited = false;

  @override
  ApplicantProfile build() {
    final store = ref.read(financeContainerProvider).profileLocalStore;
    if (!store.isLoaded) {
      ref.read(financeContainerProvider).loadProfile().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  Future<void> save(ApplicantProfile profile) async {
    _edited = true;
    state = profile;
    await ref.read(financeContainerProvider).saveProfile(profile);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ApplicantProfile>(ProfileNotifier.new);

/// Filters 상태를 갱신하는 Riverpod Notifier.
class FiltersNotifier extends Notifier<FinanceFilters> {
  @override
  FinanceFilters build() => FinanceFilters.initial;

  void apply(FinanceFilters filters) => state = filters;

  void setVerdicts(Set<String> verdicts) => state = state.copyWith(verdicts: verdicts);

  void setSort(String sort) => state = state.copyWith(sort: sort);

  void reset() => state = FinanceFilters.initial.copyWith(verdicts: state.verdicts, sort: state.sort);
}

final filtersProvider = NotifierProvider<FiltersNotifier, FinanceFilters>(FiltersNotifier.new);

/// 목록 필터·페이지·검색 세대를 관리하는 Riverpod 컨트롤러.
class SchemeListController extends AsyncNotifier<SchemeListState> {
  @override
  Future<SchemeListState> build() async {
    final list = _container(ref).paginatedSchemeList;
    return list.loadFirstPage(
      filters: ref.watch(filtersProvider),
      profile: ref.watch(profileProvider),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    final list = ref.read(financeContainerProvider).paginatedSchemeList;
    final generation = list.queryGeneration;
    state = AsyncData(current.copyWith(loadingMore: true, clearError: true));

    final outcome = await list.loadNextPage(
      capturedGeneration: generation,
      current: current,
      filters: ref.read(filtersProvider),
      profile: ref.read(profileProvider),
    );
    if (outcome.stale) return;
    if (outcome.loadMoreError != null) {
      state = AsyncData(current.copyWith(loadingMore: false, loadMoreError: outcome.loadMoreError));
      return;
    }
    state = AsyncData(outcome.state!);
  }
}

final schemeListProvider = AsyncNotifierProvider<SchemeListController, SchemeListState>(SchemeListController.new);

final schemeDetailProvider = FutureProvider.family<SchemeDetail, String>((ref, id) {
  final profile = ref.watch(profileProvider);
  return _container(ref).getSchemeDetail(id, profile: profile);
});

/// SavedSchemes 상태를 갱신하는 Riverpod Notifier.
class SavedSchemesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final mode = ref.watch(authModeProvider);
    return _container(ref).resolveSavedSchemeIds(isMember: mode.isMember);
  }

  Future<String?> toggle(String id) async {
    final ids = [...(state.value ?? await future)];
    final mode = ref.read(authModeProvider);
    final result = await ref.read(financeContainerProvider).toggleSavedScheme(
      id: id,
      isMember: mode.isMember,
      currentIds: ids,
    );
    if (result.error != null) return result.error;
    if (!result.ids!.contains(id)) await ref.read(financeApplicationsProvider.notifier).forget(id);
    state = AsyncData(result.ids!);
    return null;
  }

  /// 서버에서 내려간 비회원 관심 id 를 기기 목록과 신청 기록에서 뺀다.
  Future<void> dropMissing(List<String> missing) async {
    if (missing.isEmpty || ref.read(authModeProvider).isMember) return;
    final gone = missing.toSet();
    final current = state.value ?? await future;
    final kept = [for (final id in current) if (!gone.contains(id)) id];
    if (kept.length == current.length) return;
    await ref.read(financeContainerProvider).savedSchemeLocalStore.replace(kept);
    for (final id in gone) {
      await ref.read(financeApplicationsProvider.notifier).forget(id);
    }
    if (ref.mounted) state = AsyncData(kept);
  }
}

final savedSchemesProvider = AsyncNotifierProvider<SavedSchemesNotifier, List<String>>(SavedSchemesNotifier.new);

/// 관심 자금 제도의 신청 기록. 이 기기에만 둔다.
class FinanceApplicationsNotifier extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(financeContainerProvider).applicationStore;
}

final financeApplicationsProvider = NotifierProvider<FinanceApplicationsNotifier, Map<String, ApplicationRecord>>(
  FinanceApplicationsNotifier.new,
);

/// 청년 주거·자금 최근 본. 이 기기에만 둔다.
class FinanceRecentViewsNotifier extends RecentViewsNotifier {
  @override
  RecentViewsStore get store => ref.read(financeContainerProvider).recentViewsStore;
}

final financeRecentViewsProvider = NotifierProvider<FinanceRecentViewsNotifier, List<RecentViewEntry>>(
  FinanceRecentViewsNotifier.new,
);

final financeScheduleSchemesProvider = FutureProvider<({String today, List<SchemeSummary> items})>(
  (ref) => _container(ref).loadScheduleSchemes(profile: ref.watch(profileProvider)),
);

final similarSchemesProvider = FutureProvider.family<List<SchemeSummary>, String>((ref, id) async {
  final detail = await ref.watch(schemeDetailProvider(id).future);
  return _container(ref).loadSimilarSchemes(
    excludeId: id,
    productTypeId: detail.summary.productTypeId,
    profile: ref.watch(profileProvider),
  );
});

final savedSchemeListProvider = FutureProvider<SavedSchemeList>((ref) async {
  final ids = await ref.watch(savedSchemesProvider.future);
  final list = await _container(ref).loadSavedSchemeSummaries(
    ids: ids,
    profile: ref.watch(profileProvider),
    isMember: ref.watch(authModeProvider).isMember,
  );
  if (list.missingIds.isNotEmpty) {
    // ignore: discarded_futures
    Future.microtask(() {
      if (ref.mounted) return ref.read(savedSchemesProvider.notifier).dropMissing(list.missingIds);
    });
  }
  return list;
});

String errorMessage(Object error) {
  if (error is ApiException) return apiExceptionUserMessage(error);
  return financeErrorMessage(error);
}
