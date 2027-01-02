import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/local/catalog_cache.dart';
import '../../../core/local/catalog_fetcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/recent/recent_views_store.dart';
import '../../../core/security/field_cipher.dart';
import '../../../core/tracking/application_tracker_store.dart';
import 'data/api_housing_repository.dart';
import 'data/local/local_housing_repository.dart';
import 'data/mapping_housing_repository.dart';
import 'data/profile_store.dart';
import 'data/saved_notice_store.dart';
import 'data/saved_notice_reminder_prefs.dart';
import 'domain/housing_repository.dart';
import 'domain/refreshable_catalog.dart';
import 'domain/repositories/saved_notice_reminder_prefs_store.dart';
import 'domain/repositories/profile_local_store.dart';
import 'domain/repositories/saved_notice_local_store.dart';
import 'domain/use_cases/get_notice_detail.dart';
import 'domain/use_cases/load_housing_meta.dart';
import 'domain/use_cases/load_profile.dart';
import 'domain/use_cases/load_saved_notice_summaries.dart';
import 'domain/use_cases/load_schedule_notices.dart';
import 'domain/use_cases/load_similar_notices.dart';
import 'domain/use_cases/resolve_saved_notice_ids.dart';
import 'domain/use_cases/save_profile.dart';
import 'domain/use_cases/paginated_notice_list.dart';
import 'domain/use_cases/search_notices.dart';
import 'domain/use_cases/toggle_saved_notice.dart';

/// 임대주택 섹션의 **조립(composition root)**.
/// 앱 어댑터(`housing_module.dart`) 아래, domain / data / presentation 을 이어 준다.
class HousingContainer {
  HousingContainer({
    required this.repository,
    required this.profileLocalStore,
    required this.savedNoticeLocalStore,
    required this.searchNotices,
    required this.getNoticeDetail,
    required this.loadHousingMeta,
    required this.loadScheduleNotices,
    required this.loadSimilarNotices,
    required this.resolveSavedNoticeIds,
    required this.loadSavedNoticeSummaries,
    required this.toggleSavedNotice,
    required this.loadProfile,
    required this.saveProfile,
    required this.paginatedNoticeList,
    required this.reminderPrefs,
    required this.applicationStore,
    required this.recentViewsStore,
  });

  final HousingRepository repository;
  final ProfileLocalStore profileLocalStore;
  final SavedNoticeLocalStore savedNoticeLocalStore;
  final SavedNoticeReminderPrefsStore reminderPrefs;
  final ApplicationTrackerStore applicationStore; // 신청 기록
  final RecentViewsStore recentViewsStore; // 최근 본

  final SearchNoticesUseCase searchNotices;
  final GetNoticeDetailUseCase getNoticeDetail;
  final LoadHousingMetaUseCase loadHousingMeta;
  final LoadScheduleNoticesUseCase loadScheduleNotices;
  final LoadSimilarNoticesUseCase loadSimilarNotices;
  final ResolveSavedNoticeIdsUseCase resolveSavedNoticeIds;
  final LoadSavedNoticeSummariesUseCase loadSavedNoticeSummaries;
  final ToggleSavedNoticeUseCase toggleSavedNotice;
  final LoadProfileUseCase loadProfile;
  final SaveProfileUseCase saveProfile;
  final PaginatedNoticeListUseCase paginatedNoticeList;

  /// 뒤에서 다시 수집하는 로컬 카탈로그. 서버 모드면 null.
  RefreshableCatalog? get refreshable {
    final repo = repository;
    return repo is RefreshableCatalog ? repo as RefreshableCatalog : null;
  }

  factory HousingContainer.live({
    required ApiClient apiClient,
    required SharedPreferences prefs,
    required FieldCipher cipher,
  }) {
    return HousingContainer._assemble(
      repository: MappingHousingRepository(ApiHousingRepository(apiClient)),
      prefs: prefs,
      cipher: cipher,
    );
  }

  /// 서버 없이 게시판·기관 주소로 카탈로그를 채운다.
  factory HousingContainer.local({
    required SharedPreferences prefs,
    required FieldCipher cipher,
    CatalogFetcher? fetcher,
  }) {
    final savedNoticeLocalStore = SavedNoticeStore(prefs, cipher);
    return HousingContainer._assemble(
      repository: LocalHousingRepository(
        saved: savedNoticeLocalStore,
        fetcher: fetcher ?? HttpCatalogFetcher(),
        cache: CatalogCache(prefs, 'eay.local.housing.v1'),
        savedCache: CatalogCache(prefs, 'eay.local.housing.saved.v1'),
        serveCacheFirst: true,
      ),
      prefs: prefs,
      cipher: cipher,
      savedNoticeLocalStore: savedNoticeLocalStore,
    );
  }

  factory HousingContainer._assemble({
    required HousingRepository repository,
    required SharedPreferences prefs,
    required FieldCipher cipher,
    SavedNoticeLocalStore? savedNoticeLocalStore,
  }) {
    final profileLocalStore = ProfileStore(prefs, cipher);
    savedNoticeLocalStore ??= SavedNoticeStore(prefs, cipher);
    return HousingContainer.fromStores(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedNoticeLocalStore: savedNoticeLocalStore,
      reminderPrefs: SavedNoticeReminderPrefs(prefs),
      applicationStore: PrefsApplicationTrackerStore(
        prefs,
        cipher,
        storageKey: 'eay.housingApplications.v1',
        cipherContext: 'housing.applications',
      ),
      recentViewsStore: PrefsRecentViewsStore(
        prefs,
        cipher,
        storageKey: 'eay.housingRecent.v1',
        cipherContext: 'housing.recent',
      ),
    );
  }

  factory HousingContainer.fromStores({
    required HousingRepository repository,
    required ProfileLocalStore profileLocalStore,
    required SavedNoticeLocalStore savedNoticeLocalStore,
    required SavedNoticeReminderPrefsStore reminderPrefs,
    ApplicationTrackerStore? applicationStore,
    RecentViewsStore? recentViewsStore,
  }) {
    final getNoticeDetail = GetNoticeDetailUseCase(repository);
    final searchNotices = SearchNoticesUseCase(repository);
    return HousingContainer(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedNoticeLocalStore: savedNoticeLocalStore,
      searchNotices: searchNotices,
      getNoticeDetail: getNoticeDetail,
      loadHousingMeta: LoadHousingMetaUseCase(repository),
      loadScheduleNotices: LoadScheduleNoticesUseCase(repository),
      loadSimilarNotices: LoadSimilarNoticesUseCase(repository),
      resolveSavedNoticeIds: ResolveSavedNoticeIdsUseCase(repository, savedNoticeLocalStore),
      loadSavedNoticeSummaries: LoadSavedNoticeSummariesUseCase(
        repository,
        getNoticeDetail,
        keepMissing: repository is RefreshableCatalog,
      ),
      toggleSavedNotice: ToggleSavedNoticeUseCase(repository, savedNoticeLocalStore),
      loadProfile: LoadProfileUseCase(profileLocalStore),
      saveProfile: SaveProfileUseCase(profileLocalStore),
      paginatedNoticeList: PaginatedNoticeListUseCase(searchNotices),
      reminderPrefs: reminderPrefs,
      applicationStore: applicationStore ?? MemoryApplicationTrackerStore(),
      recentViewsStore: recentViewsStore ?? MemoryRecentViewsStore(),
    );
  }
}
