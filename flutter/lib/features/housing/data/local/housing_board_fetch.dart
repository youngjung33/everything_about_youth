import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../core/local/board_text.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/document_text.dart';
import '../../../../core/local/iso_date.dart';
import 'housing_attachments.dart';
import 'local_regions.dart';
import 'official_period_reader.dart';
import 'supply_details.dart';

/// 게시판에서 읽은 공고 한 줄.
class BoardNotice {
  const BoardNotice({
    required this.id,
    required this.title,
    required this.organization,
    required this.sourceLabel,
    required this.sido,
    required this.url,
    this.sidos = const [],
    this.sigungu,
    this.address,
    this.postedDate,
    this.announcementDate,
    this.winnerAnnouncementDate,
    this.applicationStart,
    this.applicationEnd,
    this.receptionClosed = false,
    this.eligibilityText,
    this.totalHouseholds,
    this.minDeposit,
    this.minMonthlyRent,
    this.minAreaM2,
    this.maxAreaM2,
    this.supplyType = 'other',
    this.supplyTypeLabel = '기타',
    this.housingTypes = const [],
    this.housingTypeLabels = const [],
    this.units = const [],
    this.aliases = const [],
    this.checkedAt,
  });

  final String id; // id
  final String title; // title
  final String organization; // organization
  final String sourceLabel; // sourceLabel
  final String sido; // 대표 시도. 전국·미상이면 빈 문자열
  final List<String> sidos; // 걸친 시도 전체
  final String? sigungu; // sigungu
  final String? address; // 소재지
  final String url; // url
  final String? postedDate; // postedDate
  final String? announcementDate; // announcementDate
  final String? winnerAnnouncementDate; // winnerAnnouncementDate
  final String? applicationStart; // applicationStart
  final String? applicationEnd; // applicationEnd
  final bool receptionClosed; // 목록이 접수마감이면 true
  final String? eligibilityText; // eligibilityText
  final int? totalHouseholds; // totalHouseholds
  final int? minDeposit; // minDeposit
  final int? minMonthlyRent; // minMonthlyRent
  final double? minAreaM2; // minAreaM2
  final double? maxAreaM2; // maxAreaM2
  final String supplyType; // supplyType
  final String supplyTypeLabel; // supplyTypeLabel
  final List<String> housingTypes; // housingTypes
  final List<String> housingTypeLabels; // housingTypeLabels
  final List<BoardUnit> units; // 주택형
  final List<String> aliases; // 합쳐진 중복 공고 id
  final String? checkedAt; // 상세를 마지막으로 읽은 날

  /// 이 공고가 걸친 시도. 비어 있으면 전국.
  List<String> get regions => sidos.isNotEmpty ? sidos : knownSidos([sido]);

  /// `local_sh_` 같은 출처 접두어.
  String get source => sourceOf(id);

  static String sourceOf(String id) {
    final parts = id.split('_');
    return parts.length > 2 ? parts[1] : '';
  }

  bool isClosed(String today) => receptionClosed || (applicationEnd != null && applicationEnd!.compareTo(today) < 0);

  BoardNotice copyWith({
    List<String>? sidos,
    String? sigungu,
    String? address,
    String? winnerAnnouncementDate,
    String? applicationStart,
    bool? receptionClosed,
    String? eligibilityText,
    int? totalHouseholds,
    int? minDeposit,
    int? minMonthlyRent,
    double? minAreaM2,
    double? maxAreaM2,
    String? supplyType,
    List<String>? housingTypes,
    List<BoardUnit>? units,
    List<String>? aliases,
    String? checkedAt,
  }) {
    final nextSidos = sidos ?? this.sidos;
    final nextType = supplyType ?? this.supplyType;
    return BoardNotice(
      id: id,
      title: title,
      organization: organization,
      sourceLabel: sourceLabel,
      sido: sidos == null ? sido : (sidos.isEmpty ? '' : sidos.first),
      sidos: nextSidos,
      url: url,
      sigungu: sigungu ?? this.sigungu,
      address: address ?? this.address,
      postedDate: postedDate,
      announcementDate: announcementDate,
      winnerAnnouncementDate: winnerAnnouncementDate ?? this.winnerAnnouncementDate,
      applicationStart: applicationStart ?? this.applicationStart,
      applicationEnd: applicationEnd,
      receptionClosed: receptionClosed ?? this.receptionClosed,
      eligibilityText: eligibilityText ?? this.eligibilityText,
      totalHouseholds: totalHouseholds ?? this.totalHouseholds,
      minDeposit: minDeposit ?? this.minDeposit,
      minMonthlyRent: minMonthlyRent ?? this.minMonthlyRent,
      minAreaM2: minAreaM2 ?? this.minAreaM2,
      maxAreaM2: maxAreaM2 ?? this.maxAreaM2,
      supplyType: nextType,
      supplyTypeLabel: supplyType == null ? supplyTypeLabel : supplyTypeLabelOf(nextType),
      housingTypes: housingTypes ?? this.housingTypes,
      housingTypeLabels: housingTypes == null ? housingTypeLabels : [for (final h in housingTypes) housingTypeLabel(h)],
      units: units ?? this.units,
      aliases: aliases ?? this.aliases,
      checkedAt: checkedAt ?? this.checkedAt,
    );
  }


  /// 비어 있는 상세 값을 [other] 로 채운다.
  BoardNotice fillFrom(BoardNotice other) => copyWith(
    sigungu: sigungu ?? other.sigungu,
    address: address ?? other.address,
    winnerAnnouncementDate: winnerAnnouncementDate ?? other.winnerAnnouncementDate,
    applicationStart: applicationStart ?? other.applicationStart,
    eligibilityText: eligibilityText ?? other.eligibilityText,
    totalHouseholds: totalHouseholds ?? other.totalHouseholds,
    minDeposit: minDeposit ?? other.minDeposit,
    minMonthlyRent: minMonthlyRent ?? other.minMonthlyRent,
    minAreaM2: minAreaM2 ?? other.minAreaM2,
    maxAreaM2: maxAreaM2 ?? other.maxAreaM2,
    units: units.isEmpty ? other.units : units,
    housingTypes: housingTypes.isEmpty && other.housingTypes.isNotEmpty ? other.housingTypes : null,
  );

  Map<String, Object?> toJson() => {
    for (final e in <String, Object?>{
      'id': id,
      'title': title,
      'organization': organization,
      'sourceLabel': sourceLabel,
      'sido': sido,
      'sidos': sidos.isEmpty ? null : sidos,
      'sigungu': sigungu,
      'address': address,
      'url': url,
      'postedDate': postedDate,
      'announcementDate': announcementDate,
      'winnerAnnouncementDate': winnerAnnouncementDate,
      'applicationStart': applicationStart,
      'applicationEnd': applicationEnd,
      'receptionClosed': receptionClosed ? true : null,
      'eligibilityText': eligibilityText,
      'totalHouseholds': totalHouseholds,
      'minDeposit': minDeposit,
      'minMonthlyRent': minMonthlyRent,
      'minAreaM2': minAreaM2,
      'maxAreaM2': maxAreaM2,
      'supplyType': supplyType,
      'supplyTypeLabel': supplyTypeLabel,
      'housingTypes': housingTypes.isEmpty ? null : housingTypes,
      'housingTypeLabels': housingTypeLabels.isEmpty ? null : housingTypeLabels,
      'units': units.isEmpty ? null : [for (final u in units) u.toJson()],
      'aliases': aliases.isEmpty ? null : aliases,
      'checkedAt': checkedAt,
    }.entries)
      if (e.value != null) e.key: e.value,
  };

