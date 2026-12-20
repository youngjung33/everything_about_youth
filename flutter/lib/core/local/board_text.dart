import 'iso_date.dart';

final _fullDate = RegExp(r'(\d{4})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})');
final _shortYearDate = RegExp(r'(?<!\d)(\d{2})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})');
final _partialDate = RegExp(r'(\d{1,2})\s*[.월/]\s*(\d{1,2})');
final _dayOnly = RegExp(r'(\d{1,2})\s*일');

const _periodLabels = ['접수기간', '신청기간', '접수 기간', '신청 기간', '청약접수', '접수일정', '접수 일정', '모집기간', '모집일정', '서류접수', '접수일'];

/// HTML 엔티티를 글자로 되돌린다.
String decodeHtml(String text) => text
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&nbsp;', ' ');

/// 연속 공백을 한 칸으로 줄인다.
String compactText(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

/// HTML 태그를 걷어 본문 텍스트로 만든다.
String htmlToPlain(String html) => compactText(
  decodeHtml(
    html.replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ').replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ').replaceAll(RegExp(r'<[^>]+>'), ' '),
  ),
);

/// 본문에서 접수 기간을 추출한다.
({String? start, String? end}) extractApplicationPeriod(String text) {
  final body = compactText(text);
  for (final label in _periodLabels) {
    final idx = body.indexOf(label);
    if (idx < 0) continue;
    final endAt = (idx + label.length + 220).clamp(0, body.length);
    final segment = body.substring(idx + label.length, endAt);
    final fullMatch = _fullDate.firstMatch(segment);
    final shortMatch = fullMatch == null ? _shortYearDate.firstMatch(segment) : null;
    final m1 = fullMatch ?? shortMatch;
    final maxStart = (label == '모집일정' || label == '서류접수') ? 180 : 40;
    if (m1 == null || m1.start > maxStart) continue;
    final start = fullMatch != null
        ? parseIsoDate(m1.group(0))
        : parseIsoDate('20${m1.group(1)}-${m1.group(2)}-${m1.group(3)}');
    if (start == null) continue;

    final rest = segment.substring(m1.end);
    final sep = rest.substring(0, rest.length.clamp(0, 40)).indexOf(RegExp(r'[~∼～]'));
    if (sep < 0) return (start: start, end: start);

    final afterSep = rest.substring(sep + 1, (sep + 81).clamp(0, rest.length));
    final full = _fullDate.firstMatch(afterSep);
    if (full != null && full.start < 20) {
      return orderDateRange(start, parseIsoDate(full.group(0)) ?? start);
    }
    final short = _shortYearDate.firstMatch(afterSep);
    if (short != null && short.start < 20) {
      return orderDateRange(start, parseIsoDate('20${short.group(1)}-${short.group(2)}-${short.group(3)}') ?? start);
    }

    final parts = start.split('-').map(int.parse).toList();
    final sy = parts[0];
    final sm = parts[1];
    final partial = _partialDate.firstMatch(afterSep);
    if (partial != null && partial.start < 12) {
      final month = int.parse(partial.group(1)!);
      final day = int.parse(partial.group(2)!);
      final year = month < sm ? sy + 1 : sy;
      return orderDateRange(start, parseIsoDate('$year-$month-$day') ?? start);
    }
    final dayOnly = _dayOnly.firstMatch(afterSep);
    if (dayOnly != null && dayOnly.start < 8) {
      return orderDateRange(start, parseIsoDate('$sy-$sm-${dayOnly.group(1)}') ?? start);
    }
    return (start: start, end: start);
  }
  return (start: null, end: null);
}

/// 본문에서 공고일을 추출한다.
String? extractAnnouncementDate(String text) {
  final match = RegExp(
    r'(?:모집\s*공고일|공고일)\s*[:：]?\s*(\d{4}\s*[.\-/년]\s*\d{1,2}\s*[.\-/월]\s*\d{1,2})',
  ).firstMatch(compactText(text));
  return match == null ? null : parseIsoDate(match.group(1));
}

/// 공급 세대수를 추출한다.
int? extractHouseholds(String text) {
  final match = RegExp(r'공급\s*(?:호수|세대수?|규모|물량)\s*[:：]?\s*(\d[\d,]*)\s*(?:세대|호)').firstMatch(compactText(text));
  if (match == null) return null;
  final n = int.tryParse(match.group(1)!.replaceAll(',', ''));
  return n != null && n > 0 ? n : null;
}

/// 신청자격 등 공고 발췌.
String? extractEligibilityExcerpt(String text, {int maxLength = 300}) {
  final match = RegExp(r'(?:신청\s*자격|입주\s*자격|입주\s*대상(?:자)?\s*자격(?:\s*요건)?|신청\s*대상)\s*[:：]?\s*(.{10,})').firstMatch(compactText(text));
  if (match == null) return null;
  final excerpt = match.group(1)!.substring(0, match.group(1)!.length.clamp(0, maxLength));
  return excerpt.length < match.group(1)!.length ? '$excerpt…' : excerpt;
}

final _excludeTitle = RegExp(r'(당첨자|당첨결과|추첨결과|선정결과|합격자|결과\s*(?:발표|안내)?|발표|경쟁률|계약\s*체결|계약안내|서류\s*(?:제출|심사)|심사대상|재계약|입주\s*(?:안내|예정)|동호수|접수\s*마감\s*안내|설명회|점검|견학|개최|질의)');
final _excludeNonHousing = RegExp(r'(상가|토지|점포|근린생활|주차장|공장|용지|현상설계|입찰|공사\s*계약)');
final _includeTitle = RegExp(r'(모집|공급|분양|청약|신청\s*접수)');

/// 게시판 글 중 입주자 모집·분양·청약 공고만 남긴다.
bool isRecruitmentTitle(String title) {
  final t = compactText(title);
  if (_excludeNonHousing.hasMatch(t)) return false;
  if (_excludeTitle.hasMatch(t)) return false;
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

String _normalize(String? text) => (text ?? '').replaceAll(RegExp(r'\s+'), '');

/// 공급유형 텍스트를 코드로 바꾼다.
String parseSupplyType(String? text) {
  final t = _normalize(text);
  if (t.isEmpty) return 'other';
  if (t.contains('신혼희망타운')) return 'newlywed_hope_town';
  if (t.contains('행복주택')) return 'happy_housing';
  if (t.contains('청년') && t.contains('매입')) return 'youth_purchase_rental';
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
