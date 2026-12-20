import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/benefit_filters.dart';
import '../../domain/benefit_meta.dart';
import '../../domain/benefit_program.dart';
import '../../domain/benefits_repository.dart';
import '../../domain/failures.dart';
import '../../domain/repositories/saved_program_local_store.dart';

/// 온통청년은 키가 필요하므로 기관 주소만 남긴다.
class LocalBenefitsRepository implements BenefitsRepository {
  LocalBenefitsRepository({required SavedProgramLocalStore saved, DateTime Function()? now})
    : _saved = saved,
      _now = now ?? DateTime.now;

  final SavedProgramLocalStore _saved; // _saved
  final DateTime Function() _now; // _now

  static const _id = 'local_benefits_ontong_portal';
  static const _url = 'https://www.youthcenter.go.kr';

  String get _today => LocalCatalog.today(_now());

  @override
  Future<BenefitMeta> fetchMeta() async => BenefitMeta(
    categories: const [
      Option(value: 'housing', label: '주거'),
      Option(value: 'employment', label: '일자리'),
      Option(value: 'finance', label: '금융·세금'),
      Option(value: 'welfare', label: '복지'),
      Option(value: 'education', label: '교육·문화'),
      Option(value: 'startup', label: '창업'),
      Option(value: 'other', label: '기타'),
    ],
    statuses: const [
      Option(value: 'upcoming', label: '신청예정'),
      Option(value: 'open', label: '신청중'),
      Option(value: 'closed', label: '마감'),
    ],
    verdicts: [for (final v in LocalCatalog.verdicts) Option(value: v.$1, label: v.$2)],
    sorts: [for (final v in LocalCatalog.sorts) Option(value: v.$1, label: v.$2)],
    sidos: LocalCatalog.sidos,
    standards: const EligibilityStandards(year: 2026, maxHouseholdSize: 8, urbanWorkerIncome: LocalCatalog.urbanWorkerIncome),
  );

  @override
  Future<ProgramPage> searchPrograms({
    required BenefitFilters filters,
    required ApplicantProfile profile,
    int page = 1,
    int pageSize = 20,
  }) async {
    final item = _summary(profile);
    final q = filters.keyword.trim();
    final show = (filters.statuses.isEmpty || filters.statuses.contains('open')) &&
        (filters.categoryIds.isEmpty || filters.categoryIds.contains(item.categoryId)) &&
        (filters.tags.isEmpty || item.tags.any(filters.tags.contains)) &&
        LocalCatalog.regionMatches(
          itemSidos: [for (final r in item.regions) r.sido],
          itemSigungus: [for (final r in item.regions) r.sigungu],
          filterSidos: filters.sidos,
          sigungu: filters.sigungu,
        ) &&
        (q.isEmpty || item.title.contains(q) || (item.summary?.contains(q) ?? false)) &&
        (filters.verdicts.isEmpty || profile.isEmpty || filters.verdicts.contains(item.eligibility?.verdict.name));
    final items = show ? [item] : <ProgramSummary>[];
    return ProgramPage(items: items, total: items.length, page: 1, pageSize: pageSize, totalPages: 1, today: _today);
  }

  @override
  Future<ProgramDetail> getProgram(String id, {required ApplicantProfile profile}) async {
    if (id != _id) throw const BenefitsProgramNotFound();
    return ProgramDetail(
      summary: _summary(profile),
      sources: [ProgramSource(source: 'portal', sourceLabel: '온통청년', externalId: _id, url: _url, fetchedAt: _now().toUtc().toIso8601String())],
    );
  }

  @override
  Future<List<String>> fetchSavedIds() async {
    if (!_saved.isLoaded) await _saved.load();
    return _saved.current;
  }

  @override
  Future<SavedProgramList> fetchSaved({required ApplicantProfile profile}) async {
    final ids = await fetchSavedIds();
    final items = [if (ids.contains(_id)) _summary(profile)];
    return SavedProgramList(items: items, total: items.length, today: _today, missingIds: [for (final id in ids) if (id != _id) id]);
  }

  @override
  Future<void> saveProgram(String id) async {
    final ids = await fetchSavedIds();
    if (!ids.contains(id)) await _saved.replace([id, ...ids]);
  }

  @override
  Future<void> unsaveProgram(String id) async {
    await _saved.replace([for (final saved in await fetchSavedIds()) if (saved != id) saved]);
  }

  @override
  Future<List<String>> mergeSaved(List<String> ids) async {
    await _saved.replace([...ids, ...await fetchSavedIds()]);
    return _saved.current;
  }

  ProgramSummary _summary(ApplicantProfile profile) {
    final judged = LocalCatalog.eligibility(hasProfile: !profile.isEmpty, addressOnly: true, closed: false);
    return ProgramSummary(
      id: _id,
      title: '온통청년 정책 목록',
      organization: '온통청년',
      categoryId: 'other',
      categoryLabel: '기타',
      tags: const ['온통'],
      status: ProgramStatus.open,
      statusLabel: '신청중',
      regionLabel: '전국',
      regions: const [],
      sourceLabels: const ['온통청년'],
      summary: '키가 필요한 온통청년 정책은 기관 페이지에서 확인하세요.',
      url: _url,
      eligibility: Eligibility(verdict: Verdict.fromCode(judged.verdict), verdictLabel: judged.label, reasons: judged.reasons, notes: judged.notes),
    );
  }
}
