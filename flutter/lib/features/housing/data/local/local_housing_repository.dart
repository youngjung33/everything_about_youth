import 'dart:convert';

import '../../../../core/local/catalog_cache.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/housing_filters.dart';
import '../../domain/housing_meta.dart';
import '../../domain/housing_repository.dart';
import '../../domain/notice.dart';
import '../../domain/repositories/saved_notice_local_store.dart';
import 'housing_board_fetch.dart';

/// 서버 없이 임대 공고를 채운다. 게시판·LH·마이홈 공개 목록을 가져온다.
class LocalHousingRepository implements HousingRepository {
  LocalHousingRepository({
    required SavedNoticeLocalStore saved,
    required CatalogFetcher fetcher,
    CatalogCache? cache,
    DateTime Function()? now,
  }) : _saved = saved,
       _boards = HousingBoardFetch(fetcher),
       _cache = cache,
       _now = now ?? DateTime.now;

  final SavedNoticeLocalStore _saved; // _saved
  final HousingBoardFetch _boards; // _boards
  final CatalogCache? _cache; // _cache
  final DateTime Function() _now; // _now

  List<_LocalNotice>? _items; // 한 번 모은 공고
  Future<List<_LocalNotice>>? _loading; // 동시에 들어온 목록·메타 요청이 게시판을 두 번 긁지 않게 한다
  String? _updatedAt; // 마지막 수집·캐시 시각

  static const _addressSources = [
    (
      id: 'local_lh_portal',
      title: 'LH 청약·임대 공고 목록',
      organization: '한국토지주택공사',
      sourceLabel: 'LH 분양임대공고',
      url: 'https://apply.lh.or.kr',
    ),
    (
      id: 'local_myhome_portal',
      title: '마이홈 공공주택 공고 목록',
      organization: '마이홈포털',
      sourceLabel: '마이홈',
      url: 'https://www.myhome.go.kr',
    ),
    (
      id: 'local_applyhome_portal',
      title: '청약홈 공고 목록',
      organization: '청약홈',
      sourceLabel: '청약홈',
      url: 'https://www.applyhome.co.kr',
    ),
    (
      id: 'local_sh_portal',
      title: 'SH 공고 및 공지',
      organization: '서울주택도시공사',
      sourceLabel: 'SH서울주택도시개발공사',
      url: 'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241/list.do?multi_itm_seq=2&page=1',
    ),
    (
      id: 'local_ih_portal',
      title: 'iH 입주자모집공고',
      organization: '인천도시공사',
      sourceLabel: 'iH인천도시공사',
      url: 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=notice&cate1=general&pgdiv=general&pgno=1',
    ),
    (
      id: 'local_gh_portal',
      title: 'GH 분양·임대 공고',
      organization: '경기주택도시공사',
      sourceLabel: 'GH경기주택도시공사',
      url: 'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do',
    ),
  ];

  static const _supplyTypes = [
    Option(value: 'happy_housing', label: '행복주택'),
    Option(value: 'youth_purchase_rental', label: '청년매입임대'),
    Option(value: 'national_rental', label: '국민임대'),
    Option(value: 'permanent_rental', label: '영구임대'),
    Option(value: 'jeonse_rental', label: '전세임대'),
    Option(value: 'integrated_public_rental', label: '통합공공임대'),
    Option(value: 'long_term_jeonse', label: '장기전세'),
    Option(value: 'purchase_rental', label: '매입임대'),
    Option(value: 'public_rental', label: '공공임대(10·50년)'),
    Option(value: 'public_support_rental', label: '공공지원민간임대'),
    Option(value: 'private_rental', label: '민간임대'),
    Option(value: 'public_sale', label: '공공분양'),
    Option(value: 'private_sale', label: '민간분양'),
    Option(value: 'newlywed_hope_town', label: '신혼희망타운'),
    Option(value: 'other', label: '기타'),
  ];

  Future<List<_LocalNotice>> _load() {
    if (_items != null) return Future.value(_items);
    return _loading ??= _readBoards().whenComplete(() => _loading = null);
  }

  Future<List<_LocalNotice>> _readBoards() async {
    final today = _today;
    var fetched = await _boards.load(today: today);
    final cached = _readCache();
    final merged = _mergeMissingSources(fetched, cached.items);
    if (fetched.isNotEmpty) {
      final usedCache = merged.length > fetched.length;
      _updatedAt = usedCache && cached.savedAt != null ? cached.savedAt : _now().toUtc().toIso8601String();
      fetched = merged;
      await _cache?.write(jsonEncode({
        'savedAt': _updatedAt,
        'items': [for (final row in fetched) row.toJson()],
      }));
    } else {
      fetched = cached.items;
      _updatedAt = cached.savedAt;
    }
    _items = [
      for (final row in fetched) _LocalNotice.fromBoard(row),
      for (final portal in _addressSources) _LocalNotice.portal(portal),
    ];
    return _items!;
  }