  static BoardNotice? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}';
    final title = '${raw['title'] ?? ''}';
    if (id.isEmpty || title.isEmpty) return null;
    List<String> strings(Object? value) => [
      if (value is List)
        for (final item in value)
          if (item is String && item.isNotEmpty) item,
    ];
    String? text(String key) => raw[key] is String ? raw[key] as String : null;
    int? whole(String key) => raw[key] is num ? (raw[key] as num).toInt() : int.tryParse('${raw[key] ?? ''}');
    double? real(String key) => raw[key] is num ? (raw[key] as num).toDouble() : double.tryParse('${raw[key] ?? ''}');
    final sigungu = text('sigungu');
    return BoardNotice(
      id: id,
      title: title,
      organization: '${raw['organization'] ?? ''}',
      sourceLabel: '${raw['sourceLabel'] ?? ''}',
      sido: '${raw['sido'] ?? ''}',
      sidos: strings(raw['sidos']),
      sigungu: sigungu == null || sigungu.isEmpty ? null : sigungu,
      address: text('address'),
      url: '${raw['url'] ?? ''}',
      postedDate: text('postedDate'),
      announcementDate: text('announcementDate'),
      winnerAnnouncementDate: text('winnerAnnouncementDate'),
      applicationStart: text('applicationStart'),
      applicationEnd: text('applicationEnd'),
      receptionClosed: raw['receptionClosed'] == true,
      eligibilityText: text('eligibilityText'),
      totalHouseholds: whole('totalHouseholds'),
      minDeposit: whole('minDeposit'),
      minMonthlyRent: whole('minMonthlyRent'),
      minAreaM2: real('minAreaM2'),
      maxAreaM2: real('maxAreaM2'),
      supplyType: '${raw['supplyType'] ?? 'other'}',
      supplyTypeLabel: '${raw['supplyTypeLabel'] ?? '기타'}',
      housingTypes: strings(raw['housingTypes']),
      housingTypeLabels: strings(raw['housingTypeLabels']),
      units: [
        if (raw['units'] is List)
          for (final u in raw['units'] as List) ?BoardUnit.fromJson(u),
      ],
      aliases: strings(raw['aliases']),
      checkedAt: text('checkedAt'),
    );
  }
}

/// 한 번 수집한 결과와 출처별 성공 여부.
class BoardFetchResult {
  const BoardFetchResult({required this.items, required this.complete, required this.failedIds});

  final List<BoardNotice> items; // 수집한 공고
  final Set<String> complete; // 목록을 끝까지 읽은 출처
  final Set<String> failedIds; // 목록에는 있으나 상세를 못 읽은 공고
}

class _BoardRow {
  const _BoardRow({
    required this.externalId,
    required this.title,
    required this.detailUrl,
    this.postedDate,
    this.applicationEnd,
    this.closed = false,
    this.openEnded = false,
    this.sigungu,
    this.category = '',
  });
  final String externalId; // externalId
  final String title; // title
  final String detailUrl; // detailUrl
  final String? postedDate; // postedDate
  final String? applicationEnd; // applicationEnd
  final bool closed; // closed
  final bool openEnded; // 목록 마감일이 비어 상시 접수로 보이는지
  final String? sigungu; // sigungu
  final String category; // 목록 유형
}

class _Run {
  _Run(this.today, Iterable<BoardNotice> previous) {
    for (final p in previous) {
      known[p.id] = p;
    }
  }
  final String today; // 오늘
  final known = <String, BoardNotice>{}; // 직전 수집분
  final complete = <String>{}; // 끝까지 읽은 출처
  final failed = <String>{}; // 상세 실패
}

/// 키 없이 가져올 수 있는 SH·iH·GH·청약홈·LH·마이홈 목록. 실패하거나 robots 가 막으면 빈 목록.
class HousingBoardFetch {
  HousingBoardFetch(this._fetcher, {this.parseInBackground = false});

  final CatalogFetcher _fetcher; // _fetcher
  final bool parseInBackground; // 첨부 해석을 별도 isolate 에서 한다

  static const shListBase = 'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241';
  static const ihList = 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=notice&cate1=general&pgdiv=general&pgno=1';
  static const ihSaleList = 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=sale_lease&cate1=a&pgno=1';
  static const ghList = 'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=1';
  static const ghPurchaseList = 'https://apply.gh.or.kr/sb/sr/sr7155/selectPbancRentHouseList.do?pageIndex=1';
  static const lhList = 'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancList.do';
  static const myhomeList = 'https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcList.do';
  static const myhomeDetail = 'https://www.myhome.go.kr/hws/portal/sch/selectRsdtRcritNtcDetailView.do';

  static const lookbackDays = 120;
  static const lhLookbackDays = 365;
  static const lhMaxPages = 80;
  static const myhomeMaxPages = 40;
  static const undatedMaxAgeDays = 90;
  static const closedKeepDays = 60; // 마감 공고를 남겨 두는 기간
  static const recheckDays = 3; // 열린 공고 상세를 다시 읽는 간격

  Future<List<BoardNotice>> load({required String today}) async => (await collect(today: today)).items;

  /// 출처를 동시에 읽고, [previous] 에서 이미 읽은 상세는 다시 받지 않는다.
  Future<BoardFetchResult> collect({required String today, Iterable<BoardNotice> previous = const []}) async {
    // 웹은 기관 게시판 CORS 로 본문을 받을 수 없어 포털 주소만 남긴다.
    if (kIsWeb) return const BoardFetchResult(items: [], complete: {}, failedIds: {});
    final run = _Run(today, previous);
    Future<List<BoardNotice>> guard(String source, Future<List<BoardNotice>> Function() job) async {
      try {
        return await job();
      } on Object {
        run.complete.remove(source);
        return const [];
      }
    }

    final myhome = _myhomeRows(run).catchError((Object _) {
      run.complete.remove('myhome');
      return <_MyhomeRow>[];
    });
    final parts = await Future.wait([
      guard('sh', () => _loadSh(run)),
      guard('ih', () => _loadIh(run)),
      guard('gh', () => _loadGh(run)),
      guard('applyhome', () => _loadApplyhome(run)),
      guard('lh', () => _loadLh(run)),
    ]);
    final items = [for (final part in parts) ...part];
    final merged = await guard('myhome', () async => _loadMyhome(run, await myhome, items));
    final all = merged.isEmpty && items.isNotEmpty ? items : merged;
    return BoardFetchResult(items: mergeDuplicateNotices(all, today), complete: run.complete, failedIds: run.failed);
  }

  bool _reusable(BoardNotice? known, String today) {
    if (known?.checkedAt == null) return false;
    if (known!.isClosed(today)) return true;
    return known.applicationEnd != null && known.checkedAt!.compareTo(shiftIsoDate(today, -recheckDays)) > 0;
  }

