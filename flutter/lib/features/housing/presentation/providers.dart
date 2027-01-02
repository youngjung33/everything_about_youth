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
import '../domain/housing_filters.dart';
import '../domain/housing_meta.dart';
import '../domain/notice.dart';
import '../domain/notice_list_state.dart';
import '../housing_container.dart';

/// 임대주택 **유일한 조립 Provider**. data·use case 는 [HousingContainer] 에만 있다.
final housingContainerProvider = Provider<HousingContainer>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cipher = ref.watch(fieldCipherProvider);
  if (ref.watch(localDataModeProvider)) {
    return HousingContainer.local(prefs: prefs, cipher: cipher);
  }
  return HousingContainer.live(
    apiClient: ref.watch(apiClientProvider),
    prefs: prefs,
    cipher: cipher,
  );
});

HousingContainer _container(Ref ref) => ref.watch(housingContainerProvider);

/// 뒤에서 새 공고를 받으면 다시 읽는다.
HousingContainer _catalog(Ref ref) {
  final container = _container(ref);
  final sub = container.refreshable?.updates.listen((_) {
    if (ref.mounted) ref.invalidateSelf();
  });
  if (sub != null) ref.onDispose(sub.cancel);
  return container;
}

final housingMetaProvider = FutureProvider<HousingMeta>((ref) => _catalog(ref).loadHousingMeta());

/// 지원자 프로필 입력값과 저장 상태(Riverpod).
class ProfileNotifier extends Notifier<ApplicantProfile> {
  bool _edited = false;

  @override
  ApplicantProfile build() {
    final store = ref.read(housingContainerProvider).profileLocalStore;
    if (!store.isLoaded) {
      ref.read(housingContainerProvider).loadProfile().then((loaded) {
        if (!_edited && ref.mounted) state = loaded;
      });
    }
    return store.current;
  }

  Future<void> save(ApplicantProfile profile) async {
    _edited = true;
    state = profile;
    await ref.read(housingContainerProvider).saveProfile(profile);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ApplicantProfile>(ProfileNotifier.new);

/// Filters 상태를 갱신하는 Riverpod Notifier.
class FiltersNotifier extends Notifier<HousingFilters> {
  @override
  HousingFilters build() => HousingFilters.initial;

  void apply(HousingFilters filters) => state = filters;

  void setVerdicts(Set<String> verdicts) => state = state.copyWith(verdicts: verdicts);

  void setSort(String sort) => state = state.copyWith(sort: sort);

  void reset() => state = HousingFilters.initial.copyWith(verdicts: state.verdicts, sort: state.sort);
}

final filtersProvider = NotifierProvider<FiltersNotifier, HousingFilters>(FiltersNotifier.new);

/// 목록 필터·페이지·검색 세대를 관리하는 Riverpod 컨트롤러.
class NoticeListController extends AsyncNotifier<NoticeListState> {
  @override
  Future<NoticeListState> build() async {
    final list = _catalog(ref).paginatedNoticeList;
    return list.loadFirstPage(
      filters: ref.watch(filtersProvider),
      profile: ref.watch(profileProvider),
    );
  }

  /// 당겨서 새로고침. 로컬 모드는 게시판을 다시 수집한다.
  Future<void> reload() async {
    final catalog = ref.read(housingContainerProvider).refreshable;
    if (catalog != null) {
      await catalog.refresh();
      await Future<void>.delayed(Duration.zero);
    } else {
      ref.invalidateSelf();
    }
    if (ref.mounted) await future;
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    final list = ref.read(housingContainerProvider).paginatedNoticeList;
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

final noticeListProvider = AsyncNotifierProvider<NoticeListController, NoticeListState>(NoticeListController.new);

final noticeDetailProvider = FutureProvider.family<NoticeDetail, String>((ref, id) {
  final profile = ref.watch(profileProvider);
  return _catalog(ref).getNoticeDetail(id, profile: profile);
});

/// SavedNotices 상태를 갱신하는 Riverpod Notifier.
class SavedNoticesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final mode = ref.watch(authModeProvider);
    return _container(ref).resolveSavedNoticeIds(isMember: mode.isMember);
  }

  Future<String?> toggle(String id) async {
    final ids = [...(state.value ?? await future)];
    final mode = ref.read(authModeProvider);
    final result = await ref.read(housingContainerProvider).toggleSavedNotice(
      id: id,
      isMember: mode.isMember,
      currentIds: ids,
    );
    if (result.error != null) return result.error;
    if (!result.ids!.contains(id)) await ref.read(housingApplicationsProvider.notifier).forget(id);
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
    await ref.read(housingContainerProvider).savedNoticeLocalStore.replace(kept);
    for (final id in gone) {
      await ref.read(housingApplicationsProvider.notifier).forget(id);
    }
    if (ref.mounted) state = AsyncData(kept);
  }
}

final savedNoticesProvider = AsyncNotifierProvider<SavedNoticesNotifier, List<String>>(SavedNoticesNotifier.new);

/// 관심 임대주택 공고의 신청 기록. 이 기기에만 둔다.
class HousingApplicationsNotifier extends ApplicationTrackerNotifier {
  @override
  ApplicationTrackerStore get store => ref.read(housingContainerProvider).applicationStore;
}

final housingApplicationsProvider = NotifierProvider<HousingApplicationsNotifier, Map<String, ApplicationRecord>>(
  HousingApplicationsNotifier.new,
);

/// 임대주택 최근 본. 이 기기에만 둔다.
class HousingRecentViewsNotifier extends RecentViewsNotifier {
  @override
  RecentViewsStore get store => ref.read(housingContainerProvider).recentViewsStore;
}

final housingRecentViewsProvider = NotifierProvider<HousingRecentViewsNotifier, List<RecentViewEntry>>(
  HousingRecentViewsNotifier.new,
);

final housingScheduleNoticesProvider = FutureProvider<({String today, List<NoticeSummary> items})>(
  (ref) => _catalog(ref).loadScheduleNotices(profile: ref.watch(profileProvider)),
);

final similarNoticesProvider = FutureProvider.family<List<NoticeSummary>, String>((ref, id) async {
  final detail = await ref.watch(noticeDetailProvider(id).future);
  return _container(ref).loadSimilarNotices(
    excludeId: id,
    supplyType: detail.summary.supplyType,
    profile: ref.watch(profileProvider),
  );
});

final savedNoticeListProvider = FutureProvider<SavedNoticeList>((ref) async {
  final load = _catalog(ref).loadSavedNoticeSummaries;
  final ids = await ref.watch(savedNoticesProvider.future);
  final list = await load(
    ids: ids,
    profile: ref.watch(profileProvider),
    isMember: ref.watch(authModeProvider).isMember,
  );
  if (list.missingIds.isNotEmpty) {
    // ignore: discarded_futures
    Future.microtask(() {
      if (ref.mounted) return ref.read(savedNoticesProvider.notifier).dropMissing(list.missingIds);
    });
  }
  return list;
});

String errorMessage(Object error) {
  if (error is ApiException) return apiExceptionUserMessage(error);
  return housingErrorMessage(error);
}
