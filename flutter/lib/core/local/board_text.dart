import 'iso_date.dart';

final _fullDate = RegExp(r'(\d{4})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})');
final _shortYearDate = RegExp(r'(?<!\d)(\d{2})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})');
final _partialDate = RegExp(r'(\d{1,2})\s*[.월/]\s*(\d{1,2})');
final _dayOnly = RegExp(r'(\d{1,2})\s*일');

const _periodLabels = [
  '온라인접수기간',
  '접수처운영기간',
  '접수기간',
  '신청기간',
  '청약접수',
  '신청접수',
  '접수일정',
  '모집기간',
  '접수일',
  '청약신청일정',
  '인터넷 청약',
  '인터넷청약',
  '신청일정',
  '모집일정',
  '서류접수',
];

/// "…기간" 라벨. 어디를 띄어 써도 같은 라벨로 읽는다.
const _periodWords = ['온라인접수기간', '접수처운영기간', '서류접수기간', '접수기간', '신청기간', '모집기간'];

/// 낱말 사이만 띄어 쓴 라벨. "접수일 정정"을 접수일정으로 읽지 않도록 낱말 안은 붙어 있어야 한다.
const _splitWords = [
  ['청약신청', '일정'],
  ['접수', '일정'],
  ['신청', '일정'],
  ['모집', '일정'],
  ['서류', '접수'],
];

/// 글자마다 띄어 썼을 때만 붙이는 라벨과 중단어. 긴 것부터 적는다.
const _spacedWords = [
  '서류제출대상자',
  '청약신청일정',
  '당첨자발표',
  '합격자발표',
  '대상자발표',
  '입주가능일',
  '인터넷청약',
  '접수일정',
  '신청일정',
  '모집일정',
  '서류접수',
  '서류제출',
  '서류심사',
  '자격심사',
  '청약접수',
  '신청접수',
  '접수일',
];

final _labelSpacing = <(RegExp, String)>[
  for (final word in _periodWords) (RegExp(word.split('').join(r'\s*')), word),
  for (final word in _spacedWords) (RegExp(word.split('').join(r'\s+')), word),
  for (final parts in _splitWords) (RegExp(parts.join(r'\s+')), parts.join()),
];

/// "접 수 기 간"처럼 띄어 쓴 라벨을 붙여 띄어쓰기와 상관없이 찾게 한다.
String _joinSpacedLabels(String body) =>
    _labelSpacing.fold(body, (text, rule) => text.replaceAll(rule.$1, rule.$2));

/// HTML 엔티티를 글자로 되돌린다.
String decodeHtml(String text) {
  var out = text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&middot;', '·')
      .replaceAll('&rarr;', '→')
      .replaceAll('&ndash;', '-')
      .replaceAll('&mdash;', '-');
  out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
    final code = int.tryParse(match.group(1)!);
    if (code == null || code <= 0) return match.group(0)!;
    return String.fromCharCode(code);
  });
  return out.replaceAllMapped(RegExp(r'&#x([0-9A-Fa-f]+);'), (match) {
    final code = int.tryParse(match.group(1)!, radix: 16);
    if (code == null || code <= 0) return match.group(0)!;
    return String.fromCharCode(code);
  });
}

/// 연속 공백을 한 칸으로 줄인다.
String compactText(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

/// HTML 태그를 걷어 본문 텍스트로 만든다.
String htmlToPlain(String html) => compactText(
  decodeHtml(
    html.replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ').replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ').replaceAll(RegExp(r'<[^>]+>'), ' '),
  ),
);

/// 라벨이 더 긴 단어의 일부이거나 청약 접수가 아닌 안내이면 true.
bool _isIgnoredPeriodLabel(String body, String label, int idx) {
  final before = body.substring((idx - 3).clamp(0, idx), idx);
  final afterEnd = (idx + label.length + 12).clamp(0, body.length);
  final after = body.substring(idx + label.length, afterEnd).trimLeft();
  if ((label == '접수기간' || label == '접수일') && RegExp(r'(?:서류|등기) ?$').hasMatch(before)) return true;
  // 예약신청기간 안의 신청기간은 전시관 예약이지 청약 접수가 아니다.
  if (label == '신청기간' && RegExp(r'예약\s*$').hasMatch(before)) return true;
  if ((label == '청약접수' || label == '신청접수') && RegExp(r'^(불가|만\s*가능)').hasMatch(after)) return true;
  if ((label == '인터넷 청약' || label == '인터넷청약') && after.startsWith('접수')) return true;
  return false;
}