  Future<List<BoardNotice>> _loadApplyhome(_Run run) async {
    final cutoff = shiftIsoDate(run.today, -lookbackDays);
    var ok = true;
    const lists = [
      (kind: 'apt', url: 'https://www.applyhome.co.kr/ai/aia/selectAPTLttotPblancListView.do'),
      (kind: 'remndr', url: 'https://www.applyhome.co.kr/ai/aia/selectAPTRemndrLttotPblancListView.do'),
      (kind: 'other', url: 'https://www.applyhome.co.kr/ai/aia/selectOtherLttotPblancListView.do'),
    ];
    final parts = await Future.wait([
      for (final list in lists)
        () async {
          final rows = <BoardNotice>[];
          final seen = <String>{};
          var full = false;
          for (var page = 1; page <= 20; page++) {
            final html = await _fetcher.getText(Uri.parse('${list.url}?pageIndex=$page'));
            if (html == null || html.trim().isEmpty) {
              if (page == 1 || full) ok = false;
              break;
            }
            final pageRows = _parseApplyhomeList(html, list.kind);
            final fresh = [for (final row in pageRows) if (seen.add(row.id)) row];
            if (fresh.isEmpty) break;
            full = pageRows.length >= 10;
            var reachedCutoff = false;
            for (final row in fresh) {
              if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0 || row.applicationEnd != null && row.applicationEnd!.compareTo(shiftIsoDate(run.today, -closedKeepDays)) < 0) {
                reachedCutoff = true;
                continue;
              }
              if (row.applicationEnd != null && row.applicationEnd!.compareTo(shiftIsoDate(run.today, -closedKeepDays)) >= 0) rows.add(row);
            }
            if (reachedCutoff) break;
          }
          return rows;
        }(),
    ]);
    if (ok) run.complete.add('applyhome');
    final seen = <String>{};
    final rows = [for (final part in parts) for (final row in part) if (seen.add(row.id)) row];
    return _mapPool(rows, 4, (row) async {
      final known = run.known[row.id];
      if (known?.checkedAt != null) return row.fillFrom(known!).copyWith(checkedAt: known.checkedAt);
      if (row.isClosed(run.today)) return row;
      final html = await _fetcher.getText(Uri.parse(row.url));
      if (html == null || html.trim().isEmpty) return row;
      final text = htmlToPlain(html);
      final info = parseApplyhomeDetail(text);
      final address = info.addresses.firstOrNull;
      return row.copyWith(
        address: address,
        sigungu: address == null ? null : sigunguFromAddress(address),
        totalHouseholds: info.households,
        minAreaM2: info.minArea,
        maxAreaM2: info.maxArea,
        winnerAnnouncementDate: row.winnerAnnouncementDate ?? extractWinnerAnnouncementDate(text),
        checkedAt: run.today,
      );
    });
  }

  Future<({List<_LhRow> rows, bool ok})> _lhPages(String mi, String status, String startDt, String today, {int? limit}) async {
    final out = <_LhRow>[];
    final seen = <String>{};
    for (var page = 1; page <= (limit ?? lhMaxPages); page++) {
      var html = await _fetcher.postText(Uri.parse(lhList), {
        'mi': mi,
        'currPage': '$page',
        'panSs': status,
        'schTy': '0',
        'startDt': startDt,
        'endDt': today,
      });
      if (html != null && status.isNotEmpty && html.contains('검색하신 결과가 없습니다')) break;
      // listCo 를 넣으면 LH 가 목록 대신 짧은 오류 페이지를 준다.
      if (!_looksLikeLhList(html)) {
        if (status.isNotEmpty) return (rows: out, ok: false);
        html = await _fetcher.getText(Uri.parse('$lhList?mi=$mi&panSs=&currPage=$page'));
        if (html == null || html.trim().isEmpty) return (rows: out, ok: false);
      }
      final rows = _parseLhList(html!, mi);
      final fresh = [for (final row in rows) if (seen.add(row.externalId)) row];
      if (fresh.isEmpty) break; // LH 는 마지막 다음 페이지에서 같은 목록을 돌려준다
      out.addAll(fresh);
      final last = fresh.last;
      if (last.postedDate != null && last.postedDate!.compareTo(startDt) < 0 && fresh.every((row) => row.closed)) break;
    }
    return (rows: out, ok: true);
  }

  Future<List<BoardNotice>> _loadLh(_Run run) async {
    final today = run.today;
    final cutoff = shiftIsoDate(today, -lhLookbackDays);
    final keep = shiftIsoDate(today, -closedKeepDays);
    var ok = true;
    final parts = await Future.wait([
      for (final mi in const ['1026', '1027'])
        () async {
          final open = await Future.wait([
            for (final status in const ['공고중', '접수중', '정정공고중']) _lhPages(mi, status, cutoff, today),
          ]);
          if (open.any((r) => !r.ok)) {
            final all = await _lhPages(mi, '', cutoff, today);
            if (!all.ok) ok = false;
            return all.rows;
          }
          final recent = await _lhPages(mi, '', keep, today, limit: 8);
          return [for (final r in open) ...r.rows, ...recent.rows];
        }(),
    ]);
    if (ok) run.complete.add('lh');
    final seen = <String>{};
    final rows = <_LhRow>[];
    for (final part in parts) {
      for (final row in part) {
        if (!isRecruitmentTitle(row.title) || !seen.add(row.externalId)) continue;
        final old = row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0;
        if (old && row.closed) continue;
        if (row.closed && (row.applicationEnd ?? row.postedDate ?? today).compareTo(keep) < 0) continue;
        rows.add(row);
      }
    }
    return _mapPool(rows, 8, (row) => _lhNotice(row, run));
  }

  Future<List<_MyhomeRow>> _myhomeRows(_Run run) async {
    final begin = shiftIsoDate(run.today, -lhLookbackDays).replaceAll('-', '').substring(0, 6);
    final end = run.today.replaceAll('-', '').substring(0, 6);
    Future<({List<_MyhomeRow> rows, int rawCount, int total})?> page(int n) async {
      final raw = await _fetcher.postText(Uri.parse(myhomeList), {
        'pageIndex': '$n',
        'srchbrtcCode': '',
        'srchsignguCode': '',
        'searchTyId': '',
        'srchSuplyTy': '',
        'srchHouseTy': '',
        'srchSuplyPrvuseAr': '',
        'srchBassMtRntchrg': '',
        'srchPrgrStts': '1',
        'srchPblancNm': '',
        'srchRcritPblancDeYearMtBegin': begin,
        'srchRcritPblancDeYearMtEnd': end,
      });
      if (raw == null || raw.trim().isEmpty) return null;
      return _parseMyhomeList(raw);
    }

    final first = await page(1);
    if (first == null) return const [];
    final rows = [...first.rows];
    var ok = true;
    if (first.rawCount >= 5) {
      final pages = first.total > 0 ? ((first.total + first.rawCount - 1) ~/ first.rawCount).clamp(1, myhomeMaxPages) : myhomeMaxPages;
      if (first.total > 0) {
        final rest = await _mapPool([for (var n = 2; n <= pages; n++) n], 4, page);
        for (final r in rest) {
          if (r == null) {
            ok = false;
          } else {
            rows.addAll(r.rows);
          }
        }
      } else {
        for (var n = 2; n <= pages; n++) {
          final r = await page(n);
          if (r == null) {
            ok = false;
            break;
          }
          rows.addAll(r.rows);
          if (r.rawCount < 5) break;
        }
      }
    }
    if (ok) run.complete.add('myhome');
    return rows;
  }

  Future<List<BoardNotice>> _loadMyhome(_Run run, List<_MyhomeRow> rows, List<BoardNotice> existing) async {
    final items = [...existing];
    String titleKey(String t) => compactText(t).replaceAll(' ', '');
    final byTitle = <String, int>{};
    final byUrl = <String, int>{};
    final byId = <String, int>{};
    for (var i = 0; i < items.length; i++) {
      byTitle[titleKey(items[i].title)] = i;
      byUrl[items[i].url] = i;
      byId[items[i].id] = i;
    }
    final seenTitles = <String>{};
    final seenUrls = <String>{};
    final pending = <_MyhomeRow>[];
    for (final row in rows) {
      if (!isRecruitmentTitle(row.title)) continue;
      final key = titleKey(row.title);
      final pan = RegExp(r'panId=(\d+)').firstMatch(row.url)?.group(1);
      final hit = (pan == null ? null : byId['local_lh_$pan']) ?? byTitle[key] ?? (row.url.isEmpty ? null : byUrl[row.url]);
      if (hit != null) {
        final base = items[hit];
        final extra = resolveLocalSidos(row.region, title: row.title);
        items[hit] = base.copyWith(
          totalHouseholds: base.totalHouseholds ?? row.households,
          winnerAnnouncementDate: base.winnerAnnouncementDate ?? row.winner,
          sidos: base.regions.isEmpty && extra.isNotEmpty && row.regionCount == 1 ? extra : null,
          housingTypes: base.housingTypes.isEmpty && row.housing != 'other' ? [row.housing] : null,
          aliases: {...base.aliases, 'local_myhome_${row.externalId}'}.toList(),
        );
        continue;
      }
      if (seenTitles.contains(key) || (row.url.isNotEmpty && seenUrls.contains(row.url))) continue;
      seenTitles.add(key);
      if (row.url.isNotEmpty) seenUrls.add(row.url);
      pending.add(row);
    }
    items.addAll(await _mapPool(pending, 4, (row) => _myhomeNotice(row, run)));
    return items;
  }

  Future<BoardNotice> _myhomeNotice(_MyhomeRow row, _Run run) async {
    final id = 'local_myhome_${row.externalId}';
    final known = run.known[id];
    if (_reusable(known, run.today)) return known!.copyWith(receptionClosed: row.closed || known.receptionClosed);
    String? start;
    String? end;
    String? winner;
    String? eligibility;
    final html = await _fetcher.getText(Uri.parse('$myhomeDetail?pblancId=${row.externalId}'));
    final read = html != null && html.trim().isNotEmpty;
    if (read) {
      final period = parseMyhomeApplicationPeriod(html);
      start = period.start;
      end = period.end;
      final text = htmlToPlain(html);
      winner = extractWinnerAnnouncementDate(text);
      eligibility = extractEligibilityExcerpt(text);
    }
    // 마이홈 상세에 실제 접수일이 없을 때만 기관 원문을 따라간다.
    if ((start == null || end == null) && row.url.isNotEmpty && !row.url.contains('myhome.go.kr')) {
      final official = row.url.contains('apply.lh.or.kr')
          ? await _lhOfficialPeriod(row.url)
          : await OfficialPeriodReader(_fetcher).read(row.title, row.url);
      if (official.end != null) {
        start = official.start ?? start;
        end = official.end;
      }
    }
    if (end == null && known?.applicationEnd != null) return known!;
    final supply = classifySupply(row.supplyLabel, row.title);
    final sidos = resolveLocalSidos(row.regionCount > 1 ? '${row.region} 외' : row.region, title: row.title);
    return BoardNotice(
      id: id,
      title: row.title,
      organization: row.organization,
      sourceLabel: '마이홈',
      sido: sidos.firstOrNull ?? '',
      sidos: sidos,
      url: row.url.isNotEmpty ? row.url : '$myhomeDetail?pblancId=${row.externalId}',
      postedDate: row.postedDate,
      announcementDate: row.postedDate,
      winnerAnnouncementDate: winner ?? row.winner,
      applicationStart: start,
      applicationEnd: end,
      receptionClosed: row.closed,
      eligibilityText: eligibility,
      totalHouseholds: row.households,
      supplyType: supply,
      supplyTypeLabel: supplyTypeLabel(supply),
      housingTypes: row.housing == 'other' ? const [] : [row.housing],
      housingTypeLabels: row.housing == 'other' ? const [] : [housingTypeLabel(row.housing)],
      checkedAt: read && end != null ? run.today : null,
    );
  }

  Future<({String? start, String? end})> _lhOfficialPeriod(String url) async {
    final html = await _fetcher.getText(Uri.parse(url));
    if (html == null || html.trim().isEmpty) return (start: null, end: null);
    return parseLhApplicationPeriod(html);
  }

  Future<BoardNotice> _lhNotice(_LhRow row, _Run run) async {
    final id = 'local_lh_${row.externalId}';
    final known = run.known[id];
    final listClosed = row.closed || (row.applicationEnd != null && row.applicationEnd!.compareTo(run.today) < 0);
    if (known != null && listClosed) return known.copyWith(receptionClosed: true, aliases: const []);
    if (_reusable(known, run.today) && !known!.receptionClosed && known.applicationEnd == row.applicationEnd) {
      return known.copyWith(aliases: const []);
    }
    String? start;
    var end = row.applicationEnd;
    var closed = row.closed;
    var eligibility = row.applicationEnd == null ? null : '접수 마감: ${row.applicationEnd}';
    String? winner;
    var info = const SupplyDetails();
    var read = false;
    if (!listClosed) {
      final html = await _fetcher.getText(Uri.parse(row.detailUrl));
      if (html != null && html.trim().isNotEmpty) {
        read = true;
        final text = htmlToPlain(html);
        final status = RegExp(r'공고상태\s*(접수마감|당첨자발표|계약마감|공고중|접수중|정정공고중)').firstMatch(text)?.group(1);
        if (status == '접수마감' || status == '당첨자발표' || status == '계약마감') closed = true;
        final period = parseLhApplicationPeriod(html);
        start = period.start ?? start;
        end = period.end ?? end;
        eligibility = lhEligibilityExcerpt(text) ?? eligibility;
        winner = extractWinnerAnnouncementDate(text);
        info = parseSupplyTables(html, text: text);
      } else {
        run.failed.add(id);
        if (known?.checkedAt != null) return known!.copyWith(aliases: const []);
      }
    }
    final supply = classifySupply(row.category, row.title, sale: row.mi == '1027');
    var housing = parseHousingType('${row.category} ${row.title}');
    if (row.category.contains('미분양매입')) housing = 'apartment';
    if (housing == 'other' && info.units.isNotEmpty) housing = 'apartment';
    final sidos = resolveLocalSidos(row.region, title: row.title, detail: info.regionText);
    final places = {for (final a in info.addresses) sigunguFromAddress(a)};
    return BoardNotice(
      id: id,
      title: row.title,
      organization: '한국토지주택공사',
      sourceLabel: 'LH 분양임대공고',
      sido: sidos.firstOrNull ?? '',
      sidos: sidos,
      sigungu: places.length == 1 && sidos.length == 1 ? places.first : null,
      address: info.addresses.firstOrNull,
      url: row.detailUrl,
      postedDate: row.postedDate,
      announcementDate: row.postedDate,
      winnerAnnouncementDate: winner,
      applicationStart: start,
      applicationEnd: end,
      receptionClosed: closed,
      eligibilityText: eligibility,
      totalHouseholds: info.households,
      minDeposit: info.minDeposit,
      minMonthlyRent: info.minRent,
      minAreaM2: info.minArea,
      maxAreaM2: info.maxArea,
      units: info.units.take(20).toList(),
      supplyType: supply,
      supplyTypeLabel: supplyTypeLabel(supply),
      housingTypes: housing == 'other' ? const [] : [housing],
      housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
      checkedAt: read ? run.today : null,
    );
  }

  Future<List<BoardNotice>> _loadSh(_Run run) {
    return _collect(
      run: run,
      source: 'sh',
      lists: [
        for (final category in [1, 2, 3]) (maxPages: 25, url: (page) => '$shListBase/list.do?multi_itm_seq=$category&page=$page'),
      ],
      parseList: (html, listUrl) => _parseShList(html, listUrl),
      parseDetail: _parseShDetail,
      parseAttachments: parseShAttachments,
      sido: '서울',
      organization: '서울주택도시공사',
      sourceLabel: 'SH서울주택도시개발공사',
      guess: guessSeoulSigungu,
      resolveSupply: (title) {
        if (RegExp(r'청년안심주택').hasMatch(title)) return 'public_support_rental';
        if (RegExp(r'미리내집|장기안심').hasMatch(title)) return 'long_term_jeonse';
        return null;
      },
    );
  }

  Future<List<BoardNotice>> _loadIh(_Run run) {
    return _collect(
      run: run,
      source: 'ih',
      lists: [
        (maxPages: 10, url: (page) => 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=notice&cate1=general&pgdiv=general&pgno=$page'),
        (maxPages: 6, url: (page) => 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=sale_lease&cate1=a&pgno=$page'),
      ],
      parseList: (html, _) => _parseIhList(html),
      parseDetail: (html) {
        final text = htmlToPlain(html);
        final idx = text.indexOf('작성일');
        return idx >= 0 ? text.substring(idx) : text;
      },
      parseAttachments: (html) => parseIhAttachments(html),
      sido: '인천',
      organization: '인천도시공사',
      sourceLabel: 'iH인천도시공사',
      guess: (title) => guessSigungu(title, incheonSigungu),
      resolveSupply: (title) => RegExp(r'천원주택').hasMatch(title) ? 'jeonse_rental' : null,
    );
  }

  Future<List<BoardNotice>> _loadGh(_Run run) async {
    final robots = await _fetcher.getText(Uri.parse('https://apply.gh.or.kr/robots.txt'));
    if (robots != null && robotsAllowGh(robots) == false) return const [];
    return _collect(
      run: run,
      source: 'gh',
      lists: [
        (maxPages: 12, url: (page) => 'https://apply.gh.or.kr/sb/sr/sr7150/selectPbancRentHouseList.do?pageIndex=$page'),
        (maxPages: 8, url: (page) => 'https://apply.gh.or.kr/sb/sr/sr7155/selectPbancRentHouseList.do?pageIndex=$page'),
      ],
      parseList: (html, listUrl) => _parseGhApplyList(html, listUrl),
      parseDetail: _parseGhDetail,
      parseAttachments: (html) => parseGhAttachments(html, 'https://apply.gh.or.kr/'),
      sido: '경기',
      organization: '경기주택도시공사',
      sourceLabel: 'GH경기주택도시공사',
      guess: guessGhSigungu,
      resolveSupply: (title) {
        if (RegExp(r'경기\s*행복주택').hasMatch(title)) return 'happy_housing';
        if (RegExp(r'매입임대|장기전세').hasMatch(title) && isYouthOnlyTitle(title)) return 'youth_purchase_rental';
        if (RegExp(r'장기전세').hasMatch(title)) return 'long_term_jeonse';
        return null;
      },
    );
  }

  Future<List<BoardNotice>> _collect({
    required _Run run,
    required String source,
    required List<({int maxPages, String Function(int page) url})> lists,
    required List<_BoardRow> Function(String html, String listUrl) parseList,
    required String Function(String html) parseDetail,
    required List<HousingAttachment> Function(String html) parseAttachments,
    required String sido,
    required String organization,
    required String sourceLabel,
    required String? Function(String title) guess,
    required String? Function(String title) resolveSupply,
  }) async {
    final today = run.today;
    final cutoff = shiftIsoDate(today, -lookbackDays);
    final undatedCutoff = shiftIsoDate(today, -undatedMaxAgeDays);
    var ok = true;

    final firsts = await Future.wait([for (final list in lists) _fetcher.getText(Uri.parse(list.url(1)))]);
    final walked = <Set<String>>[];
    final jobs = <Future<List<_BoardRow>>>[];
    for (var i = 0; i < lists.length; i++) {
      final first = firsts[i];
      if (first == null) {
        ok = false;
        continue;
      }
      final head = {for (final r in parseList(first, lists[i].url(1))) r.externalId};
      // SH 처럼 다른 분류와 첫 페이지가 거의 같으면 한 번만 넘긴다.
      if (head.length >= 5 && walked.any((w) => head.intersection(w).length >= head.length - 1)) continue;
      walked.add(head);
      final list = lists[i];
      jobs.add(() async {
        final rows = <_BoardRow>[];
        final seen = <String>{};
        String? html = first;
        var full = false;
        for (var page = 1; page <= list.maxPages; page++) {
          final listUrl = list.url(page);
          if (page > 1) html = await _fetcher.getText(Uri.parse(listUrl));
          if (html == null) {
            if (full) ok = false;
            break;
          }
          final pageRows = [for (final r in parseList(html, listUrl)) if (seen.add(r.externalId)) r];
          if (pageRows.isEmpty) break;
          full = pageRows.length >= 10;
          for (final row in pageRows) {
            final rollingOpen = row.openEnded && !row.closed;
            if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0 && !rollingOpen) continue;
            if (isRecruitmentTitle(row.title)) rows.add(row);
          }
          final last = pageRows.last;
          if (last.postedDate != null && last.postedDate!.compareTo(cutoff) < 0) break;
        }
        return rows;
      }());
    }
    final rows = <String, _BoardRow>{};
    for (final part in await Future.wait(jobs)) {
      for (final row in part) {
        rows[row.externalId] = row;
      }
    }
    if (ok) run.complete.add(source);

    final drafts = await _mapPool<_BoardRow, BoardNotice?>(rows.values.toList(), 4, (row) async {
      final id = 'local_${source}_${row.externalId}';
      final known = run.known[id];
      if (known?.checkedAt != null && (known!.applicationEnd != null || row.closed)) {
        // 게시판 글은 바뀌지 않으므로 목록 상태만 반영한다.
        if (row.applicationEnd == null || row.applicationEnd == known.applicationEnd || row.closed || source != 'gh') {
          return known.copyWith(receptionClosed: row.closed, aliases: const []);
        }
      }
      final listClosed = row.closed;
      final html = listClosed ? null : await _fetcher.getText(Uri.parse(row.detailUrl));
      if (!listClosed && (html == null || html.trim().isEmpty)) {
        run.failed.add(id);
        return known;
      }
      final htmlText = html == null ? '' : parseDetail(html);
      // 제목만으로는 모집처럼 보이는 당첨 안내 글.
      if (RegExp(r'당첨자를\s*(?:아래|다음)와\s*같이\s*(?:안내|발표)').hasMatch(htmlText)) return null;
      var text = htmlText;
      final htmlPeriod = extractApplicationPeriod(text);
      final needAttachment = html != null && (htmlPeriod.end == null || extractEligibilityExcerpt(htmlText) == null);
      if (needAttachment) {
        final attached = await _attachmentText(html, parseAttachments);
        if (attached != null && attached.isNotEmpty) text = '$text $attached';
      }
      var period = htmlPeriod.end != null ? htmlPeriod : extractApplicationPeriod(text);
      if (period.end == null && row.applicationEnd != null) {
        period = (start: period.start, end: row.applicationEnd);
      }
      if (period.end == null && period.start == null && row.postedDate != null && row.postedDate!.compareTo(undatedCutoff) < 0) return null;

      var supply = resolveSupply(row.title) ?? classifySupply(row.category, row.title);
      if (supply == 'other') supply = refineSupplyType(parseSupplyType('${row.title} ${text.length > 400 ? text.substring(0, 400) : text}'), row.title);
      final housing = parseHousingType(row.title);
      final info = html != null && source == 'gh' ? parseSupplyTables(html, text: htmlText) : const SupplyDetails();
      final area = info.minArea != null ? (min: info.minArea, max: info.maxArea) : extractAreaRange(htmlText);
      return BoardNotice(
        id: id,
        title: compactText(row.title),
        organization: organization,
        sourceLabel: sourceLabel,
        sido: sido,
        sigungu: row.sigungu ?? guess(row.title),
        address: info.addresses.firstOrNull,
        url: row.detailUrl,
        postedDate: row.postedDate,
        announcementDate: extractAnnouncementDate(text) ?? row.postedDate,
        winnerAnnouncementDate: extractWinnerAnnouncementDate(text),
        applicationStart: period.start,
        applicationEnd: period.end,
        receptionClosed: row.closed,
        eligibilityText: extractEligibilityExcerpt(text),
        totalHouseholds: info.households ?? extractHouseholds(text),
        // 첨부 본문의 금액은 전환 단위·예시가 섞여 표와 게시글 본문에서만 읽는다.
        minDeposit: info.minDeposit ?? extractMinDepositWon(htmlText),
        minMonthlyRent: info.minRent ?? extractMinMonthlyRentWon(htmlText),
        minAreaM2: area.min,
        maxAreaM2: area.max,
        units: info.units.take(20).toList(),
        supplyType: supply,
        supplyTypeLabel: supplyTypeLabel(supply),
        housingTypes: housing == 'other' ? const [] : [housing],
        housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
        checkedAt: today,
      );
    });
    return drafts.whereType<BoardNotice>().toList();
  }

  Future<String?> _attachmentText(String html, List<HousingAttachment> Function(String html) parseAttachments) async {
    final parts = <String>[];
    for (final file in parseAttachments(html)) {
      final bytes = await _fetcher.getBytes(Uri.parse(file.url));
      if (bytes == null || bytes.isEmpty) continue;
      final job = (bytes, file.filename);
      final text = parseInBackground && bytes.length > 50000 ? await compute(_readDocument, job) : _readDocument(job);
      if (text == null || text.isEmpty) continue;
      parts.add(text);
      final period = extractApplicationPeriod(text);
      if (period.end != null && extractEligibilityExcerpt(text) != null) break;
    }
    if (parts.isEmpty) return null;
    return parts.join(' ');
  }
}

