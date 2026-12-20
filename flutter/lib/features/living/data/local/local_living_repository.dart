import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/living_filters.dart';
import '../../domain/living_meta.dart';
import '../../domain/living_guide.dart';
import '../../domain/living_repository.dart';
import '../../domain/repositories/saved_guide_local_store.dart';
import 'living_local_catalog.dart';

/// 서버 없이 curated 생활 안내를 보여 준다.
class LocalLivingRepository implements LivingRepository {
  LocalLivingRepository({required SavedGuideLocalStore saved, DateTime Function()? now})
    : _saved = saved,
      _now = now ?? DateTime.now;

  final SavedGuideLocalStore _saved; // _saved
  final DateTime Function() _now; // _now

  String get _today => LocalCatalog.today(_now());

  @override
  Future<LivingMeta> fetchMeta() async => LivingMeta(
    procedureTypes: const [
      Option(value: 'move_in', label: '전입·전출'),
      Option(value: 'lease', label: '임대차·확정일자'),
      Option(value: 'moving', label: '이사 준비'),
      Option(value: 'utilities', label: '공과금·통신'),
      Option(value: 'registry', label: '등기·주민센터'),
      Option(value: 'waste', label: '쓰레기·재활용'),
      Option(value: 'other', label: '기타'),
    ],
    statuses: const [
      Option(value: 'upcoming', label: '예정'),
      Option(value: 'open', label: '진행중'),
      Option(value: 'closed', label: '종료'),
    ],
    verdicts: [for (final v in LocalCatalog.verdicts) Option(value: v.$1, label: v.$2)],
    sorts: [for (final v in LocalCatalog.sorts) Option(value: v.$1, label: v.$2)],
    sidos: LocalCatalog.sidos,
    standards: const EligibilityStandards(year: 2026, maxHouseholdSize: 8, urbanWorkerIncome: LocalCatalog.urbanWorkerIncome),
  );

  @override
  Future<GuidePage> searchGuides({
    required LivingFilters filters,
    required ApplicantProfile profile,
    int page = 1,
    int pageSize = 20,
  }) async {
    final today = _today;
    final items = [
      for (final entry in livingLocalCatalog)
        if (_matches(entry, filters, profile)) _summary(entry, profile),
    ];
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safeSize;
    final slice = start >= items.length ? <GuideSummary>[] : items.sublist(start, (start + safeSize).clamp(0, items.length));
    return GuidePage(
      items: slice,
      total: items.length,
      page: safePage,
      pageSize: safeSize,
      totalPages: items.isEmpty ? 1 : ((items.length + safeSize - 1) ~/ safeSize),
      today: today,
    );
  }

  @override
  Future<GuideDetail> getGuide(String id, {required ApplicantProfile profile}) async {
    for (final entry in livingLocalCatalog) {
      if (entry.id != id) continue;
      return GuideDetail(
        summary: _summary(entry, profile),
        checklistSteps: entry.steps,
        sources: [
          GuideSource(source: 'curated', sourceLabel: '큐레이션', externalId: entry.slug, url: entry.url, fetchedAt: _now().toUtc().toIso8601String()),
        ],
      );
    }
    throw const LivingGuideNotFound();
  }

  @override
  Future<List<String>> fetchSavedIds() async {
    if (!_saved.isLoaded) await _saved.load();
    return _saved.current;
  }

  @override
  Future<SavedGuideList> fetchSaved({required ApplicantProfile profile}) async {
    final ids = await fetchSavedIds();
    final byId = {for (final e in livingLocalCatalog) e.id: e};
    final items = <GuideSummary>[];
    final missing = <String>[];
    for (final id in ids) {
      final entry = byId[id];
      if (entry == null) {
        missing.add(id);
      } else {
        items.add(_summary(entry, profile));
      }
    }
    return SavedGuideList(items: items, total: items.length, today: _today, missingIds: missing);
  }

  @override
  Future<void> saveGuide(String id) async {
    final ids = await fetchSavedIds();
    if (!ids.contains(id)) await _saved.replace([id, ...ids]);
  }

  @override
  Future<void> unsaveGuide(String id) async {
    await _saved.replace([for (final saved in await fetchSavedIds()) if (saved != id) saved]);
  }

  @override
  Future<List<String>> mergeSaved(List<String> ids) async {
    await _saved.replace([...ids, ...await fetchSavedIds()]);
    return _saved.current;
  }

  bool _matches(LivingLocalEntry entry, LivingFilters filters, ApplicantProfile profile) {
    if (filters.statuses.isNotEmpty && !filters.statuses.contains('open')) return false;
    if (filters.procedureTypeIds.isNotEmpty && !filters.procedureTypeIds.contains(entry.procedureTypeId)) return false;
    if (filters.tags.isNotEmpty && entry.tags.every((t) => !filters.tags.contains(t))) return false;
    final sidos = [for (final r in entry.regions) r.sido];
    if (!LocalCatalog.regionMatches(
      itemSidos: sidos,
      itemSigungus: [for (final r in entry.regions) r.sigungu],
      filterSidos: filters.sidos,
      sigungu: filters.sigungu,
    )) {
      return false;
    }
    final q = filters.keyword.trim();
    if (q.isNotEmpty && !entry.title.contains(q) && !entry.summary.contains(q)) return false;
    if (filters.verdicts.isNotEmpty && !profile.isEmpty) {
      final verdict = _summary(entry, profile).eligibility?.verdict.name;
      if (verdict == null || !filters.verdicts.contains(verdict)) return false;
    }
    return true;
  }

  GuideSummary _summary(LivingLocalEntry entry, ApplicantProfile profile) {
    final judged = evaluateLivingEligibility(
      procedureTypeId: entry.procedureTypeId,
      regions: entry.regions,
      profile: profile,
    );
    return GuideSummary(
      id: entry.id,
      title: entry.title,
      organization: entry.organization,
      procedureTypeId: entry.procedureTypeId,
      categoryLabel: entry.categoryLabel,
      tags: entry.tags,
      status: GuideStatus.open,
      statusLabel: '진행중',
      regionLabel: entry.regions.isEmpty ? '전국' : entry.regions.map((r) => r.sido).join(', '),
      regions: entry.regions,
      sourceLabels: const ['큐레이션'],
      summary: entry.summary,
      url: entry.url,
      eligibility: profile.isEmpty
          ? null
          : Eligibility(
              verdict: Verdict.fromCode(judged.verdict),
              verdictLabel: livingVerdictLabel(judged.verdict),
              reasons: judged.reasons,
              notes: judged.notes,
            ),
    );
  }
}
