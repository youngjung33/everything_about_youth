import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feature/week_deadline.dart';
import '../domain/finance_scheme.dart';
import '../domain/scheme_schedule.dart';
import 'finance_routes.dart';
import 'providers.dart';

/// 주거·자금 이번 주 접수 시작·마감. 상시 제도는 마감이 없어 여기 넣지 않는다.
List<WeekDeadline> financeWeekDeadlines({
  required String today,
  required Iterable<SchemeSummary> items,
  required String section,
}) {
  return [
    for (final event in buildSchemeSchedule(today: today, mode: ScheduleRangeMode.week, notices: items))
      WeekDeadline(
        date: event.date,
        kindLabel: event.kindLabel,
        title: event.notice.title,
        route: FinanceRoutes.scheme(event.notice.id),
        section: section,
      ),
  ];
}

/// 주거·자금 일정 provider 를 홈 스냅샷으로 읽는다.
WeekDeadlineSnapshot watchFinanceWeekDeadlines(WidgetRef ref, {required String section}) {
  final async = ref.watch(financeScheduleSchemesProvider);
  if (async.isLoading) return const WeekDeadlineSnapshot(active: true, loading: true);
  if (async.hasError) return const WeekDeadlineSnapshot(active: true, failed: true);
  final data = async.requireValue;
  final standing = standingSchemeCount(today: data.today, notices: data.items);
  return WeekDeadlineSnapshot(
    active: true,
    items: financeWeekDeadlines(today: data.today, items: data.items, section: section),
    standingCount: standing,
    standingRoute: standing > 0 ? FinanceRoutes.schedule : null,
    standingLabel: standingHomeLabel(section: section, count: standing),
  );
}