String? _readDocument((List<int>, String) job) {
  try {
    return extractDocumentText(job.$1, filename: job.$2);
  } on Object {
    return null;
  }
}

final _correction = RegExp(r'[\[(（【]\s*(?:정정|변경|수정|연장)[^\])）】]*[\])）】]');

String _titleKey(String title) =>
    title.replaceAll(_correction, '').replaceAll(RegExp(r'[^0-9A-Za-z가-힣ⅠⅡⅢⅣ]'), '').toLowerCase();

String? _blockKey(String title, String url) {
  final key = _titleKey(title);
  final compact = key.replaceAll(RegExp(r'지구|본청약|입주자모집공고|입주자모집'), '');
  final m = RegExp(r'(.+?)([a-z]?\d+)(?:블록|bl)').firstMatch(compact);
  if (m == null || m.group(1)!.length < 2) return null;
  final product = [for (final w in const ['지분적립', '오피스텔', '기존임차인']) (key.contains(w) || (w == '지분적립' && url.contains('uppAisTpCd=55'))) ? w : ''].join('|');
  return '${m.group(1)}|${m.group(2)}|$product';
}

/// 정정공고와 원공고, LH 와 청약홈에 함께 올라온 같은 공고를 하나로 합친다.
List<BoardNotice> mergeDuplicateNotices(List<BoardNotice> items, String today) {
  final out = <BoardNotice>[];
  final index = <String, int>{};
  bool newer(BoardNotice a, BoardNotice b) {
    if (a.isClosed(today) != b.isClosed(today)) return !a.isClosed(today);
    if (a.source != b.source) return a.source == 'lh';
    final byDate = (a.postedDate ?? '').compareTo(b.postedDate ?? '');
    if (byDate != 0) return byDate > 0;
    final ca = _correction.hasMatch(a.title), cb = _correction.hasMatch(b.title);
    if (ca != cb) return ca;
    return a.id.length != b.id.length ? a.id.length > b.id.length : a.id.compareTo(b.id) > 0;
  }

  for (final item in items) {
    final keys = <String>[];
    final title = _titleKey(item.title);
    if (item.applicationEnd != null) keys.add('t|${item.organization}|$title|${item.applicationEnd}');
    if (item.source == 'lh' && item.postedDate != null) keys.add('p|$title|${item.postedDate}');
    final sale = item.supplyType == 'public_sale' || item.supplyType == 'newlywed_hope_town';
    if (sale && item.applicationEnd != null && (item.source == 'lh' || item.source == 'applyhome')) {
      final block = _blockKey(item.title, item.url);
      if (block != null) keys.add('b|$block|${item.applicationEnd}');
    }
    int? hit;
    for (final k in keys) {
      final i = index[k];
      if (i == null) continue;
      if (k.startsWith('b|') && out[i].source == item.source) continue;
      hit = i;
      break;
    }
    if (hit == null) {
      hit = out.length;
      out.add(item);
    } else {
      final prev = out[hit];
      final (keep, drop) = newer(item, prev) ? (item, prev) : (prev, item);
      out[hit] = keep.fillFrom(drop).copyWith(
        aliases: {...keep.aliases, drop.id, ...drop.aliases}.where((a) => a != keep.id).toList(),
      );
    }
    for (final k in keys) {
      index[k] = hit;
    }
  }
  return out;
}