/// 라벨이 더 긴 단어의 일부이면 건너뛴다. 예: 서류접수기간 안의 접수기간, 무주택 판정에 쓰는 등기접수일.
int _findPeriodLabel(String body, String label, int from) {
  var idx = from;
  while (true) {
    idx = body.indexOf(label, idx);
    if (idx < 0) return -1;
    if (_isIgnoredPeriodLabel(body, label, idx)) {
      idx += label.length;
      continue;
    }
    return idx;
  }
}

List<({String? start, String? end})> _collectLabeledPeriods(String body, List<String> labels) {
  final periods = <({String? start, String? end})>[];
  for (final label in labels) {
    var from = 0;
    while (true) {
      final idx = _findPeriodLabel(body, label, from);
      if (idx < 0) break;
      from = idx + label.length;
      final afterLabel = body.substring(from, (from + 8).clamp(0, body.length)).trimLeft();
      if (afterLabel.contains('결과')) continue;
      if (RegExp(r'^(이|가)\s*(끝난|종료)').hasMatch(afterLabel)) continue;
      if (RegExp(r'^변경').hasMatch(afterLabel)) continue;
      final parsed = _periodAfterLabel(body, idx, label);
      if (parsed.start != null) periods.add(parsed);
    }
  }
  return periods;
}

({String? start, String? end}) _expandLabeledDates(String body, int idx, ({String? start, String? end}) period) {
  final endAt = (idx + 420).clamp(0, body.length);
  final slice = body.substring(idx, endAt);
  final stop = RegExp(r'서류심사|자격심사|서류제출|서류접수기간|당첨|합격자발표|대상자발표|입주가능일').firstMatch(slice);
  final window = stop == null ? slice : slice.substring(0, stop.start);
  var start = period.start;
  var end = period.end;
  final seen = <String>{};
  for (final match in _fullDate.allMatches(window)) {
    if (_dateIsSince(window, match.end)) continue;
    final date = parseIsoDate(match.group(0));
    if (date != null) seen.add(date);
  }
  for (final match in _shortYearDate.allMatches(window)) {
    if (_dateIsSince(window, match.end)) continue;
    final date = parseIsoDate('20${match.group(1)}-${match.group(2)}-${match.group(3)}');
    if (date != null) seen.add(date);
  }
  for (final date in seen) {
    if (start == null || date.compareTo(start) < 0) start = date;
    if (end == null || date.compareTo(end) > 0) end = date;
  }
  // "9.1 ~ 소진 시까지"는 시작일을 다시 읽은 것뿐이므로 마감이 아니다.
  if (period.end == null && end == start) end = null;
  return orderDateRange(start, end);
}

/// 같은 날 시작하는 기간에 마감일이 따로 적혀 있으면 true. 시작일만 읽힌 하루짜리는 마감이 적힌 것으로 보지 않는다.
bool _hasDatedEnd(List<({String? start, String? end})> periods, String start) =>
    periods.any((p) => p.start == start && p.end != null && p.end!.compareTo(start) > 0);

/// 여러 접수 기간을 하나의 창으로 합친다. 열린 마감이 있으면 마감을 비우되,
/// 시작일이 같은 기간에 마감이 적혀 있으면 같은 회차로 보고 그 마감을 쓴다.
({String? start, String? end}) unionApplicationPeriods(List<({String? start, String? end})> periods) {
  String? start;
  String? end;
  var openEnded = false;
  var any = false;
  for (final period in periods) {
    if (period.start == null && period.end == null) continue;
    any = true;
    if (period.start != null && (start == null || period.start!.compareTo(start) < 0)) start = period.start;
    if (period.start != null && period.end == null && !_hasDatedEnd(periods, period.start!)) openEnded = true;
    if (period.end != null && (end == null || period.end!.compareTo(end) > 0)) end = period.end;
  }
  if (!any) return (start: null, end: null);
  if (openEnded) return (start: start, end: null);
  return orderDateRange(start, end);
}

bool _isSchedulePeriodLabel(String label) => label.contains('일정') || label.contains('청약');

/// 신청 기간 창에서 서류·발표·전시관 예약 일정은 잘라 낸다. 서류접수 라벨 자체는 그대로 둔다.
String _clipBeforeDocumentSchedule(String segment, String label) {
  if (label == '서류접수' || label.contains('서류접수')) return segment;
  final stop = RegExp(r'서류제출대상자|서류제출|서류\s*제출|서류접수|당첨자?\s*발표|합격자발표|예약신청기간|주택전시관|관람기간').firstMatch(segment);
  return stop == null ? segment : segment.substring(0, stop.start);
}