  ({List<BoardNotice> items, String? savedAt}) _readCache() {
    final raw = _cache?.read();
    if (raw == null || raw.isEmpty) return (items: const [], savedAt: null);
    try {
      final decoded = jsonDecode(raw);
      final list = decoded is List
          ? decoded
          : decoded is Map && decoded['items'] is List
          ? decoded['items'] as List
          : const [];
      final savedAt = decoded is Map && decoded['savedAt'] is String ? decoded['savedAt'] as String : null;
      if (!CatalogCache.isFresh(savedAt, _now())) return (items: const [], savedAt: null);
      return (
        items: [
          for (final item in list) ?BoardNotice.fromJson(item),
        ],
        savedAt: savedAt,
      );
    } on FormatException {
      return (items: const [], savedAt: null);
    }
  }

  List<BoardNotice> _mergeMissingSources(List<BoardNotice> fetched, List<BoardNotice> cached) {
    if (cached.isEmpty) return fetched;
    final out = [...fetched];
    for (final prefix in const ['local_sh_', 'local_ih_', 'local_gh_', 'local_applyhome_', 'local_lh_', 'local_myhome_']) {
      if (fetched.any((row) => row.id.startsWith(prefix))) continue;
      out.addAll(cached.where((row) => row.id.startsWith(prefix)));
    }
    return out;
  }

  String get _today => LocalCatalog.today(_now());

  @override
  Future<HousingMeta> fetchMeta() async {
    await _load();
    return HousingMeta(
      supplyTypes: _supplyTypes,
      housingTypes: const [
        Option(value: 'apartment', label: '아파트'),
        Option(value: 'officetel', label: '오피스텔'),
        Option(value: 'multi_family', label: '다세대·연립'),
        Option(value: 'urban_living', label: '도시형·원룸'),
        Option(value: 'other', label: '기타'),
      ],
      statuses: const [
        Option(value: 'upcoming', label: '접수예정'),
        Option(value: 'open', label: '접수중'),
        Option(value: 'closed', label: '마감'),
      ],
      verdicts: [for (final v in LocalCatalog.verdicts) Option(value: v.$1, label: v.$2)],
      sorts: [for (final v in LocalCatalog.sorts) Option(value: v.$1, label: v.$2)],
      sidos: LocalCatalog.sidos,
      standards: const EligibilityStandards(year: 2026, urbanWorkerIncome: LocalCatalog.urbanWorkerIncome),
      dataUpdatedAt: _updatedAt,
    );
  }

  @override
  Future<NoticePage> searchNotices({
    required HousingFilters filters,
    required ApplicantProfile profile,
    int page = 1,
    int pageSize = 20,
  }) async {
    final today = _today;
    final items = [
      for (final item in await _load())
        if (_matches(item, filters, profile, today)) item.summary(profile, today),
    ];
    _sort(items, filters.sort);
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safeSize;
    final slice = start >= items.length ? <NoticeSummary>[] : items.sublist(start, (start + safeSize).clamp(0, items.length));
    final totalPages = items.isEmpty ? 1 : ((items.length + safeSize - 1) ~/ safeSize);
    return NoticePage(
      items: slice,
      total: items.length,
      page: safePage,
      pageSize: safeSize,
      totalPages: totalPages,
      today: today,
    );
  }

  @override
  Future<NoticeDetail> getNotice(String id, {required ApplicantProfile profile}) async {
    final today = _today;
    for (final item in await _load()) {
      if (item.id != id) continue;
      final summary = item.summary(profile, today);
      return NoticeDetail(
        summary: summary,
        winnerAnnouncementDate: item.winnerAnnouncementDate,
        complexes: item.complexes,
        sources: [
          NoticeSource(
            sourceLabel: item.sourceLabel,
            externalId: item.id,
            url: item.url,
            fetchedAt: _updatedAt ?? _now().toUtc().toIso8601String(),
          ),
        ],
        eligibilityText: item.addressOnly ? '기관 페이지에서 최신 공고를 확인하세요.' : summary.eligibilityText,
        googleCalendarUrl: LocalCatalog.googleCalendarUrl(title: item.title, end: item.applicationEnd),
      );
    }
    throw const HousingNoticeNotFound();
  }

  @override
  Future<List<String>> fetchSavedIds() async {
    if (!_saved.isLoaded) await _saved.load();
    return _saved.current;
  }

