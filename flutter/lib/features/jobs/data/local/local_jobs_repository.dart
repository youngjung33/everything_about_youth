import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/jobs_filters.dart';
import '../../domain/jobs_meta.dart';
import '../../domain/job_posting.dart';
import '../../domain/jobs_repository.dart';
import '../../domain/repositories/saved_posting_local_store.dart';

class _JobLocal {
  const _JobLocal({
    required this.id,
    required this.title,
    required this.organization,
    required this.hireTypeId,
    required this.categoryLabel,
    required this.tags,
    required this.summary,
    required this.url,
    required this.addressOnly,
    this.applicationStart,
    this.applicationEnd,
    this.regions = const [],
  });

  final String id;
  final String title;
  final String organization;
  final String hireTypeId;
  final String categoryLabel;
  final List<String> tags;
  final String summary;
  final String url;
  final bool addressOnly;
  final String? applicationStart;
  final String? applicationEnd;
  final List<Region> regions;
}

const _jobItems = <_JobLocal>[
  _JobLocal(id: 'local_jobs_alio-public', title: '알리오 공공기관 채용공고', organization: '알리오', hireTypeId: 'public_corp', categoryLabel: '공기업·준정부', tags: ['공기업', '알리오'], summary: '공기업·준정부기관·기타 공공기관의 채용공고를 모아 보는 대표 허브입니다. 직렬·학력·전형일정·필기·면접 안내는 기관별 공고를 확인해야 하며, 청년·신입 여부는 공고 제목·자격 요건을 따릅니다.', url: 'https://job.alio.go.kr/recruit.do', addressOnly: false),
  _JobLocal(id: 'local_jobs_gosi-go', title: '국가공무원 채용시스템', organization: '인사혁신처', hireTypeId: 'public_official', categoryLabel: '공무원·공공', tags: ['공무원', '9급'], summary: '국가직 공무원 시험 일정, 공고, 응시자격·가산점 안내입니다. 일반직 공채는 18세 이상이면 응시할 수 있고 연령 상한은 없습니다. 응시자격과 필기·면접 일정은 직급·시험 종류마다 다르므로 해당 연도 공고를 기준으로 확인하세요.', url: 'https://gongmuwon.gosi.kr/intro.do', addressOnly: false),
  _JobLocal(id: 'local_jobs_work24-youth', title: '고용24 청년 job × job', organization: '한국고용정보원', hireTypeId: 'youth', categoryLabel: '청년 전용', tags: ['청년', '고용24'], summary: '고용24에서 제공하는 청년 맞춤 채용·취업 지원 정보 허브입니다. 공고 원문·접수기간·기업 정보는 각 공고 및 기업 사이트에서 최종 확인해야 합니다.', url: 'https://www.work24.go.kr', addressOnly: false),
  _JobLocal(id: 'local_jobs_work24-job-list', title: '고용24 채용정보(워크넷)', organization: '한국고용정보원', hireTypeId: 'other', categoryLabel: '기타', tags: ['신입', '채용'], summary: '민간·공공 채용공고 검색과 지역·직종 필터를 제공합니다. 청년·신입은 채용형태·경력 요건 필드로 거를 수 있으나, 지원 자격은 공고 본문으로 반드시 검증하세요.', url: 'https://www.work24.go.kr/wk/a/b/1200/retriveDtlEmpSrchList.do', addressOnly: false),
  _JobLocal(id: 'local_jobs_nps-hire', title: '국민연금공단 채용 안내', organization: '국민연금공단', hireTypeId: 'public_corp', categoryLabel: '공기업·준정부', tags: ['공기업', 'NCS'], summary: '국민연금공단 신입·경력·NCS 기반 채용 공고입니다. 전형 단계, 가산점, 서류 목록은 공단 공식 채용 페이지 공고를 기준으로 합니다.', url: 'https://www.nps.or.kr/pnsgdnc/hiregdnc/getOHAE0004M0List.do', addressOnly: false),
  _JobLocal(id: 'local_jobs_kwater-hire', title: '한국수자원공사 채용', organization: '한국수자원공사', hireTypeId: 'public_corp', categoryLabel: '공기업·준정부', tags: ['공기업'], summary: 'K-water 신입·경력직 채용 공고와 인턴 선발 안내입니다. 직무·지역·자격증 요건은 매 공고마다 다르므로 상세 URL에서 확인해야 합니다.', url: 'https://kwater.recruit-zone.co.kr/', addressOnly: false),
  _JobLocal(id: 'local_jobs_youth-intern-portal', title: '청년인턴·현장실습 정보(대표)', organization: '고용노동부·교육부 연계', hireTypeId: 'intern', categoryLabel: '인턴·체험', tags: ['인턴', '청년'], summary: '청년인턴·도제·현장실습·취업 연계 프로그램을 한곳에서 찾기 위한 안내 허브입니다. 기간·지원금·선발 인원은 운영 기관·연도별 공고가 다릅니다.', url: 'https://yw.work24.go.kr/main.do', addressOnly: false),
  _JobLocal(id: 'local_jobs_local-youth-employ', title: '지자체 청년 일자리(대표)', organization: '지방자치단체', hireTypeId: 'youth', categoryLabel: '청년 전용', tags: ['지자체', '청년'], summary: '시·도·군·구에서 운영하는 청년·신입 채용·일경험·공공근로 사업 안내입니다. 거주지·연령·학력 요건과 지원 방법은 관할 지자체 채용·청년정책 페이지에서 확인하세요.', url: 'https://www.youthcenter.go.kr/youthPolicy/ythPlcyTotalSearch?query=%EC%9D%BC%EC%9E%90%EB%A6%AC', addressOnly: false),
  _JobLocal(id: 'local_jobs_work24_api_portal', title: '고용24 채용 API 공고 목록', organization: '고용24', hireTypeId: 'other', categoryLabel: '기타', tags: ['고용24'], summary: '키가 필요한 고용24 개별 공고는 기관 페이지에서 확인하세요.', url: 'https://www.work24.go.kr', addressOnly: true, applicationStart: null, applicationEnd: null, regions: []),
];

