import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/week_deadline.dart';
import '../domain/guide_schedule.dart';
import '../domain/living_guide.dart';
import 'living_routes.dart';
import 'providers.dart';

/// 이사·생활 이번 주 접수 시작·마감.
List<WeekDeadline> livingWeekDeadlines({
  required String today,
  required Iterable<GuideSummary> items,
  required String section,
}) {
  return [
    for (final event in buildGuideSchedule(today: today, mode: ScheduleRangeMode.week, guides: items))
      WeekDeadline(
        date: event.date,
        kindLabel: event.kindLabel,
        title: event.guide.title,
        route: LivingRoutes.guide(event.guide.id),
        section: section,
      ),
  ];
}

/// 이사·생활 일정 provider 를 홈 스냅샷으로 읽는다.
WeekDeadlineSnapshot watchLivingWeekDeadlines(WidgetRef ref, {required String section}) {
  final async = ref.watch(livingScheduleGuidesProvider);
  if (async.isLoading) return const WeekDeadlineSnapshot(active: true, loading: true);
  if (async.hasError) return const WeekDeadlineSnapshot(active: true, failed: true);
  final data = async.requireValue;
  final undated = guidesWithoutDeadline(today: data.today, guides: data.items).length;
  return WeekDeadlineSnapshot(
    active: true,
    items: livingWeekDeadlines(today: data.today, items: data.items, section: section),
    standingCount: undated,
    standingRoute: undated > 0 ? LivingRoutes.schedule : null,
    standingLabel: undatedHomeLabel(section: section, count: undated),
  );
}