/// 운영시간 `09:00~17:30` 의 물결표는 날짜 기간 구분자가 아니다.
int _findDateRangeSep(String rest) {
  final window = rest.substring(0, rest.length.clamp(0, 40));
  final pattern = RegExp(r'[~∼～]');
  for (final match in pattern.allMatches(window)) {
    final sep = match.start;
    final from = (sep - 8).clamp(0, rest.length);
    final to = (sep + 10).clamp(0, rest.length);
    final around = rest.substring(from, to);
    if (RegExp(r'\d{1,2}:\d{2}\s*[~∼～]\s*\d{1,2}:\d{2}').hasMatch(around)) continue;
    return sep;
  }
  return -1;
}

/// 본문에 신청 접수 라벨이 따로 있으면 true. 서류접수기간 안의 접수기간은 제외한다.
bool _hasPrimaryApplicationPeriodLabel(String body) {
  return _periodLabels
      .where((label) => label != '서류접수' && !_isSchedulePeriodLabel(label))
      .any((label) => _findPeriodLabel(body, label, 0) >= 0);
}

/// 본문에서 접수 기간을 추출한다. 단지·회차가 여러 개면 가장 이른 시작과 가장 늦은 마감을 쓴다.
({String? start, String? end}) extractApplicationPeriod(String text) {
  final body = _joinSpacedLabels(compactText(decodeHtml(text)));
  final application = _collectLabeledPeriods(body, [
    for (final label in _periodLabels)
      if (label != '서류접수' && !_isSchedulePeriodLabel(label)) label,
  ]);
  if (application.isNotEmpty) return unionApplicationPeriods(application);
  final skipDocumentFallback = _hasPrimaryApplicationPeriodLabel(body);
  for (final label in _periodLabels) {
    if (skipDocumentFallback && label == '서류접수') continue;
    var from = 0;
    while (true) {
      final idx = _findPeriodLabel(body, label, from);
      if (idx < 0) break;
      from = idx + label.length;
      final afterLabel = body.substring(from, (from + 8).clamp(0, body.length)).trimLeft();
      if (afterLabel.contains('결과')) continue;
      if (RegExp(r'^(이|가)\s*(끝난|종료)').hasMatch(afterLabel)) continue;
      if (RegExp(r'^변경').hasMatch(afterLabel)) continue;
      final parsed = _periodAfterLabel(body, idx, label);
      if (parsed.start != null) return parsed;
    }
  }
  return (start: null, end: null);
}

/// LH 날짜가 없음을 뜻하는 9999 이면 true.
bool isLhSentinelDate(String? date) => date != null && date.compareTo('2099-01-01') >= 0;

String? _parseLhDate(String? value) {
  final date = parseIsoDate(value);
  return isLhSentinelDate(date) ? null : date;
}

final _lhScheduleRange = RegExp(
  r'(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})(?:\s+\d{1,2}:\d{2})?\s*[~∼～]\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})',
);

/// 마이홈 상세에서 접수 기간을 읽는다. 공고일~당첨발표 일정은 실제 접수가 아니면 버린다.
({String? start, String? end}) parseMyhomeApplicationPeriod(String html) {
  final text = htmlToPlain(html);
  final labeled = extractApplicationPeriod(text);
  if (labeled.start != null && !_isMyhomePlaceholderPeriod(text, labeled)) return labeled;
  final guidance = _myhomeGuidanceApplicationPeriod(text);
  if (guidance.start != null) return guidance;
  final normalized = text
      .replaceAll('일반공급 일정', '접수일정')
      .replaceAll('특별공급 일정', '접수일정')
      .replaceAll('우선공급 일정', '접수일정');
  final scheduled = extractApplicationPeriod(normalized);
  if (scheduled.start != null && !_isMyhomePlaceholderPeriod(text, scheduled)) return scheduled;
  return (start: null, end: null);
}

/// 일정 안내의 `신청 :` 기간. 주택열람 기간은 쓰지 않는다.
({String? start, String? end}) _myhomeGuidanceApplicationPeriod(String text) {
  final idx = text.indexOf('일정관련 안내사항');
  if (idx < 0) return (start: null, end: null);
  var slice = text.substring(idx);
  final stop = slice.indexOf('제목 내용');
  if (stop > 0) slice = slice.substring(0, stop);
  return extractApplicationPeriod(slice.replaceAll(RegExp(r'신청\s*[:：]'), '신청기간 :'));
}

