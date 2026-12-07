import 'package:meta/meta.dart';

import 'living_guide.dart';

/// 접수 시작·마감 이벤트 구분
enum ScheduleEventKind { applicationStart, applicationEnd }

/// 캘린더 한 칸에 표시할 마감·시작 이벤트.
@immutable
class GuideScheduleEvent {
  const GuideScheduleEvent({
    required this.date,
    required this.kind,
    required this.guide,
  });

  final String date;
  final ScheduleEventKind kind;
  final GuideSummary guide;

  String get kindLabel => switch (kind) {
    ScheduleEventKind.applicationStart => '접수 시작',
    ScheduleEventKind.applicationEnd => '접수 마감',
  };
}

/// 캘린더에 보여 줄 기간(주/월)
enum ScheduleRangeMode { week, month }

/// [today] 는 서버 `YYYY-MM-DD`. [mode] 안의 접수 시작·마감 이벤트를 날짜순으로 모은다.
List<GuideScheduleEvent> buildGuideSchedule({
  required String today,
  required ScheduleRangeMode mode,
  required Iterable<GuideSummary> guides,
}) {
  final anchor = _parseYmd(today);
  if (anchor == null) return const [];

  final (start, end) = switch (mode) {
    ScheduleRangeMode.week => (anchor, anchor.add(const Duration(days: 6))),
    ScheduleRangeMode.month => (_monthStart(anchor), _monthEnd(anchor)),
  };

  final events = <GuideScheduleEvent>[];
  for (final guide in guides) {
    final startDate = _parseYmd(guide.applicationStart);
    if (startDate != null && !_isBefore(startDate, start) && !_isAfter(startDate, end)) {
      events.add(
        GuideScheduleEvent(
          date: guide.applicationStart!,
          kind: ScheduleEventKind.applicationStart,
          guide: guide,
        ),
      );
    }
    final endDate = _parseYmd(guide.applicationEnd);
    if (endDate != null && !_isBefore(endDate, start) && !_isAfter(endDate, end)) {
      events.add(
        GuideScheduleEvent(
          date: guide.applicationEnd!,
          kind: ScheduleEventKind.applicationEnd,
          guide: guide,
        ),
      );
    }
  }

  events.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return a.kind.index.compareTo(b.kind.index);
  });
  return events;
}

/// 마감일을 받지 못한 안내. 상시 모집이라고 단정하지 않고, 없는 마감일은 만들지 않는다.
List<GuideSummary> guidesWithoutDeadline({
  required String today,
  required Iterable<GuideSummary> guides,
}) {
  if (_parseYmd(today) == null) return const [];
  final undated = <GuideSummary>[];
  for (final guide in guides) {
    final end = guide.applicationEnd;
    if (end != null && end.isNotEmpty) continue;
    final start = guide.applicationStart;
    if (start != null && start.isNotEmpty && start.compareTo(today) > 0) continue;
    undated.add(guide);
  }
  return undated;
}

DateTime? _parseYmd(String? value) {
  if (value == null || value.length < 10) return null;
  final y = int.tryParse(value.substring(0, 4));
  final m = int.tryParse(value.substring(5, 7));
  final d = int.tryParse(value.substring(8, 10));
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

DateTime _monthStart(DateTime day) => DateTime(day.year, day.month);
DateTime _monthEnd(DateTime day) => DateTime(day.year, day.month + 1, 0);

bool _isBefore(DateTime a, DateTime b) => a.isBefore(b);
bool _isAfter(DateTime a, DateTime b) => a.isAfter(b);
