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
import '../domain/benefit_filters.dart';
import '../domain/benefit_meta.dart';
import '../domain/benefit_program.dart';
import '../domain/program_list_state.dart';
import '../benefits_container.dart';

/// 청년 혜택 **유일한 조립 Provider**. data·use case 는 [BenefitsContainer] 에만 있다.
final benefitsContainerProvider = Provider<BenefitsContainer>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cipher = ref.watch(fieldCipherProvider);
  if (ref.watch(localDataModeProvider)) {
    return BenefitsContainer.local(prefs: prefs, cipher: cipher);
  }
  return BenefitsContainer.live(
    apiClient: ref.watch(apiClientProvider),
    prefs: prefs,
    cipher: cipher,
  );
});

BenefitsContainer _container(Ref ref) => ref.watch(benefitsContainerProvider);

final benefitsMetaProvider = FutureProvider<BenefitMeta>((ref) => _container(ref).loadBenefitMeta());

/// 지원자 프로필 입력값과 저장 상태(Riverpod).
class ProfileNotifier extends Notifier<ApplicantProfile> {
  bool _edited = false;

  @override
  ApplicantProfile build() {
    final store = ref.read(benefitsContainerProvider).profileLocalStore;
    if (!store.isLoaded) {
      ref.read(benefitsContainerProvider).loadProfile().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  Future<void> save(ApplicantProfile profile) async {
    _edited = true;
    state = profile;
    await ref.read(benefitsContainerProvider).saveProfile(profile);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ApplicantProfile>(ProfileNotifier.new);

/// Filters 상태를 갱신하는 Riverpod Notifier.
class FiltersNotifier extends Notifier<BenefitFilters> {
  @override
  BenefitFilters build() => BenefitFilters.initial;

  void apply(BenefitFilters filters) => state = filters;

  void setVerdicts(Set<String> verdicts) => state = state.copyWith(verdicts: verdicts);

  void setSort(String sort) => state = state.copyWith(sort: sort);

  void reset() => state = BenefitFilters.initial.copyWith(verdicts: state.verdicts, sort: state.sort);
}

final filtersProvider = NotifierProvider<FiltersNotifier, BenefitFilters>(FiltersNotifier.new);

/// 목록 필터·페이지·검색 세대를 관리하는 Riverpod 컨트롤러.
class ProgramListController extends AsyncNotifier<ProgramListState> {
  @override
  Future<ProgramListState> build() async {
    final list = _container(ref).paginatedProgramList;
    return list.loadFirstPage(
      filters: ref.watch(filtersProvider),
      profile: ref.watch(profileProvider),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    final list = ref.read(benefitsContainerProvider).paginatedProgramList;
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

final programListProvider = AsyncNotifierProvider<ProgramListController, ProgramListState>(ProgramListController.new);

final programDetailProvider = FutureProvider.family<ProgramDetail, String>((ref, id) {
  final profile = ref.watch(profileProvider);
  return _container(ref).getProgramDetail(id, profile: profile);
});

/// SavedPrograms 상태를 갱신하는 Riverpod Notifier.
class SavedProgramsNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final mode = ref.watch(authModeProvider);
    return _container(ref).resolveSavedProgramIds(isMember: mode.isMember);
  }

  Future<String?> toggle(String id) async {
    final ids = [...(state.value ?? await future)];
    final mode = ref.read(authModeProvider);
    final result = await ref.read(benefitsContainerProvider).toggleSavedProgram(
      id: id,
      isMember: mode.isMember,
      currentIds: ids,
    );
    if (result.error != null) return result.error;
    if (!result.ids!.contains(id)) await ref.read(benefitsApplicationsProvider.notifier).forget(id);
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
    await ref.read(benefitsContainerProvider).savedProgramLocalStore.replace(kept);
    for (final id in gone) {
      await ref.read(benefitsApplicationsProvider.notifier).forget(id);
    }
    if (ref.mounted) state = AsyncData(kept);
  }
}

final savedProgramsProvider = AsyncNotifierProvider<SavedProgramsNotifier, List<String>>(SavedProgramsNotifier.new);

/// 관심 정책의 신청 기록. 이 기기에만 둔다.
class BenefitsApplicationsNotifier extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(benefitsContainerProvider).applicationStore;
}

final benefitsApplicationsProvider = NotifierProvider<BenefitsApplicationsNotifier, Map<String, ApplicationRecord>>(
  BenefitsApplicationsNotifier.new,
);

/// 청년 혜택 최근 본. 이 기기에만 둔다.
class BenefitsRecentViewsNotifier extends RecentViewsNotifier {
  @override
  RecentViewsStore get store => ref.read(benefitsContainerProvider).recentViewsStore;
}

final benefitsRecentViewsProvider = NotifierProvider<BenefitsRecentViewsNotifier, List<RecentViewEntry>>(
  BenefitsRecentViewsNotifier.new,
);

final benefitsScheduleProgramsProvider = FutureProvider<({String today, List<ProgramSummary> items})>(
  (ref) => _container(ref).loadSchedulePrograms(profile: ref.watch(profileProvider)),
);

final similarProgramsProvider = FutureProvider.family<List<ProgramSummary>, String>((ref, id) async {
  final detail = await ref.watch(programDetailProvider(id).future);
  return _container(ref).loadSimilarPrograms(
    excludeId: id,
    categoryId: detail.summary.categoryId,
    profile: ref.watch(profileProvider),
  );
});

final savedProgramListProvider = FutureProvider<SavedProgramList>((ref) async {
  final ids = await ref.watch(savedProgramsProvider.future);
  final list = await _container(ref).loadSavedProgramSummaries(
    ids: ids,
    profile: ref.watch(profileProvider),
    isMember: ref.watch(authModeProvider).isMember,
  );
  if (list.missingIds.isNotEmpty) {
    // ignore: discarded_futures
    Future.microtask(() {
      if (ref.mounted) return ref.read(savedProgramsProvider.notifier).dropMissing(list.missingIds);
    });
  }
  return list;
});

String errorMessage(Object error) {
  if (error is ApiException) return apiExceptionUserMessage(error);
  return benefitsErrorMessage(error);
}
