/// 날짜는 모두 `YYYY-MM-DD` 문자열(한국 기준 달력일)로 다룬다.
String? parseIsoDate(Object? value) {
  if (value == null) return null;
  final s = value.toString().trim();
  if (s.isEmpty) return null;

  var match = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:\D|$)').firstMatch(s);
  match ??= RegExp(r'(\d{4})\s*[.\-/년]\s*(\d{1,2})\s*[.\-/월]\s*(\d{1,2})').firstMatch(s);
  if (match == null) return null;

  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// 시작이 끝보다 뒤면 날짜를 바꾼다.
({String? start, String? end}) orderDateRange(String? start, String? end) {
  if (start != null && end != null && start.compareTo(end) > 0) {
    return (start: end, end: start);
  }
  return (start: start, end: end);
}

/// [date] 에서 [days] 만큼 옮긴 ISO 날짜.
String shiftIsoDate(String date, int days) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return date;
  final next = parsed.add(Duration(days: days));
  return '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-${next.day.toString().padLeft(2, '0')}';
}