/// 마이홈 공급 일정이 모집공고일부터 당첨자 발표일까지이면 실제 접수 창이 아니다.
bool _isMyhomePlaceholderPeriod(String text, ({String? start, String? end}) period) {
  if (period.start == null || period.end == null) return false;
  if (text.contains('수시')) return false;
  final announce = extractAnnouncementDate(text);
  final winner = extractWinnerAnnouncementDate(text);
  return announce != null && period.start == announce && winner != null && period.end == winner;
}

/// LH 공급일정 표의 신청일시에서 가장 이른 시작과 가장 늦은 마감을 읽는다.
({String? start, String? end}) parseLhSupplySchedule(String html) {
  final text = htmlToPlain(html);
  final idx = text.indexOf('신청일시');
  if (idx < 0) return (start: null, end: null);
  final slice = text.substring(idx, (idx + 1600).clamp(0, text.length));
  final stop = RegExp(r'당첨자\s*발표|서류제출|계약체결|접수처').firstMatch(slice);
  final window = stop == null ? slice : slice.substring(0, stop.start);
  final starts = <String>[];
  final ends = <String>[];
  for (final match in _lhScheduleRange.allMatches(window)) {
    final start = _parseLhDate(match.group(1));
    final end = _parseLhDate(match.group(2));
    if (start != null) starts.add(start);
    if (end != null) ends.add(end);
  }
  starts.sort();
  ends.sort();
  return (start: starts.isEmpty ? null : starts.first, end: ends.isEmpty ? null : ends.last);
}

/// LH 청약플러스 상세 HTML 에서 공식 접수 기간을 읽는다. 스크립트 값·본문 라벨·공급일정 신청일시·상세 마감일을 합친다.
({String? start, String? end}) parseLhApplicationPeriod(String html) {
  final script = (
    start: _parseLhDate(RegExp(r"var sbscAcpStDt\s*=\s*'([^']*)'").firstMatch(html)?.group(1)),
    end: _parseLhDate(RegExp(r"var sbscAcpClsgDt\s*=\s*'([^']*)'").firstMatch(html)?.group(1)),
  );
  final labeled = extractApplicationPeriod(htmlToPlain(html));
  final schedule = parseLhSupplySchedule(html);
  final deadline = _parseLhDate(RegExp(r'마감일\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})').firstMatch(htmlToPlain(html))?.group(1));
  return unionApplicationPeriods([
    script,
    (
      start: isLhSentinelDate(labeled.start) ? null : labeled.start,
      end: isLhSentinelDate(labeled.end) ? null : labeled.end,
    ),
    schedule,
    (start: null, end: deadline),
  ]);
}

({String? start, String? end}) _periodAfterLabel(String body, int idx, String label) {
  final schedule = label.contains('일정') || label.contains('청약신청') || label.contains('청약');
  final window = schedule ? 420 : 220;
  final endAt = (idx + label.length + window).clamp(0, body.length);
  final segment = _clipBeforeDocumentSchedule(body.substring(idx + label.length, endAt), label);
  final m1 = _firstPeriodDate(segment);
  final maxStart = (schedule || label == '모집일정' || label == '서류접수') ? 180 : 40;
  if (m1 == null || m1.start > maxStart) return (start: null, end: null);
  final start = m1.iso;
  if (start == null) return (start: null, end: null);

  final rest = segment.substring(m1.end);
  final sep = _findDateRangeSep(rest);
  String? end = start;
  if (sep >= 0) {
    end = null;
    final afterSep = rest.substring(sep + 1, (sep + 81).clamp(0, rest.length));
    final full = _fullDate.firstMatch(afterSep);
    if (full != null && full.start < 20 && !_dateIsSince(afterSep, full.end)) {
      end = _fixEndYear(start, parseIsoDate(full.group(0)), afterSep.substring(full.end));
    } else {
      final short = _shortYearDate.firstMatch(afterSep);
      if (short != null && short.start < 20 && !_dateIsSince(afterSep, short.end)) {
        end = parseIsoDate('20${short.group(1)}-${short.group(2)}-${short.group(3)}');
      } else {
        final parts = start.split('-').map(int.parse).toList();
        final sy = parts[0];
        final sm = parts[1];
        final partial = _partialDate.firstMatch(afterSep);
        if (partial != null && partial.start < 12) {
          final month = int.parse(partial.group(1)!);
          final day = int.parse(partial.group(2)!);
          final year = month < sm ? sy + 1 : sy;
          end = parseIsoDate('$year-$month-$day');
        } else {
          final dayOnly = _dayOnly.firstMatch(afterSep);
          if (dayOnly != null && dayOnly.start < 8) {
            end = parseIsoDate('$sy-$sm-${dayOnly.group(1)}');
          }
        }
      }
    }
  }
  final ordered = orderDateRange(start, end);
  final withSchedule = !schedule || ordered.end == null ? ordered : _extendScheduleEnd(body, idx, ordered);
  if (label != '신청접수' || withSchedule.start == null) return withSchedule;
  return _expandLabeledDates(body, idx, withSchedule);
}

