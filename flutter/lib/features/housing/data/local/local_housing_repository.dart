import 'dart:async';
import 'dart:convert';

import '../../../../core/local/catalog_cache.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/iso_date.dart';
import '../../../../core/local/local_catalog.dart';
import '../../domain/applicant_profile.dart';
import '../../domain/eligibility/evaluate.dart';
import '../../domain/failures.dart';
import '../../domain/housing_filters.dart';
import '../../domain/housing_meta.dart';
import '../../domain/housing_repository.dart';
import '../../domain/notice.dart';
import '../../domain/refreshable_catalog.dart';
import '../../domain/repositories/saved_notice_local_store.dart';
import 'housing_board_fetch.dart';
import 'supply_details.dart';

/// 서버 없이 임대 공고를 채운다. 게시판·LH·마이홈 공개 목록을 가져온다.
class LocalHousingRepository implements HousingRepository, RefreshableCatalog {
  LocalHousingRepository({
    required SavedNoticeLocalStore saved,
    required CatalogFetcher fetcher,
    CatalogCache? cache,
    CatalogCache? savedCache,
    this.serveCacheFirst = false,
    DateTime Function()? now,
  }) : _saved = saved,
       _boards = HousingBoardFetch(fetcher, parseInBackground: fetcher is HttpCatalogFetcher),
       _cache = cache,
       _savedCache = savedCache,
       _now = now ?? DateTime.now;

  final SavedNoticeLocalStore _saved; // _saved
  final HousingBoardFetch _boards; // _boards
  final CatalogCache? _cache; // _cache
  final DateTime Function() _now; // _now

  final CatalogCache? _savedCache; // 관심 공고 보관본
  final bool serveCacheFirst; // 캐시를 먼저 보여주고 뒤에서 갱신
  final _updates = StreamController<void>.broadcast(); // 갱신 알림
  List<BoardNotice> _rows = const []; // 현재 공고 원본
  Map<String, BoardNotice>? _kept; // 관심 id 별 보관본
  bool _fetchedOnce = false; // 이번 실행에서 수집했는지
  List<_LocalNotice>? _items; // 한 번 모은 공고
  Future<bool>? _loading; // 동시에 들어온 목록·메타 요청이 게시판을 두 번 긁지 않게 한다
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

  /// 캐시 형식. 바뀌면 직전 상세를 재사용하지 않는다.
  static const cacheVersion = 2;

  /// 이 시간 안에 받은 목록은 다시 수집하지 않는다.
  static const refreshAfter = Duration(minutes: 30);

  Future<List<_LocalNotice>> _load() {
    if (_items != null) return Future.value(_items);
    if (_loading != null) return _loading!.then((_) => _items!);
    if (serveCacheFirst && _cache != null) {
      final cached = _readCache();
      if (cached.items.isNotEmpty) {
        _rows = cached.items;
        _updatedAt = cached.savedAt;
        _items = _compose(_rows);
        final age = _now().toUtc().difference(DateTime.parse(cached.savedAt!).toUtc());
        if (age >= refreshAfter || cached.version != cacheVersion) {
          _start(cached).then((changed) {
            if (changed && !_updates.isClosed) _updates.add(null);
          }, onError: (Object _) {});
        }
        return Future.value(_items);
      }
    }
    return _start(_readCache()).then((_) => _items!);
  }

  @override
  Stream<void> get updates => _updates.stream;

  @override
  Future<void> refresh() async {
    final cached = _readCache();
    final changed = await _start(cached);
    if (changed && !_updates.isClosed) _updates.add(null);
  }

  Future<bool> _start(_Cached cached) => _loading ??= _readBoards(cached).whenComplete(() => _loading = null);

  List<_LocalNotice> _compose(List<BoardNotice> rows) {
    final present = {for (final row in rows) row.source};
    return [
      for (final row in rows) _LocalNotice.fromBoard(row),
      // 수집하지 못한 기관만 포털 주소로 대신한다.
      for (final portal in _addressSources)
        if (!present.contains(BoardNotice.sourceOf(portal.id))) _LocalNotice.portal(portal),
    ];
  }

  Future<bool> _readBoards(_Cached cached) async {
    final today = _today;
    final previous = _rows.isNotEmpty ? _rows : cached.items;
    final reusable = cached.version == cacheVersion || (_rows.isNotEmpty && _fetchedOnce)
        ? previous
        : const <BoardNotice>[];
    // 만료된 캐시라도 관심 공고는 건져 둔다.
    await _rememberSaved(_readCache(ignoreAge: true).items);
    final result = await _boards.collect(today: today, previous: reusable);
    if (result.items.isEmpty) {
      _rows = previous;
      _updatedAt ??= cached.savedAt;
      _items = _compose(_rows);
      return false;
    }
    final now = _now().toUtc().toIso8601String();
    final merged = _merge(result, previous, today);
    final sourceAt = <String, String>{};
    for (final source in {for (final row in merged) row.source}) {
      final fresh = result.items.any((row) => row.source == source);
      sourceAt[source] = fresh ? now : (cached.sourceAt[source] ?? cached.savedAt ?? now);
    }
    _rows = merged;
    _fetchedOnce = true;
    _updatedAt = now;
    _items = _compose(merged);
    await _rememberSaved(merged);
    try {
      await _cache?.write(
        jsonEncode({
          'version': cacheVersion,
          'savedAt': now,
          'sourceAt': sourceAt,
          'items': [for (final row in merged) row.toJson()],
        }),
      );
    } on Object {
      // 저장에 실패해도 이번 실행에서는 받은 목록을 쓴다.
    }
    return true;
  }

