import 'dart:convert';

import '../../../../core/local/board_text.dart';

/// 게시판 상세 HTML 에서 찾은 공개 첨부.
class HousingAttachment {
  const HousingAttachment({required this.url, required this.filename});

  final String url; // url
  final String filename; // filename
}

final _skipName = RegExp(r'(서식|신청서|제출|동의서|위임장|각서)');
final _preferName = RegExp(r'(공고|모집|입주자)');

/// SH `initParam.downList` 첨부를 읽는다.
List<HousingAttachment> parseShAttachments(String html) {
  final match = RegExp(r'initParam\.downList\s*=\s*(\[[\s\S]*?\]);').firstMatch(html);
  if (match == null) return const [];
  try {
    final decoded = jsonDecode(match.group(1)!);
    if (decoded is! List) return const [];
    final items = <HousingAttachment>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final brdId = '${raw['brdId'] ?? ''}';
      final seq = '${raw['seq'] ?? ''}';
      final fileSeq = '${raw['fileSeq'] ?? ''}';
      final fileTp = '${raw['fileTp'] ?? 'A'}';
      final name = '${raw['oriFileNm'] ?? ''}';
      if (brdId.isEmpty || seq.isEmpty || fileSeq.isEmpty) continue;
      items.add(
        HousingAttachment(
          filename: name,
          url: 'https://www.i-sh.co.kr/main/com/file/innoFD.do?brdId=$brdId&seq=$seq&fileTp=$fileTp&fileSeq=$fileSeq',
        ),
      );
    }
    return _rank(items);
  } on FormatException {
    return const [];
  }
}

/// iH 첨부 다운로드 링크를 읽는다.
List<HousingAttachment> parseIhAttachments(String html) {
  final items = <HousingAttachment>[];
  final pattern = RegExp(
    r'''href=["']([^"']*bbsMsgFileDown\.do\?[^"']+)["'][^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(html)) {
    final href = decodeHtml(match.group(1) ?? '');
    final uri = Uri.tryParse(href.startsWith('http') ? href : 'https://www.ih.co.kr$href');
    if (uri == null) continue;
    final name = htmlToPlain(match.group(2) ?? '');
    items.add(HousingAttachment(url: uri.toString(), filename: name));
  }
  return _rank(items);
}

/// GH 첨부 다운로드 링크를 읽는다.
List<HousingAttachment> parseGhAttachments(String html, String detailUrl) {
  final items = <HousingAttachment>[];
  final pattern = RegExp(
    r'''href=["']([^"']*(?:mode=download|selectFileDown\.do)[^"']*)["'][^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(html)) {
    final href = decodeHtml(match.group(1) ?? '');
    final uri = Uri.tryParse(href.startsWith('http') ? href : Uri.parse(detailUrl).resolve(href).toString());
    if (uri == null) continue;
    items.add(HousingAttachment(url: uri.toString(), filename: htmlToPlain(match.group(2) ?? '')));
  }
  return _rank(items);
}

List<HousingAttachment> _rank(List<HousingAttachment> items) {
  final unique = <String, HousingAttachment>{};
  for (final item in items) {
    unique.putIfAbsent(item.url, () => item);
  }
  final ranked = unique.values.toList()
    ..sort((a, b) {
      final as = _score(a.filename);
      final bs = _score(b.filename);
      return bs.compareTo(as);
    });
  return [
    for (final item in ranked)
      if (_score(item.filename) >= 0) item,
  ].take(2).toList();
}

String _attachmentName(String filename) => filename.replaceFirst(RegExp(r'\s*\([\d,]+\s*[Bb]ytes?\)\s*$'), '').trim();

int _score(String filename) {
  final name = _attachmentName(filename);
  if (_skipName.hasMatch(name) && !_preferName.hasMatch(name)) return -1;
  var score = 0;
  if (_preferName.hasMatch(name)) score += 2;
  final lower = name.toLowerCase();
  if (lower.endsWith('.hwp') || lower.endsWith('.hwpx')) {
    score += 2;
  } else if (lower.endsWith('.pdf')) {
    score += 1;
  }
  return score;
}