/// 마감 연도를 잘못 적어 시작보다 앞서면, 적힌 요일이 맞는 해로 고친다.
String? _fixEndYear(String start, String? end, String after) {
  if (end == null || end.compareTo(start) >= 0) return end;
  final mark = RegExp(r'^\s*[.일]?\s*\(\s*([월화수목금토일])').firstMatch(after)?.group(1);
  if (mark == null) return end;
  final weekday = '월화수목금토일'.indexOf(mark) + 1;
  if (DateTime.parse(end).weekday == weekday) return end;
  final year = int.parse(start.substring(0, 4));
  for (final y in [year, year + 1]) {
    final fixed = parseIsoDate('$y${end.substring(4)}');
    if (fixed != null && fixed.compareTo(start) >= 0 && DateTime.parse(fixed).weekday == weekday) return fixed;
  }
  return end;
}

({String? start, String? end}) _extendScheduleEnd(String body, int idx, ({String? start, String? end}) period) {
  final stop = RegExp(r'서류심사|자격심사|당첨자|합격자발표|대상자발표|입주자\s*발표|입주가능일|주택개방|서류접수\s*결과').firstMatch(body.substring(idx));
  final endAt = stop == null ? (idx + 420).clamp(0, body.length) : (idx + stop.start).clamp(0, body.length);
  final window = body.substring(idx, endAt);
  if (period.end == null) return period;
  var latest = period.end;
  for (final match in _fullDate.allMatches(window)) {
    if (_dateIsSince(window, match.end)) continue;
    final date = parseIsoDate(match.group(0));
    if (date == null) continue;
    if (latest == null || date.compareTo(latest) > 0) latest = date;
  }
  return orderDateRange(period.start, latest);
}

class _PeriodDate {
  const _PeriodDate({required this.start, required this.end, required this.iso});
  final int start; // start
  final int end; // end
  final String? iso; // iso
}

_PeriodDate? _firstPeriodDate(String segment) {
  final full = _fullDate.firstMatch(segment);
  final short = _shortYearDate.firstMatch(segment);
  final useShort = full == null || (short != null && short.start < full.start);
  final match = useShort ? short : full;
  if (match == null) return null;
  if (_dateIsSince(segment, match.end)) {
    final rest = segment.substring(match.end);
    final next = _firstPeriodDate(rest);
    if (next == null) return null;
    return _PeriodDate(start: match.end + next.start, end: match.end + next.end, iso: next.iso);
  }
  final iso = useShort
      ? parseIsoDate('20${match.group(1)}-${match.group(2)}-${match.group(3)}')
      : parseIsoDate(match.group(0));
  return _PeriodDate(start: match.start, end: match.end, iso: iso);
}

bool _dateIsSince(String text, int end) {
  var rest = text.substring(end).trimLeft();
  if (rest.startsWith('일')) rest = rest.substring(1).trimLeft();
  return rest.startsWith('이후');
}

/// 본문에서 공고일을 추출한다.
String? extractAnnouncementDate(String text) {
  final match = RegExp(
    r'(?:모집\s*공고일|공고일)\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})',
  ).firstMatch(compactText(text));
  return match == null ? null : parseIsoDate(match.group(1));
}

final _winnerLabel = RegExp(r'당첨자\s*발표(?:일(?:자)?)?');
final _winnerDate = RegExp(r'(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})');

/// 본문에서 당첨자 발표일을 추출한다. 날짜가 없거나 9999 이면 null.
String? extractWinnerAnnouncementDate(String text) {
  final body = compactText(text);
  for (final match in _winnerLabel.allMatches(body)) {
    final window = body.substring(match.end, (match.end + 48).clamp(0, body.length));
    final dateMatch = _winnerDate.firstMatch(window);
    if (dateMatch == null || dateMatch.start > 16) continue;
    final iso = parseIsoDate(dateMatch.group(1));
    if (iso == null || iso.compareTo('2099-01-01') >= 0) continue;
    return iso;
  }
  return null;
}