/// LH 상세의 표 설명과 뒤따르는 접수처 구간을 빼고 자격을 발췌한다.
String? lhEligibilityExcerpt(String text) {
  final stop = text.indexOf('접수처정보');
  final body = (stop < 0 ? text : text.substring(0, stop))
      .replaceAll(RegExp(r'신청자격\s*(?:신청자격\s*:\s*[^:]{0,40}?에 대한 정보\s*제공\s*)(?:구분\s*세부자격요건\s*)?'), '신청자격 ')
      .replaceAll(RegExp(r'신청자격\s*[,·]?\s*(?:서류|제출서류)[^.]{0,40}?(?:확인|숙지)'), '');
  return extractEligibilityExcerpt(body);
}

String supplyTypeLabelOf(String type) => supplyTypeLabel(type);

/// 상세 조회를 제한된 동시 요청으로 읽는다.
Future<List<R>> _mapPool<T, R>(List<T> items, int size, Future<R> Function(T item) fn) async {
  if (items.isEmpty) return <R>[];
  final out = List<R?>.filled(items.length, null);
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final i = next++;
      if (i >= items.length) return;
      out[i] = await fn(items[i]);
    }
  }

  final workers = size < items.length ? size : items.length;
  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  return [for (final row in out) row as R];
}

String _parseShDetail(String html) {
  final tables = RegExp(r'<table[\s\S]*?</table>', caseSensitive: false);
  for (final match in tables.allMatches(html)) {
    final table = match.group(0)!;
    if (table.contains('등록일')) return htmlToPlain(table);
  }
  return htmlToPlain(html);
}

