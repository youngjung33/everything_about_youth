import 'package:flutter/foundation.dart';

import '../../../../core/local/board_text.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/document_text.dart';
import '../../../../core/local/iso_date.dart';
import 'housing_attachments.dart';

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
    this.applicationStart,
    this.applicationEnd,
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
  final String? applicationStart; // applicationStart
  final String? applicationEnd; // applicationEnd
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
    'applicationStart': applicationStart,
    'applicationEnd': applicationEnd,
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
      applicationStart: raw['applicationStart'] is String ? raw['applicationStart'] as String : null,
      applicationEnd: raw['applicationEnd'] is String ? raw['applicationEnd'] as String : null,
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
  const _BoardRow({required this.externalId, required this.title, required this.detailUrl, this.postedDate});
  final String externalId; // externalId
  final String title; // title
  final String detailUrl; // detailUrl
  final String? postedDate; // postedDate
}

/// 키 없이 가져올 수 있는 SH·iH·GH 게시판. 실패하거나 robots 가 막으면 빈 목록.
class HousingBoardFetch {
  HousingBoardFetch(this._fetcher);

  final CatalogFetcher _fetcher; // _fetcher

  static const shListBase = 'https://www.i-sh.co.kr/main/lay2/program/S1T294C295/www/brd/m_241';
  static const ihList = 'https://www.ih.co.kr/main/bbs/bbsMsgList.do?bcd=notice&cate1=general&pgdiv=general&pgno=1';
  static const ghList =
      'https://www.gh.or.kr/gh/announcement-of-salerental001.do?mode=list&articleLimit=10&article.offset=0';

  static const lookbackDays = 120;
  static const undatedMaxAgeDays = 90;

  Future<List<BoardNotice>> load({required String today}) async {
    // 웹은 기관 게시판 CORS 로 본문을 받을 수 없어 포털 주소만 남긴다.
    if (kIsWeb) return const [];
    final items = <BoardNotice>[];
    items.addAll(await _loadSh(today));
    items.addAll(await _loadIh(today));
    items.addAll(await _loadGh(today));
    return items;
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
    final robots = await _fetcher.getText(Uri.parse('https://www.gh.or.kr/robots.txt'));
    if (robots != null && robotsAllowGh(robots) == false) return const [];
    return _collect(
      today: today,
      lists: [
        (
          maxPages: 8,
          url: (page) =>
              'https://www.gh.or.kr/gh/announcement-of-salerental001.do?mode=list&articleLimit=10&article.offset=${(page - 1) * 10}',
        ),
      ],
      parseList: (html, _) => _parseGhList(html),
      parseDetail: _parseGhDetail,
      parseAttachments: (html) => parseGhAttachments(html, 'https://www.gh.or.kr/gh/announcement-of-salerental001.do'),
      sido: '경기',
      organization: '경기주택도시공사',
      sourceLabel: 'GH경기주택도시공사',
      idPrefix: 'local_gh_',
      guess: guessGhSigungu,
      resolveSupply: (title) => RegExp(r'경기\s*행복주택').hasMatch(title) ? 'happy_housing' : null,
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
          if (row.postedDate != null && row.postedDate!.compareTo(cutoff) < 0) continue;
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
      final period = htmlPeriod.end != null ? htmlPeriod : extractApplicationPeriod(text);
      final eligibility = extractEligibilityExcerpt(text);
      if (period.end == null && row.postedDate != null && row.postedDate!.compareTo(undatedCutoff) < 0) continue;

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
          sigungu: guess(row.title),
          url: row.detailUrl,
          postedDate: row.postedDate,
          announcementDate: extractAnnouncementDate(text) ?? row.postedDate,
          applicationStart: period.start,
          applicationEnd: period.end,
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
    if (seq == null || uri.queryParameters['bcd'] != 'notice') continue;
    final title = htmlToPlain(match.group(2) ?? '');
    if (title.isEmpty) continue;
    rows.add(
      _BoardRow(
        externalId: seq,
        title: title,
        postedDate: parseIsoDate(_ihPostedDate(html, match.end) ?? '') ?? parseIsoDate(_nearbyDate(html, match.end)),
        detailUrl: 'https://www.ih.co.kr/main/bbs/bbsMsgDetail.do?bcd=notice&cate1=general&msg_seq=$seq&pgdiv=general',
      ),
    );
  }
  return rows;
}

const _ghNonHousingCategories = {'산업단지', '택지', '상가'};

List<_BoardRow> _parseGhList(String html) {
  final rows = <_BoardRow>[];
  final rowPattern = RegExp(r'<tr[^>]*>[\s\S]*?</tr>', caseSensitive: false);
  final categoryPattern = RegExp(r'''<td[^>]*class=["'][^"']*category[^"']*["'][^>]*>([\s\S]*?)</td>''', caseSensitive: false);
  final titlePattern = RegExp(
    r'''<td[^>]*class=["'][^"']*title[^"']*["'][^>]*>[\s\S]*?<a[^>]*articleNo=(\d+)[^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  final datePattern = RegExp(r'''<td[^>]*class=["'][^"']*date[^"']*["'][^>]*>([\s\S]*?)</td>''', caseSensitive: false);
  for (final rowMatch in rowPattern.allMatches(html)) {
    final rowHtml = rowMatch.group(0)!;
    final category = htmlToPlain(categoryPattern.firstMatch(rowHtml)?.group(1) ?? '');
    if (_ghNonHousingCategories.contains(category)) continue;
    final titleMatch = titlePattern.firstMatch(rowHtml);
    if (titleMatch == null) continue;
    final seq = titleMatch.group(1)!;
    final title = htmlToPlain(titleMatch.group(2) ?? '');
    if (title.isEmpty) continue;
    rows.add(
      _BoardRow(
        externalId: seq,
        title: title,
        postedDate: parseGhDate(htmlToPlain(datePattern.firstMatch(rowHtml)?.group(1) ?? '')),
        detailUrl: 'https://www.gh.or.kr/gh/announcement-of-salerental001.do?mode=view&articleNo=$seq',
      ),
    );
  }
  return rows;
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