  List<BoardNotice> _merge(BoardFetchResult result, List<BoardNotice> previous, String today) {
    if (previous.isEmpty) return result.items;
    final seen = {
      for (final row in result.items) ...[row.id, ...row.aliases],
    };
    final present = {for (final row in result.items) row.source};
    final keep = shiftIsoDate(today, -HousingBoardFetch.closedKeepDays);
    final out = [...result.items];
    for (final old in previous) {
      if (seen.contains(old.id) || old.aliases.any(seen.contains)) continue;
      final source = old.source;
      if (!present.contains(source) || !result.complete.contains(source) || result.failedIds.contains(old.id)) {
        out.add(old);
      } else if (old.isClosed(today)) {
        if ((old.applicationEnd ?? old.postedDate ?? '').compareTo(keep) >= 0) out.add(old);
      } else if (source == 'myhome' || source == 'lh') {
        // 모집 목록을 끝까지 읽었는데 사라졌으면 마감된 것이다.
        out.add(old.copyWith(receptionClosed: true));
      }
    }
    return out;
  }

  _Cached _readCache({bool ignoreAge = false}) {
    final raw = _cache?.read();
    if (raw == null || raw.isEmpty) return const _Cached();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['items'] is! List) return const _Cached();
      final savedAt = decoded['savedAt'] is String ? decoded['savedAt'] as String : null;
      if (!ignoreAge && !CatalogCache.isFresh(savedAt, _now())) return const _Cached();
      final sourceAt = <String, String>{
        if (decoded['sourceAt'] is Map)
          for (final e in (decoded['sourceAt'] as Map).entries)
            if (e.value is String) '${e.key}': e.value as String,
      };
      return _Cached(
        items: [
          for (final item in decoded['items'] as List)
            if (BoardNotice.fromJson(item) case final row?)
              if (ignoreAge || CatalogCache.isFresh(sourceAt[row.source] ?? savedAt, _now())) row,
        ],
        savedAt: savedAt,
        sourceAt: sourceAt,
        version: decoded['version'] is int ? decoded['version'] as int : 1,
      );
    } on FormatException {
      return const _Cached();
    }
  }

  Map<String, BoardNotice> _savedRows() {
    if (_kept != null) return _kept!;
    final kept = <String, BoardNotice>{};
    final raw = _savedCache?.read();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final e in decoded.entries) {
            final row = BoardNotice.fromJson(e.value);
            if (row != null) kept['${e.key}'] = row;
          }
        }
      } on FormatException {
        // 손상된 보관본은 다음 수집 때 다시 채운다.
      }
    }
    return _kept = kept;
  }

  /// 관심 공고는 수집 범위에서 빠져도 보이도록 따로 보관한다.
  Future<void> _rememberSaved(List<BoardNotice> rows) async {
    final ids = (await fetchSavedIds()).toSet();
    final kept = _savedRows();
    var changed = kept.keys.any((id) => !ids.contains(id));
    kept.removeWhere((id, _) => !ids.contains(id));
    if (ids.isNotEmpty) {
      for (final row in rows) {
        for (final id in [row.id, ...row.aliases]) {
          if (ids.contains(id) && !identical(kept[id], row)) {
            kept[id] = row;
            changed = true;
          }
        }
      }
    }
    if (_savedCache == null || !changed) return;
    try {
      await _savedCache.write(jsonEncode({for (final e in kept.entries) e.key: e.value.toJson()}));
    } on Object {
      // 메모리 보관본으로 계속한다.
    }
  }

  _LocalNotice? _find(List<_LocalNotice> items, String id) {
    for (final item in items) {
      if (item.id == id || item.aliases.contains(id)) return item;
    }
    for (final portal in _addressSources) {
      if (portal.id == id) return _LocalNotice.portal(portal);
    }
    final kept = _savedRows()[id];
    return kept == null ? null : _LocalNotice.fromBoard(kept);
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
    final slice = start >= items.length
        ? <NoticeSummary>[]
        : items.sublist(start, (start + safeSize).clamp(0, items.length));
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
    final item = _find(await _load(), id);
    if (item != null) {
      // 비회원 저장은 저장소를 거치지 않으므로 조회할 때 보관한다.
      if ((await fetchSavedIds()).contains(id)) await _rememberSaved(_rows);
      final summary = item.summary(profile, today, id: id);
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
    final all = await _load();
    final items = <NoticeSummary>[];
    for (final id in ids) {
      final item = _find(all, id);
      if (item != null) items.add(item.summary(profile, today, id: id));
    }
    return SavedNoticeList(items: items, total: items.length, today: today);
  }

  @override
  Future<void> saveNotice(String id) async {
    final ids = await fetchSavedIds();
    if (ids.contains(id)) return;
    await _saved.replace([id, ...ids]);
    await _rememberSaved(_rows);
  }

  @override
  Future<void> unsaveNotice(String id) async {
    final ids = await fetchSavedIds();
    await _saved.replace([
      for (final saved in ids)
        if (saved != id) saved,
    ]);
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
    if (filters.housingTypes.isNotEmpty &&
        item.housingTypes.isNotEmpty &&
        item.housingTypes.every((t) => !filters.housingTypes.contains(t))) {
      return false;
    }
    if (!LocalCatalog.regionMatches(
      itemSidos: item.sidos,
      itemSigungus: [item.sidos.length > 1 ? null : item.sigungu],
      filterSidos: filters.sidos,
      sigungu: filters.sigungu,
    )) {
      return false;
    }
    if (filters.maxDepositMan != null && item.minDeposit != null && item.minDeposit! > filters.maxDepositMan! * 10000) {
      return false;
    }
    if (filters.maxRentMan != null &&
        item.minMonthlyRent != null &&
        item.minMonthlyRent! > filters.maxRentMan! * 10000) {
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
      final ac = a.status == NoticeStatus.closed, bc = b.status == NoticeStatus.closed;
      if (ac != bc) return ac ? 1 : -1;
      // 마감된 공고는 최근에 끝난 것부터 보여준다.
      if (ac) return (b.applicationEnd ?? '').compareTo(a.applicationEnd ?? '');
      return (a.applicationEnd ?? '9999').compareTo(b.applicationEnd ?? '9999');
    });
  }
}