/// 서버 없이 curated 채용 안내와 고용24 주소를 보여 준다.
class LocalJobsRepository implements JobsRepository {
  LocalJobsRepository({required SavedPostingLocalStore saved, DateTime Function()? now})
    : _saved = saved,
      _now = now ?? DateTime.now;

  final SavedPostingLocalStore _saved; // _saved
  final DateTime Function() _now; // _now

  String get _today => LocalCatalog.today(_now());

  @override
  Future<JobsMeta> fetchMeta() async => JobsMeta(
    categories: const [
      Option(value: 'public_official', label: '공무원·공공'),
      Option(value: 'public_corp', label: '공기업·준정부'),
      Option(value: 'youth', label: '청년 전용'),
      Option(value: 'new_grad', label: '신입·수습'),
      Option(value: 'intern', label: '인턴·체험'),
      Option(value: 'other', label: '기타'),
    ],
    statuses: const [
      Option(value: 'upcoming', label: '모집예정'),
      Option(value: 'open', label: '모집중'),
      Option(value: 'closed', label: '마감'),
    ],
    verdicts: [for (final v in LocalCatalog.verdicts) Option(value: v.$1, label: v.$2)],
    sorts: [for (final v in LocalCatalog.sorts) Option(value: v.$1, label: v.$2)],
    sidos: LocalCatalog.sidos,
    standards: const EligibilityStandards(year: 2026, maxHouseholdSize: 8, urbanWorkerIncome: LocalCatalog.urbanWorkerIncome),
  );

  @override
  Future<PostingPage> searchPostings({
    required JobsFilters filters,
    required ApplicantProfile profile,
    int page = 1,
    int pageSize = 20,
  }) async {
    final today = _today;
    final items = [for (final item in _jobItems) if (_matches(item, filters, profile, today)) _summary(item, profile, today)];
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safeSize;
    final slice = start >= items.length ? <PostingSummary>[] : items.sublist(start, (start + safeSize).clamp(0, items.length));
    return PostingPage(items: slice, total: items.length, page: safePage, pageSize: safeSize, totalPages: items.isEmpty ? 1 : ((items.length + safeSize - 1) ~/ safeSize), today: today);
  }

  @override
  Future<PostingDetail> getPosting(String id, {required ApplicantProfile profile}) async {
    for (final item in _jobItems) {
      if (item.id != id) continue;
      return PostingDetail(
        summary: _summary(item, profile, _today),
        sources: [PostingSource(source: item.addressOnly ? 'portal' : 'curated', sourceLabel: item.addressOnly ? '기관 목록' : '큐레이션', externalId: item.id, url: item.url, fetchedAt: _now().toUtc().toIso8601String())],
      );
    }
    throw const JobPostingNotFound();
  }

