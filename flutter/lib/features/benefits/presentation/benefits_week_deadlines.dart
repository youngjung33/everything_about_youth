import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/week_deadline.dart';
import '../domain/benefit_program.dart';
import '../domain/program_schedule.dart';
import 'benefits_routes.dart';
import 'providers.dart';

/// 청년 혜택 이번 주 접수 시작·마감.
List<WeekDeadline> benefitsWeekDeadlines({
  required String today,
  required Iterable<ProgramSummary> items,
  required String section,
}) {
  return [
    for (final event in buildProgramSchedule(today: today, mode: ScheduleRangeMode.week, notices: items))
      WeekDeadline(
        date: event.date,
        kindLabel: event.kindLabel,
        title: event.notice.title,
        route: BenefitsRoutes.program(event.notice.id),
        section: section,
      ),
  ];
}

/// 청년 혜택 일정 provider 를 홈 스냅샷으로 읽는다.
WeekDeadlineSnapshot watchBenefitsWeekDeadlines(WidgetRef ref, {required String section}) {
  final async = ref.watch(benefitsScheduleProgramsProvider);
  if (async.isLoading) return const WeekDeadlineSnapshot(active: true, loading: true);
  if (async.hasError) return const WeekDeadlineSnapshot(active: true, failed: true);
  final data = async.requireValue;
  final undated = programsWithoutDeadline(today: data.today, notices: data.items).length;
  return WeekDeadlineSnapshot(
    active: true,
    items: benefitsWeekDeadlines(today: data.today, items: data.items, section: section),
    standingCount: undated,
    standingRoute: undated > 0 ? BenefitsRoutes.schedule : null,
    standingLabel: undatedHomeLabel(section: section, count: undated),
  );
}
