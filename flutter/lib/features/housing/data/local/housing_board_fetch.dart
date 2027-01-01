import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../core/local/board_text.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/document_text.dart';
import '../../../../core/local/iso_date.dart';
import 'housing_attachments.dart';
import 'official_period_reader.dart';

/// 게시판에서 읽은 공고 한 줄.
class BoardNotice {
  const BoardNotice({
    required this.id,
    required this.title,
    required this.organization,
    required this.sourceLabel,
    required this.sido,
    required this.url,
    this.sigungu,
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
  });

  final String id; // id
  final String title; // title
  final String organization; // organization
  final String sourceLabel; // sourceLabel
  final String sido; // sido
  final String? sigungu; // sigungu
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

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'organization': organization,
    'sourceLabel': sourceLabel,
    'sido': sido,
    'sigungu': sigungu,
    'url': url,
    'postedDate': postedDate,
    'announcementDate': announcementDate,
    'winnerAnnouncementDate': winnerAnnouncementDate,
    'applicationStart': applicationStart,
    'applicationEnd': applicationEnd,
    'receptionClosed': receptionClosed,
    'eligibilityText': eligibilityText,
    'totalHouseholds': totalHouseholds,
    'minDeposit': minDeposit,
    'minMonthlyRent': minMonthlyRent,
    'minAreaM2': minAreaM2,
    'maxAreaM2': maxAreaM2,
    'supplyType': supplyType,
    'supplyTypeLabel': supplyTypeLabel,
    'housingTypes': housingTypes,
    'housingTypeLabels': housingTypeLabels,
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
    return BoardNotice(
      id: id,
      title: title,
      organization: '${raw['organization'] ?? ''}',
      sourceLabel: '${raw['sourceLabel'] ?? ''}',
      sido: '${raw['sido'] ?? ''}',
      sigungu: raw['sigungu'] is String && (raw['sigungu'] as String).isNotEmpty ? raw['sigungu'] as String : null,
      url: '${raw['url'] ?? ''}',
      postedDate: raw['postedDate'] is String ? raw['postedDate'] as String : null,
      announcementDate: raw['announcementDate'] is String ? raw['announcementDate'] as String : null,
      winnerAnnouncementDate: raw['winnerAnnouncementDate'] is String ? raw['winnerAnnouncementDate'] as String : null,
      applicationStart: raw['applicationStart'] is String ? raw['applicationStart'] as String : null,
      applicationEnd: raw['applicationEnd'] is String ? raw['applicationEnd'] as String : null,
      receptionClosed: raw['receptionClosed'] == true,
      eligibilityText: raw['eligibilityText'] is String ? raw['eligibilityText'] as String : null,
      totalHouseholds: raw['totalHouseholds'] is num ? (raw['totalHouseholds'] as num).toInt() : int.tryParse('${raw['totalHouseholds'] ?? ''}'),
      minDeposit: raw['minDeposit'] is num ? (raw['minDeposit'] as num).toInt() : int.tryParse('${raw['minDeposit'] ?? ''}'),
      minMonthlyRent: raw['minMonthlyRent'] is num ? (raw['minMonthlyRent'] as num).toInt() : int.tryParse('${raw['minMonthlyRent'] ?? ''}'),
      minAreaM2: raw['minAreaM2'] is num ? (raw['minAreaM2'] as num).toDouble() : double.tryParse('${raw['minAreaM2'] ?? ''}'),
      maxAreaM2: raw['maxAreaM2'] is num ? (raw['maxAreaM2'] as num).toDouble() : double.tryParse('${raw['maxAreaM2'] ?? ''}'),
      supplyType: '${raw['supplyType'] ?? 'other'}',
      supplyTypeLabel: '${raw['supplyTypeLabel'] ?? '기타'}',
      housingTypes: strings(raw['housingTypes']),
      housingTypeLabels: strings(raw['housingTypeLabels']),
    );
  }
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
  });
  final String externalId; // externalId
  final String title; // title
  final String detailUrl; // detailUrl
  final String? postedDate; // postedDate
  final String? applicationEnd; // applicationEnd
  final bool closed; // closed
  final bool openEnded; // 목록 마감일이 비어 상시 접수로 보이는지
  final String? sigungu; // sigungu
}