/// 공급 세대수를 추출한다.
int? extractHouseholds(String text) {
  final body = compactText(text);
  final patterns = [
    RegExp(r'공급\s*호수\s*[:：]?\s*(?:총\s*)?(?:재공급\s*)?(?:\d[\d,]*\s*개소\s*)?(\d[\d,]*)\s*(?:세대|호)'),
    RegExp(r'(?:공급|총)\s*(?:세대수|규모|물량)\s*[:：]?\s*(\d[\d,]*)\s*(?:세대|호)'),
    RegExp(r'모집\s*호수\s*[:：]?\s*(?:총\s*)?(\d[\d,]*)\s*(?:세대|호)?'),
    RegExp(r'모집\s*호수.{0,220}?(\d{1,4})\s*호\s*[※*]'),
    RegExp(r'(\d[\d,]*)\s*세대\s*(?:모집|공급)'),
    RegExp(r'(\d[\d,]*)\s*호\s*모집'),
    RegExp(r'총\s*(\d[\d,]*)\s*세대'),
  ];
  for (final pattern in patterns) {
    final match = pattern.firstMatch(body);
    if (match == null) continue;
    final n = int.tryParse(match.group(1)!.replaceAll(',', ''));
    if (n != null && n > 0) return n;
  }
  return null;
}

/// 본문에서 최소 보증금(원)을 읽는다. 만 원 단위면 원으로 바꾼다.
int? extractMinDepositWon(String text) =>
    _minWon(text, RegExp(r'(?:임대)?보증금\s*[:：]?\s*([\d,]+)\s*(천\s*만\s*원|백\s*만\s*원|만\s*원|천\s*원|원)'), floor: 1000000);

/// 본문에서 최소 월임대료(원)를 읽는다.
int? extractMinMonthlyRentWon(String text) =>
    _minWon(text, RegExp(r'(?:월\s*)?(?:임대료|월세)\s*[:：]?\s*([\d,]+)\s*(만\s*원|천\s*원|원)'), floor: 20000);

/// 본문에서 전용면적 최소·최대(㎡)를 읽는다.
({double? min, double? max}) extractAreaRange(String text) {
  final values = <double>[];
  final body = compactText(text);
  for (final match in RegExp(r'(\d+(?:\.\d+)?)\s*(?:㎡|m²|m2|제곱미터)').allMatches(body)) {
    final n = double.tryParse(match.group(1)!);
    if (n == null || n < 10 || n >= 180) continue;
    final before = body.substring((match.start - 8).clamp(0, body.length), match.start);
    if (before.contains('계약')) continue;
    final after = body.substring(match.end).trimLeft();
    if (after.startsWith('이하') || after.startsWith('초과') || after.startsWith('미만')) continue;
    values.add(n);
  }
  if (values.isEmpty) return (min: null, max: null);
  values.sort();
  return (min: values.first, max: values.last);
}

final _notPriceBefore = RegExp(r'전환|증액|감액|상향|하향|추가|인상|인하|차액|지원|최대|한도|예시');
final _notPriceAfter = RegExp(r'^\s*(?:단위|당|씩|을\s*(?:전환|증액|감액)|를\s*(?:전환|증액|감액)|증액|감액|인상|인하|지원|한도|이하|이상|초과|미만)');

int? _minWon(String text, RegExp pattern, {required int floor}) {
  int? min;
  final body = compactText(text);
  for (final match in pattern.allMatches(body)) {
    final raw = int.tryParse(match.group(1)!.replaceAll(',', ''));
    if (raw == null || raw <= 0) continue;
    // 상호전환 단위·지원 한도 같은 금액은 임대 조건이 아니다.
    if (_notPriceBefore.hasMatch(body.substring((match.start - 12).clamp(0, body.length), match.start))) continue;
    if (_notPriceAfter.hasMatch(body.substring(match.end, (match.end + 10).clamp(0, body.length)))) continue;
    final unit = match.group(2)!.replaceAll(' ', '');
    final won = raw * (const {'천만원': 10000000, '백만원': 1000000, '만원': 10000, '천원': 1000}[unit] ?? 1);
    if (won < floor) continue;
    if (min == null || won < min) min = won;
  }
  return min;
}

final _boardFooter = RegExp(
  r'\s*(?:\d{4}\.\d{1,2}\.\d{1,2}\.\s*경기주택도시공사|경기주택도시공사\s*매입임대공급시설부|목록으로\s*개인정보처리방침|개인정보처리방침)',
);
final _eligibilityAfterFooter = RegExp(r'(?:신청\s*자격|입주자?\s*자격|입주\s*대상|신청\s*대상)');