  @override
  Future<SavedNoticeList> fetchSaved({required ApplicantProfile profile}) async {
    final ids = await fetchSavedIds();
    final today = _today;
    final byId = {for (final item in await _load()) item.id: item};
    final items = <NoticeSummary>[];
    final missing = <String>[];
    for (final id in ids) {
      final item = byId[id];
      if (item == null) {
        missing.add(id);
      } else {
        items.add(item.summary(profile, today));
      }
    }
    return SavedNoticeList(items: items, total: items.length, today: today, missingIds: missing);
  }

  @override
  Future<void> saveNotice(String id) async {
    final ids = await fetchSavedIds();
    if (ids.contains(id)) return;
    await _saved.replace([id, ...ids]);
  }

  @override
  Future<void> unsaveNotice(String id) async {
    final ids = await fetchSavedIds();
    await _saved.replace([for (final saved in ids) if (saved != id) saved]);
  }

  @override
  Future<List<String>> mergeSaved(List<String> ids) async {
    final current = await fetchSavedIds();
    final merged = <String>[...ids, ...current];
    await _saved.replace(merged);
    return _saved.current;
  }

  bool _matches(_LocalNotice item, HousingFilters filters, ApplicantProfile profile, String today) {
    final summary = item.summary(profile, today);
    if (filters.statuses.isNotEmpty && !filters.statuses.contains(summary.status.name)) return false;
    if (filters.supplyTypes.isNotEmpty && !filters.supplyTypes.contains(item.supplyType)) return false;
    if (filters.housingTypes.isNotEmpty && item.housingTypes.isNotEmpty && item.housingTypes.every((t) => !filters.housingTypes.contains(t))) {
      return false;
    }
    if (!LocalCatalog.regionMatches(
      itemSidos: [if (item.sido != null) item.sido!],
      itemSigungus: [item.sigungu],
      filterSidos: filters.sidos,
      sigungu: filters.sigungu,
    )) {
      return false;
    }
    if (filters.maxDepositMan != null && item.minDeposit != null && item.minDeposit! > filters.maxDepositMan! * 10000) {
      return false;
    }
    if (filters.maxRentMan != null && item.minMonthlyRent != null && item.minMonthlyRent! > filters.maxRentMan! * 10000) {
      return false;
    }
    if (filters.minArea != null && item.maxAreaM2 != null && item.maxAreaM2! < filters.minArea!) return false;
    if (filters.maxArea != null && item.minAreaM2 != null && item.minAreaM2! > filters.maxArea!) return false;
    final q = filters.keyword.trim();
    if (q.isNotEmpty && !item.title.contains(q) && !item.organization.contains(q)) return false;
    if (filters.verdicts.isNotEmpty && profile.isEmpty == false) {
      final verdict = summary.eligibility?.verdict.name;
      if (verdict == null || !filters.verdicts.contains(verdict)) return false;
    }
    return true;
  }

  void _sort(List<NoticeSummary> items, String sort) {
    items.sort((a, b) {
      if (sort == 'latest') {
        return (b.announcementDate ?? '').compareTo(a.announcementDate ?? '');
      }
      return (a.applicationEnd ?? '9999').compareTo(b.applicationEnd ?? '9999');
    });
  }
}

class _LocalNotice {
  _LocalNotice({
    required this.id,
    required this.title,
    required this.organization,
    required this.sourceLabel,
    required this.supplyType,
    required this.supplyTypeLabel,
    required this.url,
    required this.addressOnly,
    this.sido,
    this.sigungu,
    this.announcementDate,
    this.winnerAnnouncementDate,
    this.applicationStart,
    this.applicationEnd,
    this.receptionClosed = false,
    this.eligibilityText,
    this.totalHouseholds,
    this.housingTypes = const [],
    this.housingTypeLabels = const [],
    this.minDeposit,
    this.minMonthlyRent,
    this.minAreaM2,
    this.maxAreaM2,
  });

  factory _LocalNotice.fromBoard(BoardNotice row) => _LocalNotice(
    id: row.id,
    title: row.title,
    organization: row.organization,
    sourceLabel: row.sourceLabel,
    supplyType: row.supplyType,
    supplyTypeLabel: row.supplyTypeLabel,
    url: row.url,
    addressOnly: false,
    sido: row.sido,
    sigungu: row.sigungu,
    announcementDate: row.announcementDate ?? row.postedDate,
    winnerAnnouncementDate: row.winnerAnnouncementDate,
    applicationStart: row.applicationStart,
    applicationEnd: row.applicationEnd,
    receptionClosed: row.receptionClosed,
    eligibilityText: row.eligibilityText,
    totalHouseholds: row.totalHouseholds,
    housingTypes: row.housingTypes,
    housingTypeLabels: row.housingTypeLabels,
    minDeposit: row.minDeposit,
    minMonthlyRent: row.minMonthlyRent,
    minAreaM2: row.minAreaM2,
    maxAreaM2: row.maxAreaM2,
  );