String _parseGhDetail(String html) {
  final idx = html.toLowerCase().indexOf('board-view');
  return htmlToPlain(idx >= 0 ? html.substring(idx) : html);
}

/// GH robots 가 전체 수집을 막으면 false. 본문이 없으면 시도를 허용한다.
bool robotsAllowGh(String robots) {
  final lines = robots.split(RegExp(r'\r?\n')).map((l) => l.trim().toLowerCase());
  var applies = false;
  for (final line in lines) {
    if (line.startsWith('user-agent:')) {
      applies = line.substring('user-agent:'.length).trim() == '*';
    } else if (applies && line == 'disallow: /') {
      return false;
    }
  }
  return true;
}

List<_BoardRow> _parseShList(String html, String listUrl) {
  final rows = <_BoardRow>[];
  final category = Uri.parse(listUrl).queryParameters['multi_itm_seq'] ?? '2';
  final pattern = RegExp(r"getDetailView\('(\d+)'\)[^>]*>([\s\S]*?)</a>", caseSensitive: false);
  for (final match in pattern.allMatches(html)) {
    final seq = match.group(1)!;
    final title = htmlToPlain(match.group(2) ?? '').replaceAll(RegExp(r'\bNEW\b'), '').trim();
    if (title.isEmpty) continue;
    final posted = parseIsoDate(_rowSlice(html, match.end)) ?? parseIsoDate(_nearbyDate(html, match.end));
    rows.add(
      _BoardRow(
        externalId: seq,
        title: title,
        postedDate: posted,
        detailUrl: '${HousingBoardFetch.shListBase}/view.do?seq=$seq&multi_itm_seq=$category',
      ),
    );
  }
  return rows;
}