/// GH 상세 하단에 붙는 기관 푸터·사이트 메뉴를 걷는다. 푸터 뒤에 첨부 본문이 있으면 자격 문구부터 남긴다.
String stripBoardChrome(String text) {
  final body = compactText(text);
  final footer = _boardFooter.firstMatch(body);
  if (footer == null) return body;
  final before = body.substring(0, footer.start).trim();
  final after = body.substring(footer.start);
  final resume = _eligibilityAfterFooter.firstMatch(after);
  if (resume == null) return before;
  return compactText('$before ${after.substring(resume.start)}');
}

final _eligibilityLabel = RegExp(r'(?:신청\s*자격|입주자?\s*자격(?:\s*요건)?|입주\s*대상(?:자)?\s*자격(?:\s*요건)?|신청\s*대상)');

/// 신청자격 등 공고 발췌.
String? extractEligibilityExcerpt(String text, {int maxLength = 300}) {
  final body = stripBoardChrome(text);
  for (final match in _eligibilityLabel.allMatches(body)) {
    final label = match.group(0)!;
    final after = body.substring(match.end);
    if (label.replaceAll(RegExp(r'\s+'), '') == '입주자격' && after.isNotEmpty && RegExp(r'^[가-힣]').hasMatch(after)) continue;
    if (RegExp(r'^\s*(?:유지|충족\s*시|상실)').hasMatch(after)) continue;
    final rest = after.replaceFirst(RegExp(r'^\s*[:：]?\s*'), '');
    if (rest.length < 10) continue;
    final captured = body.substring(match.start);
    final excerpt = captured.substring(0, captured.length.clamp(0, maxLength));
    return excerpt.length < captured.length ? '$excerpt…' : excerpt;
  }
  return null;
}

final _excludeTitle = RegExp(
  r'(당첨자|당첨선|당첨결과|추첨결과|선정결과|합격자|결과\s*(?:발표|안내)?|발표|경쟁률|계약\s*체결|계약안내|서류\s*(?:제출|심사)|심사대상|재계약|입주\s*(?:안내|예정)|동호수|접수\s*마감\s*안내|설명회|점검|견학|개최|질의|공급\s*일정\s*변경|일정\s*변경|분양\s*가격|가격\s*공개|출시|중지)',
);
final _excludeAlways = RegExp(r'(현상설계|입찰|공사\s*계약|(?:단지|아파트|주택)\s*내\s*(?:상가|점포|근린생활|주차장))');
final _nonHousingWord = RegExp(r'상가|토지(?!임대부)|점포|근린생활|주차장|공장|용지|산업시설|지식산업|창고');
final _housingNoun = RegExp(r'주택(?!\s*(?:용지|건설))|아파트|오피스텔|기숙사|하우스|빌라|원룸');

/// 무엇을 모집·거래하는지 가르는 말. "임대주택"처럼 주택을 꾸미면 해당하지 않는다.
final _dealWord = RegExp(r'(?:입점|입주|임차|분양|공급|매각|임대(?!부)|모집)(?!\s*(?:주택|아파트|오피스텔))');
final _includeTitle = RegExp(r'(모집|공급|분양|청약|신청\s*접수|매각|예비\s*입주자|입주자격\s*완화|자격\s*완화)');

/// 모집 대상이 상가·토지 같은 비주택이면 true.
/// 비주택 단어 뒤에 주택이 먼저 나오면("토지지원 사회주택") 꾸미는 말로 보고, 거래하는 말이 먼저면("토지 매각") 대상으로 본다.
bool _targetsNonHousing(String title) {
  if (_excludeAlways.hasMatch(title)) return true;
  return _nonHousingWord.allMatches(title).any((match) {
    final rest = title.substring(match.end);
    final housing = _housingNoun.firstMatch(rest);
    if (housing == null) return true;
    if (RegExp(r'[(（\[]').hasMatch(rest.substring(0, housing.start))) return true;
    final deal = _dealWord.firstMatch(rest);
    return deal != null && deal.start < housing.start;
  });
}

/// 게시판 글 중 입주자 모집·분양·청약·예비입주자·자격완화 공고만 남긴다.
bool isRecruitmentTitle(String title) {
  final t = compactText(title);
  if (_targetsNonHousing(t)) return false;
  if (_excludeTitle.hasMatch(t)) return false;
  if (t.contains('안내') && !t.contains('공고')) return false;
  return _includeTitle.hasMatch(t);
}

/// 서울 시군구
const seoulGu = [
  '강남구',
  '강동구',
  '강북구',
  '강서구',
  '관악구',
  '광진구',
  '구로구',
  '금천구',
  '노원구',
  '도봉구',
  '동대문구',
  '동작구',
  '마포구',
  '서대문구',
  '서초구',
  '성동구',
  '성북구',
  '송파구',
  '양천구',
  '영등포구',
  '용산구',
  '은평구',
  '종로구',
  '중구',
  '중랑구',
];

