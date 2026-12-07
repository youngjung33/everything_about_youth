import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/week_deadline.dart';
import '../domain/notice.dart';
import '../domain/notice_schedule.dart';
import 'housing_routes.dart';
import 'providers.dart';

/// 임대주택 이번 주 접수 시작·마감.
List<WeekDeadline> housingWeekDeadlines({
  required String today,
  required Iterable<NoticeSummary> items,
  required String section,
}) {
  return [
    for (final event in buildNoticeSchedule(today: today, mode: ScheduleRangeMode.week, notices: items))
      WeekDeadline(
        date: event.date,
        kindLabel: event.kindLabel,
        title: event.notice.title,
        route: HousingRoutes.notice(event.notice.id),
        section: section,
      ),
  ];
}

/// 임대주택 일정 provider 를 홈 스냅샷으로 읽는다.
WeekDeadlineSnapshot watchHousingWeekDeadlines(WidgetRef ref, {required String section}) {
  final async = ref.watch(housingScheduleNoticesProvider);
  if (async.isLoading) return const WeekDeadlineSnapshot(active: true, loading: true);
  if (async.hasError) return const WeekDeadlineSnapshot(active: true, failed: true);
  final data = async.requireValue;
  final undated = noticesWithoutDeadline(today: data.today, notices: data.items).length;
  return WeekDeadlineSnapshot(
    active: true,
    items: housingWeekDeadlines(today: data.today, items: data.items, section: section),
    standingCount: undated,
    standingRoute: undated > 0 ? HousingRoutes.schedule : null,
    standingLabel: undatedHomeLabel(section: section, count: undated),
  );
}
