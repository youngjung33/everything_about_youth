import '../../../../core/local/board_text.dart';
import '../../../../core/local/catalog_fetcher.dart';
import '../../../../core/local/document_text.dart';

final _skipFile = RegExp(r'cvplFileDownload\.do', caseSensitive: false);
final _fileHref = RegExp(
  r'''href=["']([^"']+(?:fileDownload|\.pdf|\.hwp|\.hwpx|download\.do)[^"']*)["']''',
  caseSensitive: false,
);
final _noticeView = RegExp(r'''notice_view\(['"](\d+)['"]\)[^>]*>([^<]+)''', caseSensitive: false);
final _openUrl = RegExp(r'''window\.open\(['"](https?:[^'"]+)['"]\)''', caseSensitive: false);
final _listPath = RegExp(
  r'''(?:href=["']|url\s*:\s*["'])([^"']*notice_list\.jsp[^"']*)''',
  caseSensitive: false,
);
final _hrefTitle = RegExp(r'''href=["']([^"']+)["'][^>]*>([^<]{6,})<''', caseSensitive: false);

/// 마이홈 공고의 기관 원문·공지·첨부에서 공식 접수 기간을 읽는다.
class OfficialPeriodReader {
  OfficialPeriodReader(this._fetcher);

  final CatalogFetcher _fetcher; // _fetcher

  /// 기간을 못 찾으면 시작·마감을 비운다. 조회 실패도 기간 없음으로 둔다.
  Future<({String? start, String? end})> read(String title, String url) async {
    final found = await _periodFromUrl(title, url, <String>{});
    return found ?? (start: null, end: null);
  }

  Future<({String? start, String? end})?> _periodFromUrl(String title, String url, Set<String> seen) async {
    if (url.isEmpty || seen.contains(url) || url.startsWith('javascript:')) return null;
    seen.add(url);
    final html = await _fetcher.getText(Uri.parse(url));
    if (html == null || html.trim().isEmpty) return null;

    final fromPage = extractApplicationPeriod(htmlToPlain(html));
    if (fromPage.end != null) return fromPage;

    final fromFile = await _periodFromAttachments(html, url);
    if (fromFile?.end != null) return fromFile;

    for (final match in _openUrl.allMatches(html)) {
      final nested = await _periodFromUrl(title, match.group(1) ?? '', seen);
      if (nested?.end != null) return nested;
    }

    if (_isHomepage(url)) {
      final followed = await _periodFromNoticeBoard(title, url, html, seen);
      if (followed?.end != null) return followed;
    }
    return null;
  }

  Future<({String? start, String? end})?> _periodFromAttachments(String html, String pageUrl) async {
    final files = [
      for (final match in _fileHref.allMatches(html)) _absolutize(match.group(1) ?? '', pageUrl),
    ].where((href) => href.isNotEmpty && !_skipFile.hasMatch(href)).take(2);
    for (final fileUrl in files) {
      final bytes = await _fetcher.getBytes(Uri.parse(fileUrl));
      if (bytes == null || bytes.isEmpty) continue;
      final text = extractDocumentText(bytes, filename: fileUrl);
      if (text == null || text.isEmpty) continue;
      final period = extractApplicationPeriod(text);
      if (period.end != null) return period;
    }
    return null;
  }

  Future<({String? start, String? end})?> _periodFromNoticeBoard(
    String title,
    String homepage,
    String html,
    Set<String> seen,
  ) async {
    final origin = Uri.parse(homepage).origin;
    final lists = <String>{
      for (final match in _listPath.allMatches(html)) _absolutize(match.group(1) ?? '', homepage),
    }..removeWhere((url) => url.isEmpty);
    if (lists.isEmpty && Uri.parse(homepage).host.contains('auc.or.kr')) {
      lists.add('$origin/jsp/guser/notice_list.jsp');
    }

    for (final listUrl in lists) {
      if (seen.contains(listUrl)) continue;
      seen.add(listUrl);
      final listHtml = await _fetcher.getText(Uri.parse(listUrl));
      if (listHtml == null || listHtml.trim().isEmpty) continue;
      for (final detailUrl in _matchingDetailUrls(listHtml, origin, title)) {
        final period = await _periodFromUrl(title, detailUrl, seen);
        if (period?.end != null) return period;
      }
    }
    return null;
  }
}

bool _isHomepage(String url) {
  try {
    final path = Uri.parse(url).path;
    return path.isEmpty || path == '/';
  } catch (_) {
    return false;
  }
}

String _absolutize(String href, String base) {
  try {
    return Uri.parse(base).resolve(href.replaceAll('&amp;', '&')).toString();
  } catch (_) {
    return '';
  }
}

List<String> _matchingDetailUrls(String listHtml, String origin, String title) {
  final urls = <String>[];
  for (final match in _noticeView.allMatches(listHtml)) {
    final id = match.group(1);
    final rowTitle = match.group(2) ?? '';
    if (id == null || id.isEmpty || !_similarTitle(title, rowTitle) || !isRecruitmentTitle(rowTitle)) continue;
    urls.add('$origin/jsp/guser/notice_view.jsp?Noticeid=$id');
  }
  for (final match in _hrefTitle.allMatches(listHtml)) {
    final href = match.group(1) ?? '';
    final rowTitle = match.group(2) ?? '';
    if (!_similarTitle(title, rowTitle) || !isRecruitmentTitle(rowTitle) || href.startsWith('javascript:')) {
      continue;
    }
    final url = _absolutize(href, origin);
    if (url.isNotEmpty) urls.add(url);
  }
  return urls.toSet().toList();
}

String _normalizeTitle(String title) =>
    title.replaceAll(RegExp(r'[^0-9A-Za-z가-힣]'), '').toLowerCase();

bool _similarTitle(String noticeTitle, String rowTitle) {
  final left = _normalizeTitle(noticeTitle);
  final right = _normalizeTitle(rowTitle);
  if (left.isEmpty || right.isEmpty) return false;
  if (left.contains(right) || right.contains(left)) return true;
  final keys = _distinctiveKeys(noticeTitle);
  return keys.isNotEmpty && keys.every((key) => right.contains(_normalizeTitle(key)));
}

List<String> _distinctiveKeys(String title) {
  final compact = title.replaceAll(RegExp(r'\s+'), '');
  return [
    for (final match in RegExp(r'[가-힣]{2,}\d+차|[가-힣]{2,}초교|[A-Za-z]?\d+BL', caseSensitive: false).allMatches(compact))
      match.group(0)!,
  ];
}
