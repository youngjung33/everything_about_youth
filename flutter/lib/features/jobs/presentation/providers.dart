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
import '../domain/jobs_filters.dart';
import '../domain/jobs_meta.dart';
import '../domain/job_posting.dart';
import '../domain/posting_list_state.dart';
import '../jobs_container.dart';

/// 일자리 **유일한 조립 Provider**. data·use case 는 [JobsContainer] 에만 있다.
final jobsContainerProvider = Provider<JobsContainer>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cipher = ref.watch(fieldCipherProvider);
  if (ref.watch(localDataModeProvider)) {
    return JobsContainer.local(prefs: prefs, cipher: cipher);
  }
  return JobsContainer.live(
    apiClient: ref.watch(apiClientProvider),
    prefs: prefs,
    cipher: cipher,
  );
});

JobsContainer _container(Ref ref) => ref.watch(jobsContainerProvider);

final jobsMetaProvider = FutureProvider<JobsMeta>((ref) => _container(ref).loadJobsMeta());

/// 지원자 프로필 입력값과 저장 상태(Riverpod).
class ProfileNotifier extends Notifier<ApplicantProfile> {
  bool _edited = false;

  @override
  ApplicantProfile build() {
    final store = ref.read(jobsContainerProvider).profileLocalStore;
    if (!store.isLoaded) {
      ref.read(jobsContainerProvider).loadProfile().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  Future<void> save(ApplicantProfile profile) async {
    _edited = true;
    state = profile;
    await ref.read(jobsContainerProvider).saveProfile(profile);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ApplicantProfile>(ProfileNotifier.new);

/// Filters 상태를 갱신하는 Riverpod Notifier.
class FiltersNotifier extends Notifier<JobsFilters> {
  @override
  JobsFilters build() => JobsFilters.initial;

  void apply(JobsFilters filters) => state = filters;

  void setVerdicts(Set<String> verdicts) => state = state.copyWith(verdicts: verdicts);

  void setSort(String sort) => state = state.copyWith(sort: sort);

  void reset() => state = JobsFilters.initial.copyWith(verdicts: state.verdicts, sort: state.sort);
}

final filtersProvider = NotifierProvider<FiltersNotifier, JobsFilters>(FiltersNotifier.new);

/// 목록 필터·페이지·검색 세대를 관리하는 Riverpod 컨트롤러.
class PostingListController extends AsyncNotifier<PostingListState> {
  @override
  Future<PostingListState> build() async {
    final list = _container(ref).paginatedPostingList;
    return list.loadFirstPage(
      filters: ref.watch(filtersProvider),
      profile: ref.watch(profileProvider),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    final list = ref.read(jobsContainerProvider).paginatedPostingList;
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

final postingListProvider = AsyncNotifierProvider<PostingListController, PostingListState>(PostingListController.new);

final postingDetailProvider = FutureProvider.family<PostingDetail, String>((ref, id) {
  final profile = ref.watch(profileProvider);
  return _container(ref).getPostingDetail(id, profile: profile);
});

/// SavedPostings 상태를 갱신하는 Riverpod Notifier.
class SavedPostingsNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final mode = ref.watch(authModeProvider);
    return _container(ref).resolveSavedPostingIds(isMember: mode.isMember);
  }

  Future<String?> toggle(String id) async {
    final ids = [...(state.value ?? await future)];
    final mode = ref.read(authModeProvider);
    final result = await ref.read(jobsContainerProvider).toggleSavedPosting(
      id: id,
      isMember: mode.isMember,
      currentIds: ids,
    );
    if (result.error != null) return result.error;
    if (!result.ids!.contains(id)) await ref.read(jobsApplicationsProvider.notifier).forget(id);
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
    await ref.read(jobsContainerProvider).savedPostingLocalStore.replace(kept);
    for (final id in gone) {
      await ref.read(jobsApplicationsProvider.notifier).forget(id);
    }
    if (ref.mounted) state = AsyncData(kept);
  }
}

final savedPostingsProvider = AsyncNotifierProvider<SavedPostingsNotifier, List<String>>(SavedPostingsNotifier.new);

/// 관심 채용 공고의 신청 기록. 이 기기에만 둔다.
class JobsApplicationsNotifier extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(jobsContainerProvider).applicationStore;
}

final jobsApplicationsProvider = NotifierProvider<JobsApplicationsNotifier, Map<String, ApplicationRecord>>(
  JobsApplicationsNotifier.new,
);

/// 일자리 최근 본. 이 기기에만 둔다.
class JobsRecentViewsNotifier extends RecentViewsNotifier {
  @override
  RecentViewsStore get store => ref.read(jobsContainerProvider).recentViewsStore;
}

final jobsRecentViewsProvider = NotifierProvider<JobsRecentViewsNotifier, List<RecentViewEntry>>(
  JobsRecentViewsNotifier.new,
);

final jobsSchedulePostingsProvider = FutureProvider<({String today, List<PostingSummary> items})>(
  (ref) => _container(ref).loadSchedulePostings(profile: ref.watch(profileProvider)),
);

final similarPostingsProvider = FutureProvider.family<List<PostingSummary>, String>((ref, id) async {
  final detail = await ref.watch(postingDetailProvider(id).future);
  return _container(ref).loadSimilarPostings(
    excludeId: id,
    hireTypeId: detail.summary.hireTypeId,
    profile: ref.watch(profileProvider),
  );
});

final savedPostingListProvider = FutureProvider<SavedPostingList>((ref) async {
  final ids = await ref.watch(savedPostingsProvider.future);
  final list = await _container(ref).loadSavedPostingSummaries(
    ids: ids,
    profile: ref.watch(profileProvider),
    isMember: ref.watch(authModeProvider).isMember,
  );
  if (list.missingIds.isNotEmpty) {
    // ignore: discarded_futures
    Future.microtask(() {
      if (ref.mounted) return ref.read(savedPostingsProvider.notifier).dropMissing(list.missingIds);
    });
  }
  return list;
});

String errorMessage(Object error) {
  if (error is ApiException) return apiExceptionUserMessage(error);
  return jobsErrorMessage(error);
}
