import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/week_deadline.dart';
import '../domain/job_posting.dart';
import '../domain/posting_schedule.dart';
import 'jobs_routes.dart';
import 'providers.dart';

/// 일자리 이번 주 접수 시작·마감.
List<WeekDeadline> jobsWeekDeadlines({
  required String today,
  required Iterable<PostingSummary> items,
  required String section,
}) {
  return [
    for (final event in buildPostingSchedule(today: today, mode: ScheduleRangeMode.week, notices: items))
      WeekDeadline(
        date: event.date,
        kindLabel: event.kindLabel,
        title: event.notice.title,
        route: JobsRoutes.posting(event.notice.id),
        section: section,
      ),
  ];
}

/// 일자리 일정 provider 를 홈 스냅샷으로 읽는다.
WeekDeadlineSnapshot watchJobsWeekDeadlines(WidgetRef ref, {required String section}) {
  final async = ref.watch(jobsSchedulePostingsProvider);
  if (async.isLoading) return const WeekDeadlineSnapshot(active: true, loading: true);
  if (async.hasError) return const WeekDeadlineSnapshot(active: true, failed: true);
  final data = async.requireValue;
  final undated = postingsWithoutDeadline(today: data.today, notices: data.items).length;
  return WeekDeadlineSnapshot(
    active: true,
    items: jobsWeekDeadlines(today: data.today, items: data.items, section: section),
    standingCount: undated,
    standingRoute: undated > 0 ? JobsRoutes.schedule : null,
    standingLabel: undatedHomeLabel(section: section, count: undated),
  );
}