  factory _LocalNotice.portal(({String id, String title, String organization, String sourceLabel, String url}) portal) =>
      _LocalNotice(
        id: portal.id,
        title: portal.title,
        organization: portal.organization,
        sourceLabel: portal.sourceLabel,
        supplyType: 'other',
        supplyTypeLabel: '기타',
        url: portal.url,
        addressOnly: true,
      );

  final String id; // id
  final String title; // title
  final String organization; // organization
  final String sourceLabel; // sourceLabel
  final String supplyType; // supplyType
  final String supplyTypeLabel; // supplyTypeLabel
  final String url; // url
  final bool addressOnly; // 기관 주소만 있는 포털 행
  final String? sido; // sido
  final String? sigungu; // sigungu
  final String? announcementDate; // announcementDate
  final String? winnerAnnouncementDate; // winnerAnnouncementDate
  final String? applicationStart; // applicationStart
  final String? applicationEnd; // applicationEnd
  final bool receptionClosed; // 목록이 접수마감이면 true
  final String? eligibilityText; // eligibilityText
  final int? totalHouseholds; // totalHouseholds
  final List<String> housingTypes; // housingTypes
  final List<String> housingTypeLabels; // housingTypeLabels
  final int? minDeposit; // minDeposit
  final int? minMonthlyRent; // minMonthlyRent
  final double? minAreaM2; // minAreaM2
  final double? maxAreaM2; // maxAreaM2

  List<Complex> get complexes {
    if (minDeposit == null && minMonthlyRent == null && minAreaM2 == null && totalHouseholds == null) {
      return const [];
    }
    return [
      Complex(
        name: title,
        housingTypeLabel: housingTypeLabels.isEmpty ? supplyTypeLabel : housingTypeLabels.first,
        households: totalHouseholds,
        region: sido == null ? null : Region(sido: sido!, sigungu: sigungu),
        units: [
          UnitType(
            exclusiveAreaM2: minAreaM2,
            households: totalHouseholds,
            deposit: minDeposit,
            monthlyRent: minMonthlyRent,
          ),
        ],
      ),
    ];
  }

  NoticeSummary summary(ApplicantProfile profile, String today) {
    final status = LocalCatalog.statusOf(
      start: applicationStart,
      end: applicationEnd,
      today: today,
      receptionClosed: receptionClosed,
    );
    Eligibility? eligibility;
    if (addressOnly) {
      final portal = LocalCatalog.eligibility(hasProfile: !profile.isEmpty, addressOnly: true, closed: status == 'closed');
      eligibility = Eligibility(
        verdict: Verdict.fromCode(portal.verdict),
        verdictLabel: portal.label,
        reasons: portal.reasons,
        notes: portal.notes,
      );
    } else if (!profile.isEmpty) {
      final judged = evaluateHousingEligibility(
        supplyType: supplyType,
        applicationStart: applicationStart,
        applicationEnd: applicationEnd,
        receptionClosed: receptionClosed,
        profile: profile,
        today: today,
      );
      eligibility = Eligibility(
        verdict: Verdict.fromCode(judged.verdict),
        verdictLabel: housingVerdictLabel(judged.verdict),
        reasons: judged.reasons,
        notes: judged.notes,
      );
    }
    return NoticeSummary(
      id: id,
      title: title,
      organization: organization,
      supplyType: supplyType,
      supplyTypeLabel: supplyTypeLabel,
      housingTypeLabels: housingTypeLabels,
      status: NoticeStatus.fromCode(status),
      statusLabel: switch (status) {
        'upcoming' => '접수예정',
        'closed' => '마감',
        _ => '접수중',
      },
      dday: LocalCatalog.dday(status: status, start: applicationStart, end: applicationEnd, today: today),
      regions: [if (sido != null) Region(sido: sido!, sigungu: sigungu)],
      regionLabel: sido == null
          ? '전국'
          : LocalCatalog.regionLabel([(sido: sido!, sigungu: sigungu)]),
      sourceLabels: [sourceLabel],
      announcementDate: announcementDate,
      applicationStart: applicationStart,
      applicationEnd: applicationEnd,
      totalHouseholds: totalHouseholds,
      minDeposit: minDeposit,
      minMonthlyRent: minMonthlyRent,
      minAreaM2: minAreaM2,
      maxAreaM2: maxAreaM2,
      url: url,
      eligibilityText: addressOnly ? '기관 페이지에서 최신 공고를 확인하세요.' : eligibilityText,
      eligibility: eligibility,
    );
  }
}