/// 인천 시군구
const incheonSigungu = ['중구', '동구', '미추홀구', '연수구', '남동구', '부평구', '계양구', '서구', '강화군', '옹진군'];

/// 제목에서 시군구 이름을 찾는다. 긴 이름 우선.
String? guessSigungu(String title, List<String> candidates) {
  final sorted = [...candidates]..sort((a, b) => b.length.compareTo(a.length));
  for (final candidate in sorted) {
    if (title.contains(candidate)) return candidate;
  }
  return null;
}

const _seoulAliases = [
  ('신내', '중랑구'),
  ('마곡', '강서구'),
  ('상계', '노원구'),
  ('가양', '강서구'),
  ('등촌', '강서구'),
  ('수서', '강남구'),
  ('세곡', '강남구'),
  ('천왕', '구로구'),
  ('항동', '구로구'),
  ('창동', '도봉구'),
  ('쌍문', '도봉구'),
];

/// 서울 공고 제목에서 구 이름 또는 대표 단지명을 찾는다.
String? guessSeoulSigungu(String title) {
  final named = guessSigungu(title, seoulGu);
  if (named != null) return named;
  final sorted = [..._seoulAliases]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  for (final alias in sorted) {
    if (title.contains(alias.$1)) return alias.$2;
  }
  return null;
}

String _normalize(String? text) => (text ?? '').replaceAll(RegExp(r'\s+'), '');

/// 공급유형 텍스트를 코드로 바꾼다.
String parseSupplyType(String? text) {
  final t = _normalize(text);
  if (t.isEmpty) return 'other';
  if (t.contains('행복주택')) return 'happy_housing';
  if (t.contains('신혼희망타운')) return 'newlywed_hope_town';
  if (t.contains('매입') && t.contains('청년') && !RegExp(r'신혼|고령|다자녀|일반').hasMatch(t)) return 'youth_purchase_rental';
  if (t.contains('통합공공임대')) return 'integrated_public_rental';
  if (t.contains('장기전세')) return 'long_term_jeonse';
  if (t.contains('매입임대') || t.contains('다가구매입')) return 'purchase_rental';
  if (t.contains('전세임대')) return 'jeonse_rental';
  if (t.contains('국민임대')) return 'national_rental';
  if (t.contains('영구임대')) return 'permanent_rental';
  if (t.contains('공공임대') || RegExp(r'(10|50)년임대').hasMatch(t) || RegExp(r'공임\d+년').hasMatch(t)) {
    return 'public_rental';
  }
  if (t.contains('공공지원')) return 'public_support_rental';
  if (t.contains('민간임대') || t.contains('민간사전')) return 'private_rental';
  if (t.contains('공공분양') || t.contains('분양전환')) return 'public_sale';
  if (t.contains('분양')) return 'private_sale';
  return 'other';
}

/// 주택유형 텍스트를 코드로 바꾼다.
String parseHousingType(String? text) {
  final t = _normalize(text);
  if (t.isEmpty) return 'other';
  if (t.contains('오피스텔')) return 'officetel';
  if (t.contains('아파트')) return 'apartment';
  if (t.contains('도시형') || t.contains('원룸') || t.contains('생활숙박') || t.contains('생활주택')) {
    return 'urban_living';
  }
  if (t.contains('다세대') || t.contains('다가구') || t.contains('연립') || t.contains('빌라') || t.contains('매입')) {
    return 'multi_family';
  }
  return 'other';
}

/// 공급유형 한글 라벨
String supplyTypeLabel(String supply) => switch (supply) {
  'happy_housing' => '행복주택',
  'youth_purchase_rental' => '청년매입임대',
  'national_rental' => '국민임대',
  'permanent_rental' => '영구임대',
  'jeonse_rental' => '전세임대',
  'integrated_public_rental' => '통합공공임대',
  'long_term_jeonse' => '장기전세',
  'purchase_rental' => '매입임대',
  'public_rental' => '공공임대(10·50년)',
  'public_support_rental' => '공공지원민간임대',
  'private_rental' => '민간임대',
  'public_sale' => '공공분양',
  'private_sale' => '민간분양',
  'newlywed_hope_town' => '신혼희망타운',
  _ => '기타',
};

/// 주택유형 한글 라벨
String housingTypeLabel(String housing) => switch (housing) {
  'apartment' => '아파트',
  'officetel' => '오피스텔',
  'multi_family' => '다세대·연립',
  'urban_living' => '도시형·원룸',
  _ => '기타',
};