class _Cached {
  const _Cached({this.items = const [], this.savedAt, this.sourceAt = const {}, this.version = 0});
  final List<BoardNotice> items; // 공고
  final String? savedAt; // 저장 시각
  final Map<String, String> sourceAt; // 출처별 마지막 성공 시각
  final int version; // 형식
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
    this.sidos = const [],
    this.address,
    this.units = const [],
    this.aliases = const [],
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
    sidos: row.regions,
    address: row.address,
    units: row.units,
    aliases: row.aliases,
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

  factory _LocalNotice.portal(
    ({String id, String title, String organization, String sourceLabel, String url}) portal,
  ) => _LocalNotice(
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
  final List<String> sidos; // 시도
  final String? address; // 소재지
  final List<BoardUnit> units; // 주택형
  final List<String> aliases; // 합쳐진 id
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
    if (units.isEmpty &&
        address == null &&
        minDeposit == null &&
        minMonthlyRent == null &&
        minAreaM2 == null &&
        totalHouseholds == null) {
      return const [];
    }
    return [
      Complex(
        name: title,
        housingTypeLabel: housingTypeLabels.isEmpty ? supplyTypeLabel : housingTypeLabels.first,
        households: totalHouseholds,
        address: address,
        region: sidos.isEmpty ? null : Region(sido: sidos.first, sigungu: sigungu),
        units: units.isNotEmpty
            ? [
                for (final u in units)
                  UnitType(
                    name: u.name,
                    exclusiveAreaM2: u.area,
                    households: u.households,
                    deposit: u.deposit,
                    monthlyRent: u.rent,
                  ),
              ]
            : [
                if (minDeposit != null || minMonthlyRent != null || minAreaM2 != null || totalHouseholds != null)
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

  NoticeSummary summary(ApplicantProfile profile, String today, {String? id}) {
    final status = LocalCatalog.statusOf(
      start: applicationStart,
      end: applicationEnd,
      today: today,
      receptionClosed: receptionClosed,
    );
    Eligibility? eligibility;
    if (addressOnly) {
      final portal = LocalCatalog.eligibility(
        hasProfile: !profile.isEmpty,
        addressOnly: true,
        closed: status == 'closed',
      );
      eligibility = Eligibility(
        verdict: Verdict.fromCode(portal.verdict),
        verdictLabel: portal.label,
        reasons: portal.reasons,
        notes: portal.notes,
      );
    } else if (!profile.isEmpty) {
      final judged = evaluateHousingEligibility(
        supplyType: supplyType,
        announcementDate: announcementDate,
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
      id: id ?? this.id,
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
      regions: [for (final s in sidos) Region(sido: s, sigungu: sidos.length > 1 ? null : sigungu)],
      regionLabel: LocalCatalog.regionLabel([
        for (final s in sidos) (sido: s, sigungu: sidos.length > 1 ? null : sigungu),
      ]),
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
