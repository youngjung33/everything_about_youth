import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/recent/recent_views_store.dart';
import '../../../core/security/field_cipher.dart';
import '../../../core/tracking/application_tracker_store.dart';
import 'data/api_living_repository.dart';
import 'data/checklist_progress_prefs.dart';
import 'data/local/local_living_repository.dart';
import 'data/mapping_living_repository.dart';
import 'data/profile_store.dart';
import 'data/saved_guide_store.dart';
import 'data/saved_guide_reminder_prefs.dart';
import 'domain/living_repository.dart';
import 'domain/repositories/checklist_progress_store.dart';
import 'domain/repositories/saved_guide_reminder_prefs_store.dart';
import 'domain/repositories/profile_local_store.dart';
import 'domain/repositories/saved_guide_local_store.dart';
import 'domain/use_cases/get_guide_detail.dart';
import 'domain/use_cases/load_living_meta.dart';
import 'domain/use_cases/load_profile.dart';
import 'domain/use_cases/load_saved_guide_summaries.dart';
import 'domain/use_cases/load_schedule_guides.dart';
import 'domain/use_cases/load_similar_guides.dart';
import 'domain/use_cases/resolve_saved_guide_ids.dart';
import 'domain/use_cases/save_profile.dart';
import 'domain/use_cases/paginated_guide_list.dart';
import 'domain/use_cases/search_guides.dart';
import 'domain/use_cases/toggle_saved_guide.dart';

/// 이사·생활 섹션의 **조립(composition root)**.
class LivingContainer {
  LivingContainer({
    required this.repository,
    required this.profileLocalStore,
    required this.savedGuideLocalStore,
    required this.searchGuides,
    required this.getGuideDetail,
    required this.loadLivingMeta,
    required this.loadScheduleGuides,
    required this.loadSimilarGuides,
    required this.resolveSavedGuideIds,
    required this.loadSavedGuideSummaries,
    required this.toggleSavedGuide,
    required this.loadProfile,
    required this.saveProfile,
    required this.paginatedGuideList,
    required this.reminderPrefs,
    required this.applicationStore,
    required this.checklistProgressStore,
    required this.recentViewsStore,
  });

  final LivingRepository repository;
  final ProfileLocalStore profileLocalStore;
  final SavedGuideLocalStore savedGuideLocalStore;
  final SavedGuideReminderPrefsStore reminderPrefs;
  final ApplicationTrackerStore applicationStore; // 신청 기록
  final ChecklistProgressStore checklistProgressStore; // 체크리스트 진행
  final RecentViewsStore recentViewsStore; // 최근 본

  final SearchGuidesUseCase searchGuides;
  final GetGuideDetailUseCase getGuideDetail;
  final LoadLivingMetaUseCase loadLivingMeta;
  final LoadScheduleGuidesUseCase loadScheduleGuides;
  final LoadSimilarGuidesUseCase loadSimilarGuides;
  final ResolveSavedGuideIdsUseCase resolveSavedGuideIds;
  final LoadSavedGuideSummariesUseCase loadSavedGuideSummaries;
  final ToggleSavedGuideUseCase toggleSavedGuide;
  final LoadProfileUseCase loadProfile;
  final SaveProfileUseCase saveProfile;
  final PaginatedGuideListUseCase paginatedGuideList;

  factory LivingContainer.live({
    required ApiClient apiClient,
    required SharedPreferences prefs,
    required FieldCipher cipher,
  }) {
    return LivingContainer._withRepository(
      repository: MappingLivingRepository(ApiLivingRepository(apiClient)),
      prefs: prefs,
      cipher: cipher,
    );
  }

  /// 서버 없이 curated 안내를 보여 준다.
  factory LivingContainer.local({
    required SharedPreferences prefs,
    required FieldCipher cipher,
  }) {
    final savedGuideLocalStore = SavedGuideStore(prefs, cipher);
    return LivingContainer._withRepository(
      repository: LocalLivingRepository(saved: savedGuideLocalStore),
      prefs: prefs,
      cipher: cipher,
      savedGuideLocalStore: savedGuideLocalStore,
    );
  }

  factory LivingContainer._withRepository({
    required LivingRepository repository,
    required SharedPreferences prefs,
    required FieldCipher cipher,
    SavedGuideLocalStore? savedGuideLocalStore,
  }) {
    final profileLocalStore = ProfileStore(prefs, cipher);
    savedGuideLocalStore ??= SavedGuideStore(prefs, cipher);
    return LivingContainer.fromStores(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedGuideLocalStore: savedGuideLocalStore,
      reminderPrefs: SavedGuideReminderPrefs(prefs),
      applicationStore: PrefsApplicationTrackerStore(
        prefs,
        cipher,
        storageKey: 'eay.livingApplications.v1',
        cipherContext: 'living.applications',
      ),
      checklistProgressStore: ChecklistProgressPrefs(prefs, cipher),
      recentViewsStore: PrefsRecentViewsStore(
        prefs,
        cipher,
        storageKey: 'eay.livingRecent.v1',
        cipherContext: 'living.recent',
      ),
    );
  }

  factory LivingContainer.fromStores({
    required LivingRepository repository,
    required ProfileLocalStore profileLocalStore,
    required SavedGuideLocalStore savedGuideLocalStore,
    required SavedGuideReminderPrefsStore reminderPrefs,
    ApplicationTrackerStore? applicationStore,
    ChecklistProgressStore? checklistProgressStore,
    RecentViewsStore? recentViewsStore,
  }) {
    final getGuideDetail = GetGuideDetailUseCase(repository);
    final searchGuides = SearchGuidesUseCase(repository);
    return LivingContainer(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedGuideLocalStore: savedGuideLocalStore,
      searchGuides: searchGuides,
      getGuideDetail: getGuideDetail,
      loadLivingMeta: LoadLivingMetaUseCase(repository),
      loadScheduleGuides: LoadScheduleGuidesUseCase(repository),
      loadSimilarGuides: LoadSimilarGuidesUseCase(repository),
      resolveSavedGuideIds: ResolveSavedGuideIdsUseCase(repository, savedGuideLocalStore),
      loadSavedGuideSummaries: LoadSavedGuideSummariesUseCase(repository, getGuideDetail),
      toggleSavedGuide: ToggleSavedGuideUseCase(repository, savedGuideLocalStore),
      loadProfile: LoadProfileUseCase(profileLocalStore),
      saveProfile: SaveProfileUseCase(profileLocalStore),
      paginatedGuideList: PaginatedGuideListUseCase(searchGuides),
      reminderPrefs: reminderPrefs,
      applicationStore: applicationStore ?? MemoryApplicationTrackerStore(),
      checklistProgressStore: checklistProgressStore ?? MemoryChecklistProgressStore(),
      recentViewsStore: recentViewsStore ?? MemoryRecentViewsStore(),
    );
  }
}