/// 키 없이 가져올 수 있는 SH·iH·GH·청약홈·LH·마이홈 목록. 실패하거나 robots 가 막으면 빈 목록.
class HousingBoardFetch {
  HousingBoardFetch(this._fetcher);

  final CatalogFetcher _fetcher; // _fetcher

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

  Future<List<BoardNotice>> load({required String today}) async {
    // 웹은 기관 게시판 CORS 로 본문을 받을 수 없어 포털 주소만 남긴다.
    if (kIsWeb) return const [];
    final items = <BoardNotice>[];
    items.addAll(await _loadSh(today));
    items.addAll(await _loadIh(today));
    items.addAll(await _loadGh(today));
    items.addAll(await _loadApplyhome(today));
    items.addAll(await _loadLh(today));
    items.addAll(await _loadMyhome(today, items));
    return items;
  }

  Future<List<BoardNotice>> _loadApplyhome(String today) async {
    final cutoff = shiftIsoDate(today, -lookbackDays);
    final items = <BoardNotice>[];
    final seen = <String>{};
    const lists = [
      (kind: 'apt', url: 'https://www.applyhome.co.kr/ai/aia/selectAPTLttotPblancListView.do'),
      (kind: 'remndr', url: 'https://www.applyhome.co.kr/ai/aia/selectAPTRemndrLttotPblancListView.do'),
      (kind: 'other', url: 'https://www.applyhome.co.kr/ai/aia/selectOtherLttotPblancListView.do'),
    ];
    for (final list in lists) {
      for (var page = 1; page <= 20; page++) {
        final html = await _fetcher.getText(Uri.parse('${list.url}?pageIndex=$page'));
        if (html == null || html.trim().isEmpty) break;
        final rows = _parseApplyhomeList(html, list.kind);
        if (rows.isEmpty) break;
        var reachedCutoff = false;
        for (final row in rows) {
          if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0) {
            reachedCutoff = true;
            continue;
          }
          if (row.applicationEnd == null) continue;
          if (!seen.add(row.id)) continue;
          items.add(row);
        }
        final last = rows.last;
        if (reachedCutoff || (last.postedDate != null && last.postedDate!.compareTo(cutoff) < 0)) break;
      }
    }
    return items;
  }

  Future<List<BoardNotice>> _loadLh(String today) async {
    final cutoff = shiftIsoDate(today, -lhLookbackDays);
    final startDt = cutoff;
    final pending = <_LhRow>[];
    final seen = <String>{};
    for (final mi in const ['1026', '1027']) {
      for (var page = 1; page <= lhMaxPages; page++) {
        var html = await _fetcher.postText(Uri.parse(lhList), {
          'mi': mi,
          'currPage': '$page',
          'panSs': '',
          'schTy': '0',
          'startDt': startDt,
          'endDt': today,
        });
        // listCo 를 넣으면 LH 가 목록 대신 짧은 오류 페이지를 준다.
        if (!_looksLikeLhList(html)) {
          html = await _fetcher.getText(Uri.parse('$lhList?mi=$mi&panSs=&currPage=$page'));
        }
        if (html == null || html.trim().isEmpty) break;
        final rows = _parseLhList(html, mi);
        if (rows.isEmpty) break;
        var reachedCutoff = false;
        for (final row in rows) {
          if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0 && row.closed) {
            reachedCutoff = true;
            continue;
          }
          if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0 && !row.closed) {
            // 상시·정정처럼 게시가 오래돼도 아직 열린 공고는 남긴다.
          } else if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0) {
            reachedCutoff = true;
            continue;
          }
          if (!seen.add(row.externalId)) continue;
          pending.add(row);
        }
        final last = rows.last;
        if (reachedCutoff || (last.postedDate != null && last.postedDate!.compareTo(cutoff) < 0 && rows.every((row) => row.closed))) {
          break;
        }
      }
    }
    return _mapPool(pending, 6, _lhNotice);
  }

  Future<List<BoardNotice>> _loadMyhome(String today, List<BoardNotice> existing) async {
    final seenTitles = {
      for (final row in existing) compactText(row.title).replaceAll(' ', ''),
    };
    final seenUrls = {for (final row in existing) row.url};
    final begin = shiftIsoDate(today, -lhLookbackDays).replaceAll('-', '').substring(0, 6);
    final end = today.replaceAll('-', '').substring(0, 6);
    final pending = <_MyhomeRow>[];
    for (var page = 1; page <= myhomeMaxPages; page++) {
      final raw = await _fetcher.postText(Uri.parse(myhomeList), {
        'pageIndex': '$page',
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
      if (raw == null || raw.trim().isEmpty) break;
      final parsed = _parseMyhomeList(raw);
      if (parsed == null) break;
      if (parsed.rawCount == 0) break;
      for (final row in parsed.rows) {
        if (!isRecruitmentTitle(row.title)) continue;
        final titleKey = compactText(row.title).replaceAll(' ', '');
        if (seenTitles.contains(titleKey) || (row.url.isNotEmpty && seenUrls.contains(row.url))) continue;
        seenTitles.add(titleKey);
        if (row.url.isNotEmpty) seenUrls.add(row.url);
        pending.add(row);
      }
      if (parsed.rawCount < 5) break;
    }
    return _mapPool(pending, 4, _myhomeNotice);
  }

  Future<BoardNotice> _myhomeNotice(_MyhomeRow row) async {
    String? start;
    String? end;
    String? winner;
    String? eligibility;
    final html = await _fetcher.getText(Uri.parse('$myhomeDetail?pblancId=${row.externalId}'));
    if (html != null && html.trim().isNotEmpty) {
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
    final supply = parseSupplyType('${row.supplyLabel} ${row.title}');
    final housing = parseHousingType('${row.supplyLabel} ${row.title}');
    return BoardNotice(
      id: 'local_myhome_${row.externalId}',
      title: row.title,
      organization: row.organization,
      sourceLabel: '마이홈',
      sido: row.sido,
      url: row.url.isNotEmpty ? row.url : '$myhomeDetail?pblancId=${row.externalId}',
      postedDate: row.postedDate,
      announcementDate: row.postedDate,
      winnerAnnouncementDate: winner,
      applicationStart: start,
      applicationEnd: end,
      receptionClosed: row.closed,
      eligibilityText: eligibility,
      supplyType: supply,
      supplyTypeLabel: supplyTypeLabel(supply),
      housingTypes: housing == 'other' ? const [] : [housing],
      housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
    );
  }

  Future<({String? start, String? end})> _lhOfficialPeriod(String url) async {
    final html = await _fetcher.getText(Uri.parse(url));
    if (html == null || html.trim().isEmpty) return (start: null, end: null);
    return parseLhApplicationPeriod(html);
  }

  Future<BoardNotice> _lhNotice(_LhRow row) async {
    String? start;
    var end = row.applicationEnd;
    var closed = row.closed;
    var eligibility = row.applicationEnd == null ? null : '접수 마감: ${row.applicationEnd}';
    String? winner;
    final html = await _fetcher.getText(Uri.parse(row.detailUrl));
    if (html != null && html.trim().isNotEmpty) {
      final text = htmlToPlain(html);
      final status = RegExp(r'공고상태\s*(접수마감|당첨자발표|계약마감|공고중|접수중|정정공고중)').firstMatch(text)?.group(1);
      if (status == '접수마감' || status == '당첨자발표' || status == '계약마감') closed = true;
      final period = parseLhApplicationPeriod(html);
      start = period.start ?? start;
      end = period.end ?? end;
      eligibility = extractEligibilityExcerpt(text) ?? eligibility;
      winner = extractWinnerAnnouncementDate(text);
    }
    var supply = parseSupplyType('${row.category} ${row.title}');
    if (supply == 'private_sale' && (row.category.contains('분양') || row.title.contains('공공분양'))) {
      supply = 'public_sale';
    }
    if (row.mi == '1027' && supply == 'other') supply = 'public_sale';
    final housing = parseHousingType('${row.category} ${row.title}');
    return BoardNotice(
      id: 'local_lh_${row.externalId}',
      title: row.title,
      organization: '한국토지주택공사',
      sourceLabel: 'LH 분양임대공고',
      sido: row.sido,
      url: row.detailUrl,
      postedDate: row.postedDate,
      announcementDate: row.postedDate,
      winnerAnnouncementDate: winner,
      applicationStart: start,
      applicationEnd: end,
      receptionClosed: closed,
      eligibilityText: eligibility,
      supplyType: supply,
      supplyTypeLabel: supplyTypeLabel(supply),
      housingTypes: housing == 'other' ? const [] : [housing],
      housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
    );
  }

  Future<List<BoardNotice>> _loadSh(String today) {
    return _collect(
      today: today,
      lists: [
        for (final category in [1, 2, 3]) (maxPages: 4, url: (page) => '$shListBase/list.do?multi_itm_seq=$category&page=$page'),
      ],
      parseList: (html, listUrl) => _parseShList(html, listUrl),
      parseDetail: _parseShDetail,
      parseAttachments: parseShAttachments,
      sido: '서울',
      organization: '서울주택도시공사',
      sourceLabel: 'SH서울주택도시개발공사',
      idPrefix: 'local_sh_',
      guess: guessSeoulSigungu,
      resolveSupply: (title) {
        if (RegExp(r'청년안심주택').hasMatch(title)) return 'public_support_rental';
        if (RegExp(r'미리내집|장기안심').hasMatch(title)) return 'long_term_jeonse';
        return null;
      },
    );
  }

  Future<List<BoardNotice>> _loadIh(String today) {
    return _collect(
      today: today,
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
      idPrefix: 'local_ih_',
      guess: (title) => guessSigungu(title, incheonSigungu),
      resolveSupply: (title) => RegExp(r'천원주택').hasMatch(title) ? 'jeonse_rental' : null,
    );
  }

  Future<List<BoardNotice>> _loadGh(String today) async {
    final robots = await _fetcher.getText(Uri.parse('https://apply.gh.or.kr/robots.txt'));
    if (robots != null && robotsAllowGh(robots) == false) return const [];
    return _collect(
      today: today,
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
      idPrefix: 'local_gh_',
      guess: guessGhSigungu,
      resolveSupply: (title) {
        if (RegExp(r'경기\s*행복주택').hasMatch(title)) return 'happy_housing';
        if (RegExp(r'장기전세').hasMatch(title)) return 'long_term_jeonse';
        return null;
      },
    );
  }

  Future<List<BoardNotice>> _collect({
    required String today,
    required List<({int maxPages, String Function(int page) url})> lists,
    required List<_BoardRow> Function(String html, String listUrl) parseList,
    required String Function(String html) parseDetail,
    required List<HousingAttachment> Function(String html) parseAttachments,
    required String sido,
    required String organization,
    required String sourceLabel,
    required String idPrefix,
    required String? Function(String title) guess,
    required String? Function(String title) resolveSupply,
  }) async {
    final cutoff = shiftIsoDate(today, -lookbackDays);
    final undatedCutoff = shiftIsoDate(today, -undatedMaxAgeDays);
    final rows = <String, _BoardRow>{};

    for (final list in lists) {
      for (var page = 1; page <= list.maxPages; page++) {
        final listUrl = list.url(page);
        final html = await _fetcher.getText(Uri.parse(listUrl));
        if (html == null) break;
        final pageRows = parseList(html, listUrl);
        if (pageRows.isEmpty) break;
        for (final row in pageRows) {
          final rollingOpen = row.openEnded && !row.closed;
          if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0 && !rollingOpen) continue;
          if (!isRecruitmentTitle(row.title)) continue;
          rows[row.externalId] = row;
        }
        final last = pageRows.last;
        if (last.postedDate != null && last.postedDate!.compareTo(cutoff) < 0) break;
      }
    }

    final drafts = <BoardNotice>[];
    for (final row in rows.values) {
      final html = await _fetcher.getText(Uri.parse(row.detailUrl));
      if (html == null || html.trim().isEmpty) continue;
      final htmlText = parseDetail(html);
      var text = htmlText;
      final attached = await _attachmentText(html, parseAttachments);
      final htmlPeriod = extractApplicationPeriod(text);
      if (attached != null && attached.isNotEmpty) {
        text = '$text $attached';
      }
      var period = htmlPeriod.end != null ? htmlPeriod : extractApplicationPeriod(text);
      if (period.end == null && row.applicationEnd != null) {
        period = (start: period.start, end: row.applicationEnd);
      }
      final receptionClosed = row.closed;
      final eligibility = extractEligibilityExcerpt(text);
      if (period.end == null && period.start == null && row.postedDate != null && row.postedDate!.compareTo(undatedCutoff) < 0) continue;

      var supply = resolveSupply(row.title) ?? parseSupplyType(row.title);
      if (supply == 'other') supply = parseSupplyType('${row.title} ${text.length > 400 ? text.substring(0, 400) : text}');
      final housing = parseHousingType(row.title);
      final area = extractAreaRange(text);
      drafts.add(
        BoardNotice(
          id: '$idPrefix${row.externalId}',
          title: compactText(row.title),
          organization: organization,
          sourceLabel: sourceLabel,
          sido: sido,
          sigungu: row.sigungu ?? guess(row.title),
          url: row.detailUrl,
          postedDate: row.postedDate,
          announcementDate: extractAnnouncementDate(text) ?? row.postedDate,
          winnerAnnouncementDate: extractWinnerAnnouncementDate(text),
          applicationStart: period.start,
          applicationEnd: period.end,
          receptionClosed: receptionClosed,
          eligibilityText: eligibility,
          totalHouseholds: extractHouseholds(text),
          minDeposit: extractMinDepositWon(text),
          minMonthlyRent: extractMinMonthlyRentWon(text),
          minAreaM2: area.min,
          maxAreaM2: area.max,
          supplyType: supply,
          supplyTypeLabel: supplyTypeLabel(supply),
          housingTypes: housing == 'other' ? const [] : [housing],
          housingTypeLabels: housing == 'other' ? const [] : [housingTypeLabel(housing)],
        ),
      );
    }
    return drafts;
  }

  Future<String?> _attachmentText(String html, List<HousingAttachment> Function(String html) parseAttachments) async {
    final parts = <String>[];
    for (final file in parseAttachments(html)) {
      final bytes = await _fetcher.getBytes(Uri.parse(file.url));
      if (bytes == null || bytes.isEmpty) continue;
      final text = extractDocumentText(bytes, filename: file.filename);
      if (text == null || text.isEmpty) continue;
      parts.add(text);
      final period = extractApplicationPeriod(text);
      if (period.end != null && extractEligibilityExcerpt(text) != null) break;
    }
    if (parts.isEmpty) return null;
    return parts.join(' ');
  }
}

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
    late final String periodText;
    if (list == 'apt' && cells.length >= 8) {
      sido = cells[0];
      category = cells[1];
      organization = cells[4];
      announcement = parseIsoDate(cells[6]);
      periodText = cells[7];
    } else if (list == 'remndr' && cells.length >= 6) {
      sido = cells[0];
      category = cells[1];
      organization = cells[3];
      announcement = parseIsoDate(cells[4]);
      periodText = cells[5];
    } else if (list == 'other' && cells.length >= 7) {
      sido = cells[0];
      category = cells[1];
      organization = cells[3];
      announcement = parseIsoDate(cells[5]);
      periodText = cells[6];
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
    if (category.contains('공공지원')) {
      supply = 'public_support_rental';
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
        sido: sido,
        url: detail,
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
    required this.sido,
    required this.detailUrl,
    required this.mi,
    this.postedDate,
    this.applicationEnd,
    this.closed = false,
  });
  final String externalId; // LH 공고 id
  final String title; // title
  final String category; // 목록 유형
  final String sido; // sido
  final String detailUrl; // detailUrl
  final String mi; // 임대 1026, 분양 1027
  final String? postedDate; // postedDate
  final String? applicationEnd; // applicationEnd
  final bool closed; // 목록 상태가 마감·발표이면 true
}