  @override
  Future<List<String>> fetchSavedIds() async {
    if (!_saved.isLoaded) await _saved.load();
    return _saved.current;
  }

  @override
  Future<SavedPostingList> fetchSaved({required ApplicantProfile profile}) async {
    final ids = await fetchSavedIds();
    final byId = {for (final item in _jobItems) item.id: item};
    final items = <PostingSummary>[];
    final missing = <String>[];
    for (final id in ids) {
      final item = byId[id];
      if (item == null) {
        missing.add(id);
      } else {
        items.add(_summary(item, profile, _today));
      }
    }
    return SavedPostingList(items: items, total: items.length, today: _today, missingIds: missing);
  }

  @override
  Future<void> savePosting(String id) async {
    final ids = await fetchSavedIds();
    if (!ids.contains(id)) await _saved.replace([id, ...ids]);
  }

  @override
  Future<void> unsavePosting(String id) async {
    await _saved.replace([for (final saved in await fetchSavedIds()) if (saved != id) saved]);
  }

  @override
  Future<List<String>> mergeSaved(List<String> ids) async {
    await _saved.replace([...ids, ...await fetchSavedIds()]);
    return _saved.current;
  }

  bool _matches(_JobLocal item, JobsFilters filters, ApplicantProfile profile, String today) {
    final summary = _summary(item, profile, today);
    if (filters.statuses.isNotEmpty && !filters.statuses.contains(summary.status.name)) return false;
    if (filters.hireTypeIds.isNotEmpty && !filters.hireTypeIds.contains(item.hireTypeId)) return false;
    if (filters.tags.isNotEmpty && item.tags.every((t) => !filters.tags.contains(t))) return false;
    if (!LocalCatalog.regionMatches(
      itemSidos: [for (final r in item.regions) r.sido],
      itemSigungus: [for (final r in item.regions) r.sigungu],
      filterSidos: filters.sidos,
      sigungu: filters.sigungu,
    )) {
      return false;
    }
    final q = filters.keyword.trim();
    if (q.isNotEmpty && !item.title.contains(q) && !item.summary.contains(q)) return false;
    if (filters.verdicts.isNotEmpty && !profile.isEmpty) {
      final verdict = summary.eligibility?.verdict.name;
      if (verdict == null || !filters.verdicts.contains(verdict)) return false;
    }
    return true;
  }

  PostingSummary _summary(_JobLocal item, ApplicantProfile profile, String today) {
    final status = LocalCatalog.statusOf(start: item.applicationStart, end: item.applicationEnd, today: today);
    final Eligibility eligibility;
    if (item.addressOnly) {
      final portal = LocalCatalog.eligibility(hasProfile: !profile.isEmpty, addressOnly: true, closed: status == 'closed');
      eligibility = Eligibility(verdict: Verdict.fromCode(portal.verdict), verdictLabel: portal.label, reasons: portal.reasons, notes: portal.notes);
    } else {
      final judged = evaluateJobsEligibility(
        hireTypeId: item.hireTypeId,
        curatedSlug: item.id.replaceFirst('local_jobs_', ''),
        applicationStart: item.applicationStart,
        applicationEnd: item.applicationEnd,
        regions: item.regions,
        profile: profile,
        today: today,
      );
      eligibility = Eligibility(
        verdict: Verdict.fromCode(judged.verdict),
        verdictLabel: jobsVerdictLabel(judged.verdict),
        reasons: judged.reasons,
        notes: judged.notes,
      );
    }
    return PostingSummary(
      id: item.id,
      title: item.title,
      organization: item.organization,
      hireTypeId: item.hireTypeId,
      categoryLabel: item.categoryLabel,
      tags: item.tags,
      status: PostingStatus.fromCode(status),
      statusLabel: status == 'upcoming' ? '모집예정' : status == 'closed' ? '마감' : '모집중',
      regionLabel: item.regions.isEmpty ? '전국' : item.regions.map((r) => r.sido).join(', '),
      regions: item.regions,
      sourceLabels: [item.addressOnly ? '기관 목록' : '큐레이션'],
      applicationStart: item.applicationStart,
      applicationEnd: item.applicationEnd,
      summary: item.summary,
      url: item.url,
      eligibility: profile.isEmpty && !item.addressOnly ? null : eligibility,
    );
  }
}