List<_BoardRow> _parseIhList(String html) {
  final rows = <_BoardRow>[];
  final pattern = RegExp(
    r'''<p[^>]*class=["'][^"']*title[^"']*["'][^>]*>\s*<a[^>]*href=["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(html)) {
    final href = decodeHtml(match.group(1) ?? '');
    final uri = Uri.tryParse(href.startsWith('http') ? href : 'https://www.ih.co.kr$href');
    if (uri == null) continue;
    final seq = uri.queryParameters['msg_seq'];
    final bcd = uri.queryParameters['bcd'];
    if (seq == null || (bcd != 'notice' && bcd != 'sale_lease')) continue;
    final title = htmlToPlain(match.group(2) ?? '').replaceAll(RegExp(r'\bnew\b', caseSensitive: false), '').trim();
    if (title.isEmpty) continue;
    final sale = bcd == 'sale_lease';
    final cate1 = uri.queryParameters['cate1'] ?? (sale ? 'a' : 'general');
    rows.add(
      _BoardRow(
        externalId: sale ? 'sale_$seq' : seq,
        title: title,
        postedDate: parseIsoDate(_ihPostedDate(html, match.end) ?? '') ?? parseIsoDate(_nearbyDate(html, match.end)),
        detailUrl: sale
            ? 'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=sale_lease&cate1=$cate1&msg_seq=$seq'
            : 'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=$seq&pgdiv=general',
      ),
    );
  }
  return rows;
}

List<_BoardRow> _parseGhApplyList(String html, String listUrl) {
  final rows = <_BoardRow>[];
  final board = listUrl.contains('sr7155') ? 'sr7155' : 'sr7150';
  final rowPattern = RegExp(r'<tr[^>]*>[\s\S]*?</tr>', caseSensitive: false);
  final linkPattern = RegExp(
    r'''<a[^>]*data-pbancNo=["'](\d+)["'][^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  final kndPattern = RegExp(r'''data-pbancKndCd=["']([^"']+)["']''', caseSensitive: false);
  for (final rowMatch in rowPattern.allMatches(html)) {
    final rowHtml = rowMatch.group(0)!;
    final link = linkPattern.firstMatch(rowHtml);
    if (link == null) continue;
    final cells = _ghCells(rowHtml);
    if (cells.length < 8) continue;
    final pbancNo = link.group(1)!;
    final title = htmlToPlain(link.group(2) ?? '');
    if (title.isEmpty) continue;
    final knd = kndPattern.firstMatch(rowHtml)?.group(1) ?? '01';
    final region = cells[3];
    rows.add(
      _BoardRow(
        externalId: '$board-$pbancNo',
        title: title,
        postedDate: parseIsoDate(cells[5]) ?? parseGhDate(cells[5]),
        applicationEnd: parseIsoDate(cells[6]),
        closed: cells[7].contains('마감') || cells[7].contains('종료'),
        openEnded: parseIsoDate(cells[6]) == null,
        category: cells[1],
        sigungu: region.endsWith('시') || region.endsWith('군') || region.endsWith('구') ? region : guessGhSigungu('$region $title'),
        detailUrl: 'https://apply.gh.or.kr/sb/sr/$board/selectPbancDetailView.do?pbancKndCd=$knd&pbancNo=$pbancNo',
      ),
    );
  }
  return rows;
}

List<String> _ghCells(String rowHtml) {
  final starts = RegExp(r'<td\b[^>]*>', caseSensitive: false).allMatches(rowHtml).toList();
  return [
    for (var i = 0; i < starts.length; i++)
      htmlToPlain(rowHtml.substring(starts[i].end, i + 1 < starts.length ? starts[i + 1].start : rowHtml.length)),
  ];
}

String _rowSlice(String html, int from) {
  final end = html.indexOf('</tr>', from);
  final slice = html.substring(from, end < 0 ? (from + 1200).clamp(0, html.length) : end);
  return htmlToPlain(slice);
}

String? _ihPostedDate(String html, int from) {
  final next = html.indexOf('<p', from);
  final end = next < 0 ? (from + 1200).clamp(0, html.length) : next;
  final slice = html.substring(from, end);
  final match = RegExp(r'''title=["']작성일["'][^>]*>\s*([^<]+)''').firstMatch(slice);
  return match?.group(1);
}

String? _nearbyDate(String html, int from) {
  final end = (from + 240).clamp(0, html.length);
  final slice = htmlToPlain(html.substring(from, end));
  return parseIsoDate(slice) ?? parseGhDate(slice);
}

const _gyeonggiSigungu = [
  ('수원', '수원시'),
  ('성남', '성남시'),
  ('고양', '고양시'),
  ('용인', '용인시'),
  ('부천', '부천시'),
  ('안산', '안산시'),
  ('안양', '안양시'),
  ('남양주', '남양주시'),
  ('화성', '화성시'),
  ('평택', '평택시'),
  ('의정부', '의정부시'),
  ('시흥', '시흥시'),
  ('파주', '파주시'),
  ('김포', '김포시'),
  ('광명', '광명시'),
  ('광주', '광주시'),
  ('군포', '군포시'),
  ('하남', '하남시'),
  ('오산', '오산시'),
  ('이천', '이천시'),
  ('안성', '안성시'),
  ('의왕', '의왕시'),
  ('양주', '양주시'),
  ('구리', '구리시'),
  ('포천', '포천시'),
  ('여주', '여주시'),
  ('동두천', '동두천시'),
  ('과천', '과천시'),
  ('가평', '가평군'),
  ('양평', '양평군'),
  ('연천', '연천군'),
  ('다산', '남양주시'),
  ('동탄', '화성시'),
  ('고덕', '평택시'),
  ('광교', '수원시'),
  ('교산', '하남시'),
  ('냉천', '안양시'),
  ('평촌', '안양시'),
];

/// 공고 제목에 들어 있는 경기 시·군·구를 찾는다.
String? guessGhSigungu(String title) {
  final sorted = [..._gyeonggiSigungu]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  for (final candidate in sorted) {
    if (title.contains(candidate.$1)) return candidate.$2;
  }
  return null;
}

/// GH 게시판 `YY.MM.DD` 등록일
String? parseGhDate(String text) {
  final match = RegExp(r'(\d{2})\.(\d{1,2})\.(\d{1,2})').firstMatch(text.trim());
  if (match == null) return null;
  return parseIsoDate('20${match.group(1)}-${match.group(2)}-${match.group(3)}');
}

List<BoardNotice> _parseApplyhomeList(String html, String list) {
  final rows = <BoardNotice>[];
  final pattern = RegExp(
    r'''<tr([^>]*data-hmno=["'](\d+)["'][^>]*)>([\s\S]*?)</tr>''',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(html)) {
    final attrs = match.group(1) ?? '';
    final manageNo = match.group(2)!;
    final body = match.group(3) ?? '';
    final honm = RegExp(r'''data-honm=["']([^"']+)["']''', caseSensitive: false).firstMatch(attrs)?.group(1);
    final pbno = RegExp(r'''data-pbno=["'](\d+)["']''', caseSensitive: false).firstMatch(attrs)?.group(1) ?? manageNo;
    final hsecd = RegExp(r'''data-hsecd=["']([^"']+)["']''', caseSensitive: false).firstMatch(attrs)?.group(1);
    final cells = [
      for (final cell in RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false).allMatches(body))
        compactText(htmlToPlain(cell.group(1) ?? '')),
    ];
    final title = compactText(decodeHtml(honm ?? (cells.length > 3 ? cells[list == 'apt' ? 3 : 2] : '')));
    if (title.isEmpty) continue;
    late final String sido;
    late final String category;
    late final String organization;
    late final String? announcement;
    String? winner;
    var kindText = '';
    late final String periodText;
    if (list == 'apt' && cells.length >= 8) {
      sido = cells[0];
      category = cells[1];
      organization = cells[4];
      announcement = parseIsoDate(cells[6]);
      periodText = cells[7];
      kindText = cells[2];
      winner = cells.length > 8 ? parseIsoDate(cells[8]) : null;
    } else if (list == 'remndr' && cells.length >= 6) {
      sido = cells[0];
      category = cells[1];
      organization = cells[3];
      announcement = parseIsoDate(cells[4]);
      periodText = cells[5];
      winner = cells.length > 6 ? parseIsoDate(cells[6]) : null;
    } else if (list == 'other' && cells.length >= 7) {
      sido = cells[0];
      category = cells[1];
      organization = cells[3];
      announcement = parseIsoDate(cells[5]);
      periodText = cells[6];
      winner = cells.length > 7 ? parseIsoDate(cells[7]) : null;
    } else {
      continue;
    }
    final periodParts = periodText.split('~');
    final start = parseIsoDate(periodParts.first);
    final end = parseIsoDate(periodParts.length > 1 ? periodParts[1] : periodParts.first);
    final kind = list == 'apt'
        ? 'apt'
        : list == 'remndr'
        ? (category.contains('임의공급') ? 'opt' : 'remndr')
        : (category.contains('공공지원') ? 'pblPvtRent' : 'urbty');
    var supply = 'private_sale';
    if (title.contains('신혼희망타운')) {
      supply = 'newlywed_hope_town';
    } else if (category.contains('공공지원')) {
      supply = 'public_support_rental';
    } else if (kindText.contains('임대')) {
      supply = 'private_rental';
    } else if (category.contains('국민')) {
      supply = 'public_sale';
    } else if (category.contains('임대') || category.contains('민간임대')) {
      supply = 'private_rental';
    }
    var housing = parseHousingType('$category $title');
    if (housing == 'other') housing = kind == 'urbty' ? 'officetel' : 'apartment';
    final detail = kind == 'apt'
        ? 'https://www.applyhome.co.kr/ai/aia/selectAPTLttotPblancDetail.do?houseManageNo=$manageNo&pblancNo=$pbno'
        : (kind == 'remndr' || kind == 'opt')
        ? 'https://www.applyhome.co.kr/ai/aia/selectAPTRemndrLttotPblancDetailView.do?houseManageNo=$manageNo&pblancNo=$pbno'
        : 'https://www.applyhome.co.kr/ai/aia/selectPRMOLttotPblancDetailView.do?houseManageNo=$manageNo&pblancNo=$pbno${hsecd == null ? '' : '&houseSecd=$hsecd'}';
    rows.add(
      BoardNotice(
        id: 'local_applyhome_${kind}_$manageNo',
        title: title,
        organization: organization.isEmpty ? '청약홈' : organization,
        sourceLabel: '청약홈',
      sido: resolveLocalSidos(sido, title: title).firstOrNull ?? '',
      sidos: resolveLocalSidos(sido, title: title),
      url: detail,
      winnerAnnouncementDate: winner,
        postedDate: announcement,
        announcementDate: announcement,
        applicationStart: start,
        applicationEnd: end,
        eligibilityText: start != null && end != null ? '접수: $start ~ $end' : null,
        supplyType: supply,
        supplyTypeLabel: supplyTypeLabel(supply),
        housingTypes: housing == 'other' ? const [] : [housing],
        housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
      ),
    );
  }
  return rows;
}

class _LhRow {
  const _LhRow({
    required this.externalId,
    required this.title,
    required this.category,
    required this.region,
    required this.detailUrl,
    required this.mi,
    this.postedDate,
    this.applicationEnd,
    this.closed = false,
  });
  final String externalId; // LH 공고 id
  final String title; // title
  final String category; // 목록 유형
  final String region; // 목록 지역 문구
  final String detailUrl; // detailUrl
  final String mi; // 임대 1026, 분양 1027
  final String? postedDate; // postedDate
  final String? applicationEnd; // applicationEnd
  final bool closed; // 목록 상태가 마감·발표이면 true
}

/// LH 목록 HTML 인지. listCo 오류 페이지는 공고 버튼이 없다.
bool _looksLikeLhList(String? html) {
  if (html == null || html.trim().isEmpty) return false;
  return html.contains('wrtancInfoBtn');
}

List<_LhRow> _parseLhList(String html, String mi) {
  final rows = <_LhRow>[];
  final pattern = RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
  for (final match in pattern.allMatches(html)) {
    final body = match.group(1) ?? '';
    final link = RegExp(
      r'''data-id1=["'](\d+)["'][^>]*data-id2=["']([^"']+)["'][^>]*data-id3=["']([^"']+)["'][^>]*data-id4=["']([^"']+)["'][^>]*class=["']wrtancInfoBtn["']''',
      caseSensitive: false,
    ).firstMatch(body);
    if (link == null) continue;
    final panId = link.group(1)!;
    final cells = [
      for (final cell in RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false).allMatches(body))
        compactText(htmlToPlain(cell.group(1) ?? '')),
    ];
    if (cells.length < 8) continue;
    final title = compactText(cells[2].replaceAll(RegExp(r'\s*\d+일전$'), ''));
    if (title.isEmpty) continue;
    final posted = parseIsoDate(cells[5]);
    final end = parseIsoDate(cells[6]);
    final status = cells[7];
    final closed = RegExp(r'마감|발표').hasMatch(status);
    final detail =
        'https://apply.lh.or.kr/lhapply/apply/wt/wrtanc/selectWrtancInfo.do?mi=$mi&panId=$panId&ccrCnntSysDsCd=${link.group(2)}&uppAisTpCd=${link.group(3)}&aisTpCd=${link.group(4)}';
    rows.add(
      _LhRow(
        externalId: panId,
        title: title,
        category: cells[1],
        region: cells[3],
        detailUrl: detail,
        mi: mi,
        postedDate: posted,
        applicationEnd: end,
        closed: closed,
      ),
    );
  }
  return rows;
}


