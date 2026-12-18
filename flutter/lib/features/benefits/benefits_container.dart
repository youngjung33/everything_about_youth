import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/recent/recent_views_store.dart';
import '../../../core/security/field_cipher.dart';
import '../../../core/tracking/application_tracker_store.dart';
import 'data/api_benefits_repository.dart';
import 'data/local/local_benefits_repository.dart';
import 'data/mapping_benefits_repository.dart';
import 'data/profile_store.dart';
import 'data/saved_program_store.dart';
import 'data/saved_program_reminder_prefs.dart';
import 'domain/benefits_repository.dart';
import 'domain/repositories/saved_program_reminder_prefs_store.dart';
import 'domain/repositories/profile_local_store.dart';
import 'domain/repositories/saved_program_local_store.dart';
import 'domain/use_cases/get_program_detail.dart';
import 'domain/use_cases/load_benefits_meta.dart';
import 'domain/use_cases/load_profile.dart';
import 'domain/use_cases/load_saved_program_summaries.dart';
import 'domain/use_cases/load_schedule_programs.dart';
import 'domain/use_cases/load_similar_programs.dart';
import 'domain/use_cases/resolve_saved_program_ids.dart';
import 'domain/use_cases/save_profile.dart';
import 'domain/use_cases/paginated_program_list.dart';
import 'domain/use_cases/search_programs.dart';
import 'domain/use_cases/toggle_saved_program.dart';

/// 청년 혜택 섹션의 **조립(composition root)**.
/// 앱 어댑터(`benefits_module.dart`) 아래, domain / data / presentation 을 이어 준다.
class BenefitsContainer {
  BenefitsContainer({
    required this.repository,
    required this.profileLocalStore,
    required this.savedProgramLocalStore,
    required this.searchPrograms,
    required this.getProgramDetail,
    required this.loadBenefitMeta,
    required this.loadSchedulePrograms,
    required this.loadSimilarPrograms,
    required this.resolveSavedProgramIds,
    required this.loadSavedProgramSummaries,
    required this.toggleSavedProgram,
    required this.loadProfile,
    required this.saveProfile,
    required this.paginatedProgramList,
    required this.reminderPrefs,
    required this.applicationStore,
    required this.recentViewsStore,
  });

  final BenefitsRepository repository;
  final ProfileLocalStore profileLocalStore;
  final SavedProgramLocalStore savedProgramLocalStore;
  final SavedProgramReminderPrefsStore reminderPrefs;
  final ApplicationTrackerStore applicationStore; // 신청 기록
  final RecentViewsStore recentViewsStore; // 최근 본

  final SearchProgramsUseCase searchPrograms;
  final GetProgramDetailUseCase getProgramDetail;
  final LoadBenefitMetaUseCase loadBenefitMeta;
  final LoadScheduleProgramsUseCase loadSchedulePrograms;
  final LoadSimilarProgramsUseCase loadSimilarPrograms;
  final ResolveSavedProgramIdsUseCase resolveSavedProgramIds;
  final LoadSavedProgramSummariesUseCase loadSavedProgramSummaries;
  final ToggleSavedProgramUseCase toggleSavedProgram;
  final LoadProfileUseCase loadProfile;
  final SaveProfileUseCase saveProfile;
  final PaginatedProgramListUseCase paginatedProgramList;

  factory BenefitsContainer.live({
    required ApiClient apiClient,
    required SharedPreferences prefs,
    required FieldCipher cipher,
  }) {
    return BenefitsContainer._withRepository(
      repository: MappingBenefitsRepository(ApiBenefitsRepository(apiClient)),
      prefs: prefs,
      cipher: cipher,
    );
  }

  /// 서버 없이 온통청년 주소만 보여 준다.
  factory BenefitsContainer.local({
    required SharedPreferences prefs,
    required FieldCipher cipher,
  }) {
    final savedProgramLocalStore = SavedProgramStore(prefs, cipher);
    return BenefitsContainer._withRepository(
      repository: LocalBenefitsRepository(saved: savedProgramLocalStore),
      prefs: prefs,
      cipher: cipher,
      savedProgramLocalStore: savedProgramLocalStore,
    );
  }

  factory BenefitsContainer._withRepository({
    required BenefitsRepository repository,
    required SharedPreferences prefs,
    required FieldCipher cipher,
    SavedProgramLocalStore? savedProgramLocalStore,
  }) {
    final profileLocalStore = ProfileStore(prefs, cipher);
    savedProgramLocalStore ??= SavedProgramStore(prefs, cipher);
    return BenefitsContainer.fromStores(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedProgramLocalStore: savedProgramLocalStore,
      reminderPrefs: SavedProgramReminderPrefs(prefs),
      applicationStore: PrefsApplicationTrackerStore(
        prefs,
        cipher,
        storageKey: 'eay.benefitsApplications.v1',
        cipherContext: 'benefits.applications',
      ),
      recentViewsStore: PrefsRecentViewsStore(
        prefs,
        cipher,
        storageKey: 'eay.benefitsRecent.v1',
        cipherContext: 'benefits.recent',
      ),
    );
  }

  factory BenefitsContainer.fromStores({
    required BenefitsRepository repository,
    required ProfileLocalStore profileLocalStore,
    required SavedProgramLocalStore savedProgramLocalStore,
    required SavedProgramReminderPrefsStore reminderPrefs,
    ApplicationTrackerStore? applicationStore,
    RecentViewsStore? recentViewsStore,
  }) {
    final getProgramDetail = GetProgramDetailUseCase(repository);
    final searchPrograms = SearchProgramsUseCase(repository);
    return BenefitsContainer(
      repository: repository,
      profileLocalStore: profileLocalStore,
      savedProgramLocalStore: savedProgramLocalStore,
      searchPrograms: searchPrograms,
      getProgramDetail: getProgramDetail,
      loadBenefitMeta: LoadBenefitMetaUseCase(repository),
      loadSchedulePrograms: LoadScheduleProgramsUseCase(repository),
      loadSimilarPrograms: LoadSimilarProgramsUseCase(repository),
      resolveSavedProgramIds: ResolveSavedProgramIdsUseCase(repository, savedProgramLocalStore),
      loadSavedProgramSummaries: LoadSavedProgramSummariesUseCase(repository, getProgramDetail),
      toggleSavedProgram: ToggleSavedProgramUseCase(repository, savedProgramLocalStore),
      loadProfile: LoadProfileUseCase(profileLocalStore),
      saveProfile: SaveProfileUseCase(profileLocalStore),
      paginatedProgramList: PaginatedProgramListUseCase(searchPrograms),
      reminderPrefs: reminderPrefs,
      applicationStore: applicationStore ?? MemoryApplicationTrackerStore(),
      recentViewsStore: recentViewsStore ?? MemoryRecentViewsStore(),
    );
  }
}