class _MyhomeRow {
  const _MyhomeRow({
    required this.externalId,
    required this.title,
    required this.organization,
    required this.sido,
    required this.url,
    required this.supplyLabel,
    this.postedDate,
    this.closed = false,
  });
  final String externalId; // 마이홈 공고 id
  final String title; // title
  final String organization; // organization
  final String sido; // sido
  final String url; // url
  final String supplyLabel; // supplyLabel
  final String? postedDate; // postedDate
  final bool closed; // 모집완료면 true
}

/// 마이홈 목록 JSON. 깨진 본문이면 null.
({List<_MyhomeRow> rows, int rawCount})? _parseMyhomeList(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final list = decoded['resultList'];
  if (list is! List) return (rows: const [], rawCount: 0);
  final rows = <_MyhomeRow>[];
  for (final item in list) {
    if (item is! Map) continue;
    final id = '${item['pblancId'] ?? ''}'.trim();
    final title = compactText('${item['pblancNm'] ?? ''}');
    if (id.isEmpty || title.isEmpty) continue;
    final status = '${item['prgrStts'] ?? ''}';
    final url = '${item['url'] ?? ''}'.trim();
    rows.add(
      _MyhomeRow(
        externalId: id,
        title: title,
        organization: compactText('${item['suplyInsttNm'] ?? ''}').isEmpty ? '마이홈' : compactText('${item['suplyInsttNm']}'),
        sido: parseLocalSido('${item['brtcCodeNm'] ?? ''} ${item['lfstsAreaBrtcCodeNm'] ?? ''} $title'),
        url: url.startsWith('https://') ? url : '',
        supplyLabel: '${item['suplyTyNm'] ?? ''}',
        postedDate: parseIsoDate(item['rcritPblancDe']),
        closed: status.contains('완료') || status.contains('마감'),
      ),
    );
  }
  return (rows: rows, rawCount: list.length);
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
    if (title.isEmpty || !isRecruitmentTitle(title)) continue;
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
        sido: parseLocalSido(cells[3]),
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

/// LH 목록 지역 문구를 앱 시도 단축명으로 바꾼다.
String parseLocalSido(String text) {
  final t = compactText(text);
  if (RegExp(r'전남\s*광주\s*통합').hasMatch(t)) return '전남';
  const aliases = <(String, List<String>)>[
    ('서울', ['서울특별시', '서울시', '서울']),
    ('부산', ['부산광역시', '부산시', '부산']),
    ('대구', ['대구광역시', '대구시', '대구']),
    ('인천', ['인천광역시', '인천시', '인천']),
    ('광주', ['광주광역시', '광주시', '광주']),
    ('대전', ['대전광역시', '대전시', '대전']),
    ('울산', ['울산광역시', '울산시', '울산']),
    ('세종', ['세종특별자치시', '세종시', '세종']),
    ('경기', ['경기도', '경기']),
    ('강원', ['강원특별자치도', '강원도', '강원']),
    ('충북', ['충청북도', '충북']),
    ('충남', ['충청남도', '충남']),
    ('전북', ['전북특별자치도', '전라북도', '전북']),
    ('전남', ['전라남도', '전남']),
    ('경북', ['경상북도', '경북']),
    ('경남', ['경상남도', '경남']),
    ('제주', ['제주특별자치도', '제주도', '제주']),
  ];
  for (final alias in aliases) {
    for (final name in alias.$2) {
      if (t.contains(name)) return alias.$1;
    }
  }
  return t;
}