import 'package:meta/meta.dart';

/// 홈에 모을 이번 주 접수 시작·마감 한 줄.
@immutable
class WeekDeadline {
  const WeekDeadline({
    required this.date,
    required this.kindLabel,
    required this.title,
    required this.route,
    required this.section,
  });

  final String date; // YYYY-MM-DD
  final String kindLabel; // 접수 시작·마감
  final String title; // 항목 제목
  final String route; // 상세 경로
  final String section; // 서비스 이름
}

/// 한 서비스가 홈에 넘기는 이번 주 마감.
@immutable
class WeekDeadlineSnapshot {
  const WeekDeadlineSnapshot({
    this.items = const [],
    this.loading = false,
    this.failed = false,
    this.active = false,
    this.standingCount = 0,
    this.standingRoute,
    this.standingLabel = '',
  });

  final List<WeekDeadline> items; // 이번 주 일정
  final bool loading; // 아직 불러오는 중
  final bool failed; // 이 서비스 일정을 읽지 못함
  final bool active; // 일정 화면이 있는 서비스
  final int standingCount; // 마감일이 없거나 상시인 건수
  final String? standingRoute; // 그 목록으로 가는 일정 경로
  final String standingLabel; // 홈에 그대로 보여줄 문장. 0건이면 빈 문자열
}

/// 홈의 마감일 없음 한 줄. 건수가 없거나 서비스 이름이 비면 빈 문자열.
String undatedHomeLabel({required String section, required int count}) {
  final name = section.trim();
  if (count <= 0 || name.isEmpty) return '';
  return '$name · 마감일 없음 $count건';
}

/// 홈의 상시 신청 한 줄. 마감이 없다고 밝힌 제도만 쓴다.
String standingHomeLabel({required String section, required int count}) {
  final name = section.trim();
  if (count <= 0 || name.isEmpty) return '';
  return '$name · 상시 신청 $count건';
}

/// 날짜가 없거나 제목이 비어 있는 줄은 버리고, 날짜·서비스·제목 순으로 정렬한다.
List<WeekDeadline> mergeWeekDeadlines(Iterable<WeekDeadline> items) {
  final merged = [
    for (final item in items)
      if (item.date.length >= 10 && item.title.trim().isNotEmpty) item,
  ];
  merged.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    final bySection = a.section.compareTo(b.section);
    if (bySection != 0) return bySection;
    return a.title.compareTo(b.title);
  });
  return merged;
}
