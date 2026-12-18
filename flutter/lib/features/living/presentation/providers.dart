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
import '../domain/checklist_progress.dart';
import '../domain/failures.dart';
import '../domain/living_filters.dart';
import '../domain/living_meta.dart';
import '../domain/living_guide.dart';
import '../domain/guide_list_state.dart';
import '../living_container.dart';

/// 이사·생활 **유일한 조립 Provider**. data·use case 는 [LivingContainer] 에만 있다.
final livingContainerProvider = Provider<LivingContainer>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cipher = ref.watch(fieldCipherProvider);
  if (ref.watch(localDataModeProvider)) {
    return LivingContainer.local(prefs: prefs, cipher: cipher);
  }
  return LivingContainer.live(
    apiClient: ref.watch(apiClientProvider),
    prefs: prefs,
    cipher: cipher,
  );
});

LivingContainer _container(Ref ref) => ref.watch(livingContainerProvider);

final livingMetaProvider = FutureProvider<LivingMeta>((ref) => _container(ref).loadLivingMeta());

/// 지원자 프로필 입력값과 저장 상태(Riverpod).
class ProfileNotifier extends Notifier<ApplicantProfile> {
  bool _edited = false;

  @override
  ApplicantProfile build() {
    final store = ref.read(livingContainerProvider).profileLocalStore;
    if (!store.isLoaded) {
      ref.read(livingContainerProvider).loadProfile().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  Future<void> save(ApplicantProfile profile) async {
    _edited = true;
    state = profile;
    await ref.read(livingContainerProvider).saveProfile(profile);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ApplicantProfile>(ProfileNotifier.new);

/// Filters 상태를 갱신하는 Riverpod Notifier.
class FiltersNotifier extends Notifier<LivingFilters> {
  @override
  LivingFilters build() => LivingFilters.initial;

  void apply(LivingFilters filters) => state = filters;

  void setSort(String sort) => state = state.copyWith(sort: sort);

  void setVerdicts(Set<String> verdicts) => state = state.copyWith(verdicts: verdicts);

  void reset() => state = LivingFilters.initial.copyWith(verdicts: state.verdicts, sort: state.sort);
}

final filtersProvider = NotifierProvider<FiltersNotifier, LivingFilters>(FiltersNotifier.new);

/// 목록 필터·페이지·검색 세대를 관리하는 Riverpod 컨트롤러.
class GuideListController extends AsyncNotifier<GuideListState> {
  @override
  Future<GuideListState> build() async {
    final list = _container(ref).paginatedGuideList;
    return list.loadFirstPage(
      filters: ref.watch(filtersProvider),
      profile: ref.watch(profileProvider),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    final list = ref.read(livingContainerProvider).paginatedGuideList;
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

final guideListProvider = AsyncNotifierProvider<GuideListController, GuideListState>(GuideListController.new);

final guideDetailProvider = FutureProvider.family<GuideDetail, String>((ref, id) {
  final profile = ref.watch(profileProvider);
  return _container(ref).getGuideDetail(id, profile: profile);
});

final similarGuidesProvider = FutureProvider.family<List<GuideSummary>, String>((ref, id) async {
  final detail = await ref.watch(guideDetailProvider(id).future);
  return _container(ref).loadSimilarGuides(
    excludeId: id,
    procedureTypeId: detail.summary.procedureTypeId,
    profile: ref.watch(profileProvider),
  );
});

/// SavedGuides 상태를 갱신하는 Riverpod Notifier.
class SavedGuidesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final mode = ref.watch(authModeProvider);
    return _container(ref).resolveSavedGuideIds(isMember: mode.isMember);
  }

  Future<String?> toggle(String id) async {
    final ids = [...(state.value ?? await future)];
    final mode = ref.read(authModeProvider);
    final result = await ref.read(livingContainerProvider).toggleSavedGuide(
      id: id,
      isMember: mode.isMember,
      currentIds: ids,
    );
    if (result.error != null) return result.error;
    if (!result.ids!.contains(id)) await ref.read(livingApplicationsProvider.notifier).forget(id);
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
    await ref.read(livingContainerProvider).savedGuideLocalStore.replace(kept);
    for (final id in gone) {
      await ref.read(livingApplicationsProvider.notifier).forget(id);
    }
    if (ref.mounted) state = AsyncData(kept);
  }
}

final savedGuidesProvider = AsyncNotifierProvider<SavedGuidesNotifier, List<String>>(SavedGuidesNotifier.new);

/// 관심 생활 안내의 신청 기록. 이 기기에만 둔다.
class LivingApplicationsNotifier extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(livingContainerProvider).applicationStore;
}

final livingApplicationsProvider = NotifierProvider<LivingApplicationsNotifier, Map<String, ApplicationRecord>>(
  LivingApplicationsNotifier.new,
);

/// 이사·생활 최근 본. 이 기기에만 둔다.
class LivingRecentViewsNotifier extends RecentViewsNotifier {
  @override
  RecentViewsStore get store => ref.read(livingContainerProvider).recentViewsStore;
}

final livingRecentViewsProvider = NotifierProvider<LivingRecentViewsNotifier, List<RecentViewEntry>>(
  LivingRecentViewsNotifier.new,
);

/// 가이드별 체크리스트 진행. 이 기기에만 둔다.
class ChecklistProgressNotifier extends Notifier<Map<String, ChecklistProgress>> {
  bool _edited = false;

  @override
  Map<String, ChecklistProgress> build() {
    final store = ref.read(livingContainerProvider).checklistProgressStore;
    if (!store.isLoaded) {
      store.load().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  /// [order] 단계를 체크하거나 푼다. [total] 은 지금 보이는 단계 수.
  Future<void> toggle(String guideId, int order, {required int total}) async {
    final next = (state[guideId] ?? ChecklistProgress.empty).toggle(order, total: total);
    await _write(guideId, next);
  }

  /// 가이드 체크를 모두 푼다.
  Future<void> reset(String guideId) async {
    if (!state.containsKey(guideId)) return;
    await _write(guideId, null);
  }

  Future<void> _write(String guideId, ChecklistProgress? progress) async {
    _edited = true;
    final store = ref.read(livingContainerProvider).checklistProgressStore;
    state = {
      for (final entry in state.entries)
        if (entry.key != guideId) entry.key: entry.value,
      if (progress != null && !progress.isEmpty) guideId: progress,
    };
    await store.put(guideId, progress);
    if (ref.mounted) state = store.current;
  }
}

final checklistProgressProvider = NotifierProvider<ChecklistProgressNotifier, Map<String, ChecklistProgress>>(
  ChecklistProgressNotifier.new,
);

final livingScheduleGuidesProvider = FutureProvider<({String today, List<GuideSummary> items})>(
  (ref) => _container(ref).loadScheduleGuides(profile: ref.watch(profileProvider)),
);

final savedGuideListProvider = FutureProvider<SavedGuideList>((ref) async {
  final ids = await ref.watch(savedGuidesProvider.future);
  final list = await _container(ref).loadSavedGuideSummaries(
    ids: ids,
    profile: ref.watch(profileProvider),
    isMember: ref.watch(authModeProvider).isMember,
  );
  if (list.missingIds.isNotEmpty) {
    // ignore: discarded_futures
    Future.microtask(() {
      if (ref.mounted) return ref.read(savedGuidesProvider.notifier).dropMissing(list.missingIds);
    });
  }
  return list;
});

String errorMessage(Object error) {
  if (error is ApiException) return apiExceptionUserMessage(error);
  return livingErrorMessage(error);
}