class _MyhomeRow {
  const _MyhomeRow({
    required this.externalId,
    required this.title,
    required this.organization,
    required this.region,
    required this.regionCount,
    required this.url,
    required this.supplyLabel,
    required this.housing,
    this.postedDate,
    this.winner,
    this.households,
    this.closed = false,
  });
  final String externalId; // 마이홈 공고 id
  final String title; // title
  final String organization; // organization
  final String region; // 지역 문구
  final int regionCount; // 걸친 시도 수
  final String url; // url
  final String supplyLabel; // supplyLabel
  final String housing; // 주택유형
  final String? postedDate; // postedDate
  final String? winner; // 당첨자 발표일
  final int? households; // 공급 호수
  final bool closed; // 모집완료면 true
}

/// 마이홈 목록 JSON. 깨진 본문이면 null.
({List<_MyhomeRow> rows, int rawCount, int total})? _parseMyhomeList(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final list = decoded['resultList'];
  final total = int.tryParse('${decoded['resultCnt'] ?? ''}') ?? 0;
  if (list is! List) return (rows: const [], rawCount: 0, total: total);
  final rows = <_MyhomeRow>[];
  for (final item in list) {
    if (item is! Map) continue;
    String text(String key) => compactText('${item[key] ?? ''}');
    final id = text('pblancId');
    final title = text('pblancNm');
    if (id.isEmpty || title.isEmpty) continue;
    final status = text('prgrStts');
    final url = text('url');
    var region = '';
    var count = 0;
    for (final (name, n) in const [
      ('brtcCodeNm', 'brtcCount'),
      ('lfstsAreaBrtcCodeNm', 'lfstsAreaBrtcCount'),
      ('mhshldBrtcCodeNm', 'mhshldBrtcCount'),
    ]) {
      if (text(name).isEmpty) continue;
      region = text(name);
      count = int.tryParse(text(n)) ?? 1;
      break;
    }
    final supply = text('suplyTyNm');
    final households = int.tryParse(text('suplyHoCo').replaceAll(',', ''));
    var housing = parseHousingType(text('houseTyNm'));
    if (housing == 'other') housing = parseHousingType('$supply $title');
    rows.add(
      _MyhomeRow(
        externalId: id,
        title: title,
        organization: text('suplyInsttNm').isEmpty ? '마이홈' : text('suplyInsttNm'),
        region: region,
        regionCount: count,
        url: url.startsWith('https://') ? url : '',
        supplyLabel: supply,
        housing: housing,
        postedDate: parseIsoDate(item['rcritPblancDe']),
        winner: parseIsoDate(item['przwnerPresnatnDe']),
        households: households != null && households > 0 ? households : null,
        closed: status.contains('완료') || status.contains('마감'),
      ),
    );
  }
  return (rows: rows, rawCount: list.length, total: total);
}