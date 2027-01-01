import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/finance_filters.dart';
import '../../domain/finance_meta.dart';
import '../../domain/finance_scheme.dart';
import '../../domain/finance_repository.dart';
import '../../domain/repositories/saved_scheme_local_store.dart';

class _FinanceLocal {
  const _FinanceLocal({
    required this.id,
    required this.title,
    required this.organization,
    required this.productTypeId,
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
  final String productTypeId;
  final String categoryLabel;
  final List<String> tags;
  final String summary;
  final String url;
  final bool addressOnly;
  final String? applicationStart;
  final String? applicationEnd;
  final List<Region> regions;
}

const _financeItems = <_FinanceLocal>[
  _FinanceLocal(id: 'local_finance_hf-youth-jeonse', title: '청년전용 버팀목전세자금', organization: '주택도시기금', productTypeId: 'jeonse_loan', categoryLabel: '전세·주택자금대출', tags: ['전세', '청년', '버팀목'], summary: '만 19~34세 무주택 청년 세대주를 위한 주택도시기금 전세자금 대출입니다. 대출 한도는 임차보증금·소득·자산에 따라 달라지며, 기금e든든 또는 수탁은행에서 신청합니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://nhuf.molit.go.kr/FP/FP05/FP0502/FP05020301.jsp', addressOnly: false),
  _FinanceLocal(id: 'local_finance_butimok-loan', title: '버팀목 전세자금대출', organization: '주택도시기금', productTypeId: 'jeonse_loan', categoryLabel: '전세·주택자금대출', tags: ['전세', '버팀목'], summary: '중·저소득층, 신혼·다자녀·한부모 등 계층별 버팀목 전세자금 대출입니다. 소득·자산·무주택 요건과 임차보증금 상한이 계층마다 다르며, 우대금리·보증료 감면이 붙을 수 있습니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://nhuf.molit.go.kr/FP/FP05/FP0502/FP05020101.jsp', addressOnly: false),
  _FinanceLocal(id: 'local_finance_hug-deposit-loan', title: '전세보증금 반환보증·임대보증금 대출', organization: '주택도시보증공사', productTypeId: 'lease_deposit', categoryLabel: '임대보증금', tags: ['보증금', 'HUG'], summary: '전세 계약 종료 시 보증금 반환을 돕는 HUG 보증과, 전세·월세 보증금 마련을 위한 대출·보증 상품 안내입니다. 임차인·임대인 요건, 보증 한도, 수수료를 상품별로 확인해야 합니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://www.khug.or.kr/hug/web/ig/dr/igdr000001.jsp', addressOnly: false),
  _FinanceLocal(id: 'local_finance_cheongyak-savings', title: '주택청약종합저축', organization: '청약홈', productTypeId: 'housing_savings', categoryLabel: '청약·주택저축', tags: ['청약', '저축'], summary: '주택 청약을 위해 가입하는 주택청약종합저축입니다. 청약저축은 2015-09-01부터 신규 가입이 중단되었고, 가입 자격·납입 방식·청약 순위는 청약홈 안내를 기준으로 확인합니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://www.applyhome.co.kr/ar/ara/selectSubscrptIntroBnkbView.do', addressOnly: false),
  _FinanceLocal(id: 'local_finance_youth-cheongyak', title: '청년 주택드림 청약통장', organization: '주택도시기금', productTypeId: 'housing_savings', categoryLabel: '청약·주택저축', tags: ['청년', '청약통장'], summary: '만 19~34세 등 청년 대상 청약통장(주택드림)으로, 가입·납입 후 청년 우선공급·금리·소득공제 혜택이 연계될 수 있습니다. 소득·무주택·기존 주택 소유 이력을 확인해야 합니다. 2024-02-21부터 가입할 수 있습니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://nhuf.molit.go.kr/FP/FP07/FP0701/FP07010301.jsp', addressOnly: false, applicationStart: '2024-02-21'),
  _FinanceLocal(id: 'local_finance_local-jeonse-support', title: '지자체 청년 전·월세 지원(대표)', organization: '지방자치단체', productTypeId: 'lease_deposit', categoryLabel: '임대보증금', tags: ['월세', '전세', '지자체'], summary: '시·도·군·구에서 운영하는 청년 전·월세 한시 지원·대출 연계 사업을 묶어 안내합니다. 거주지(학교·직장·주민등록), 연령, 소득·학적 요건과 지원 금액·횟수는 지자체마다 다릅니다. 거주지 관할 지자체 공고를 확인하세요. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://www.youthcenter.go.kr', addressOnly: false),
  _FinanceLocal(id: 'local_finance_income-tax-deduction', title: '주택청약저축 소득공제', organization: '국세청', productTypeId: 'tax_benefit', categoryLabel: '세금·소득공제', tags: ['소득공제', '세금'], summary: '주택청약종합저축·청약저축 납입액에 대한 소득·세액 공제입니다. 공제 한도(연 240만 원 등), 총급여 요건, 다른 주택 관련 공제와의 중복 여부를 과세연도 기준으로 확인해야 합니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://www.nts.go.kr', addressOnly: false),
  _FinanceLocal(id: 'local_finance_hf-guarantee', title: '주택금융 보증(주택담보대출·전세)', organization: '한국주택금융공사', productTypeId: 'guarantee', categoryLabel: '보증·보증보험', tags: ['보증', 'HF'], summary: 'HF 보증을 통해 주택담보대출·전세자금대출 등을 이용하는 구조입니다. 보증 한도, 보증료, 연계 대출 금리는 차주 소득·담보·LTV에 따라 달라집니다. 상시 신청이며 접수 마감일은 없습니다.', url: 'https://bank.hf.go.kr/', addressOnly: false),
  _FinanceLocal(id: 'local_finance_ontong_portal', title: '온통청년 금융·주거 정책 목록', organization: '온통청년', productTypeId: 'other', categoryLabel: '기타', tags: ['온통'], summary: '키가 필요한 온통 금융 정책은 기관 페이지에서 확인하세요.', url: 'https://www.youthcenter.go.kr', addressOnly: true, applicationEnd: null, regions: []),
];

/// 서버 없이 curated 제도와 온통 주소 항목을 보여 준다.
class LocalFinanceRepository implements FinanceRepository {
  LocalFinanceRepository({required SavedSchemeLocalStore saved, DateTime Function()? now})
    : _saved = saved,
      _now = now ?? DateTime.now;

  final SavedSchemeLocalStore _saved; // _saved
  final DateTime Function() _now; // _now

  String get _today => LocalCatalog.today(_now());

  @override
  Future<FinanceMeta> fetchMeta() async => FinanceMeta(
    categories: const [
      Option(value: 'jeonse_loan', label: '전세·주택자금대출'),
      Option(value: 'lease_deposit', label: '임대보증금'),
      Option(value: 'housing_savings', label: '청약·주택저축'),
      Option(value: 'guarantee', label: '보증·보증보험'),
      Option(value: 'tax_benefit', label: '세금·소득공제'),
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
  Future<SchemePage> searchSchemes({
    required FinanceFilters filters,
    required ApplicantProfile profile,
    int page = 1,
    int pageSize = 20,
  }) async {
    final today = _today;
    final items = [for (final item in _financeItems) if (_matches(item, filters, profile, today)) _summary(item, profile, today)];
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safeSize;
    final slice = start >= items.length ? <SchemeSummary>[] : items.sublist(start, (start + safeSize).clamp(0, items.length));
    return SchemePage(items: slice, total: items.length, page: safePage, pageSize: safeSize, totalPages: items.isEmpty ? 1 : ((items.length + safeSize - 1) ~/ safeSize), today: today);
  }

  @override
  Future<SchemeDetail> getScheme(String id, {required ApplicantProfile profile}) async {
    for (final item in _financeItems) {
      if (item.id != id) continue;
      return SchemeDetail(
        summary: _summary(item, profile, _today),
        sources: [SchemeSource(source: item.addressOnly ? 'portal' : 'curated', sourceLabel: item.addressOnly ? '기관 목록' : '큐레이션', externalId: item.id, url: item.url, fetchedAt: _now().toUtc().toIso8601String())],
        googleCalendarUrl: LocalCatalog.googleCalendarUrl(title: item.title, end: item.applicationEnd),
      );
    }
    throw const FinanceSchemeNotFound();
  }

  @override
  Future<List<String>> fetchSavedIds() async {
    if (!_saved.isLoaded) await _saved.load();
    return _saved.current;
  }

  @override
  Future<SavedSchemeList> fetchSaved({required ApplicantProfile profile}) async {
    final ids = await fetchSavedIds();
    final byId = {for (final item in _financeItems) item.id: item};
    final items = <SchemeSummary>[];
    final missing = <String>[];
    for (final id in ids) {
      final item = byId[id];
      if (item == null) {
        missing.add(id);
      } else {
        items.add(_summary(item, profile, _today));
      }
    }
    return SavedSchemeList(items: items, total: items.length, today: _today, missingIds: missing);
  }

  @override
  Future<void> saveScheme(String id) async {
    final ids = await fetchSavedIds();
    if (!ids.contains(id)) await _saved.replace([id, ...ids]);
  }

  @override
  Future<void> unsaveScheme(String id) async {
    await _saved.replace([for (final saved in await fetchSavedIds()) if (saved != id) saved]);
  }

  @override
  Future<List<String>> mergeSaved(List<String> ids) async {
    await _saved.replace([...ids, ...await fetchSavedIds()]);
    return _saved.current;
  }

  bool _matches(_FinanceLocal item, FinanceFilters filters, ApplicantProfile profile, String today) {
    final summary = _summary(item, profile, today);
    if (filters.statuses.isNotEmpty && !filters.statuses.contains(summary.status.name)) return false;
    if (filters.productTypeIds.isNotEmpty && !filters.productTypeIds.contains(item.productTypeId)) return false;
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

  SchemeSummary _summary(_FinanceLocal item, ApplicantProfile profile, String today) {
    final status = LocalCatalog.statusOf(start: item.applicationStart, end: item.applicationEnd, today: today);
    final Eligibility eligibility;
    if (item.addressOnly) {
      final portal = LocalCatalog.eligibility(hasProfile: !profile.isEmpty, addressOnly: true, closed: status == 'closed');
      eligibility = Eligibility(verdict: Verdict.fromCode(portal.verdict), verdictLabel: portal.label, reasons: portal.reasons, notes: portal.notes);
    } else {
      final judged = evaluateFinanceEligibility(
        productTypeId: item.productTypeId,
        applicationStart: item.applicationStart,
        applicationEnd: item.applicationEnd,
        regions: item.regions,
        profile: profile,
        today: today,
      );
      eligibility = Eligibility(
        verdict: Verdict.fromCode(judged.verdict),
        verdictLabel: financeVerdictLabel(judged.verdict),
        reasons: judged.reasons,
        notes: judged.notes,
      );
    }
    return SchemeSummary(
      id: item.id,
      title: item.title,
      organization: item.organization,
      productTypeId: item.productTypeId,
      categoryLabel: item.categoryLabel,
      tags: item.tags,
      status: SchemeStatus.fromCode(status),
      statusLabel: status == 'upcoming' ? '신청예정' : status == 'closed' ? '마감' : '신청중',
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
