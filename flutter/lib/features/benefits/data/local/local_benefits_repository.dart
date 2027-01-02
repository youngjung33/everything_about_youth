import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/benefit_filters.dart';
import '../../domain/benefit_meta.dart';
import '../../domain/benefit_program.dart';
import '../../domain/benefits_repository.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/repositories/saved_program_local_store.dart';

/// 서버 curated catalog 의 기기 사본 한 줄.
class _BenefitLocal {
  const _BenefitLocal({required this.slug, required this.title, required this.organization, required this.categoryId, required this.categoryLabel, required this.tags, required this.summary, required this.url});

  final String slug; // 서버와 같은 외부 id
  final String title; // 정책 제목
  final String organization; // 주관 기관
  final String categoryId; // 분류 id
  final String categoryLabel; // 분류 이름
  final List<String> tags; // 태그
  final String summary; // 요약
  final String url; // 기관 안내 주소

  String get id => 'local_benefits_$slug';
}

const _curated = <_BenefitLocal>[
  _BenefitLocal(slug: 'national-employment-support', title: '국민취업지원제도(청년첫취업지원)', organization: '고용노동부', categoryId: 'employment', categoryLabel: '일자리', tags: ['취업', '구직촉진수당'], summary: '구직자에게 취업지원서비스와 수당을 제공합니다. 15~34세 청년(병역 기간 가산 최대 37세)은 청년첫취업지원으로 취업 경험과 관계없이 참여할 수 있습니다. Ⅰ유형(중위소득 120% 이하, 가구 재산 5억원 이하)은 구직촉진수당 월 65만원을 최대 6개월 받고, Ⅱ유형은 소득·재산 요건이 없습니다. 예산 상황에 따라 선발되지 않을 수 있으며 고용24나 고용센터에서 신청합니다.', url: 'https://www.work24.go.kr/ua/z/z/1300/selectEmssRqutIntro.do'),
  _BenefitLocal(slug: 'youth-rent-support', title: '청년월세 지원', organization: '국토교통부', categoryId: 'housing', categoryLabel: '주거', tags: ['월세', '주거'], summary: '부모와 따로 사는 무주택 청년에게 월 최대 20만원의 월세를 최대 24개월 지원합니다. 2027년 기준 대상은 18~34세(군 복무 기간만큼 최대 37세), 청년가구 소득은 기준 중위소득 100% 이하입니다. 정해진 모집 기간에 복지로나 주민센터에서 신청하며, 일정과 세부 기준은 해당 연도 공고를 확인하세요.', url: 'https://www.korea.kr/news/policyFocusView.do?newsId=148971987&pkgId=49500845'),
  _BenefitLocal(slug: 'youth-tomorrow-savings', title: '청년내일저축계좌', organization: '보건복지부', categoryId: 'finance', categoryLabel: '금융·세금', tags: ['저축', '자산형성'], summary: '기준 중위소득 50% 이하 가구의 일하는 청년(만 15~39세, 근로·사업소득 월 10만원 이상)이 매월 10만원 이상 저축하면 정부가 월 30만원을 적립합니다. 3년 유지, 근로 지속, 교육 이수, 자금사용계획서 제출 요건을 채우면 지급됩니다. 모집 기간에만 복지로나 주민센터에서 신청할 수 있습니다.', url: 'https://www.mohw.go.kr/menu.es?mid=a10708020400'),
];

/// 온통청년은 키가 필요하므로 curated 대표 정책과 기관 주소를 보여 준다.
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
    final q = filters.keyword.trim();
    bool show(ProgramSummary item) => (filters.statuses.isEmpty || filters.statuses.contains('open')) &&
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
    final items = _all(profile).where(show).toList();
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safeSize;
    final slice = start >= items.length ? <ProgramSummary>[] : items.sublist(start, (start + safeSize).clamp(0, items.length));
    return ProgramPage(items: slice, total: items.length, page: safePage, pageSize: safeSize, totalPages: items.isEmpty ? 1 : ((items.length + safeSize - 1) ~/ safeSize), today: _today);
  }

  @override
  Future<ProgramDetail> getProgram(String id, {required ApplicantProfile profile}) async {
    for (final entry in _curated) {
      if (entry.id != id) continue;
      return ProgramDetail(
        summary: _curatedSummary(entry, profile),
        sources: [ProgramSource(source: 'curated', sourceLabel: '큐레이션', externalId: entry.slug, url: entry.url, fetchedAt: _now().toUtc().toIso8601String())],
      );
    }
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
    final byId = {for (final item in _all(profile)) item.id: item};
    final items = [for (final id in ids) if (byId[id] != null) byId[id]!];
    return SavedProgramList(items: items, total: items.length, today: _today, missingIds: [for (final id in ids) if (!byId.containsKey(id)) id]);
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

  List<ProgramSummary> _all(ApplicantProfile profile) => [for (final entry in _curated) _curatedSummary(entry, profile), _summary(profile)];

  ProgramSummary _curatedSummary(_BenefitLocal entry, ApplicantProfile profile) {
    final judged = evaluateCuratedBenefit(entry.slug, profile);
    return ProgramSummary(
      id: entry.id,
      title: entry.title,
      organization: entry.organization,
      categoryId: entry.categoryId,
      categoryLabel: entry.categoryLabel,
      tags: entry.tags,
      status: ProgramStatus.open,
      statusLabel: '신청중',
      regionLabel: '전국',
      regions: const [],
      sourceLabels: const ['큐레이션'],
      summary: entry.summary,
      url: entry.url,
      eligibility: profile.isEmpty
          ? null
          : Eligibility(verdict: Verdict.fromCode(judged.verdict), verdictLabel: judged.verdict == 'ineligible' ? '신청 불가' : '조건 확인 필요', reasons: judged.reasons, notes: judged.notes),
    );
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
