import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design/service_accent.dart';
import '../../../../core/format/format.dart';
import '../../../../core/layout/app_scaffold.dart';
import '../../../../core/layout/app_top_bar.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/state_views.dart';
import '../providers.dart';
import '../../domain/scheme_schedule.dart';
import '../finance_routes.dart';
import '../widgets/scheme_card.dart';

/// SchemeSchedule 화면.
class SchemeSchedulePage extends ConsumerStatefulWidget {
  const SchemeSchedulePage({super.key});

  @override
  ConsumerState<SchemeSchedulePage> createState() => _SchemeSchedulePageState();
}

/// 위젯의 편집·로딩 등 내부 상태.
class _SchemeSchedulePageState extends ConsumerState<SchemeSchedulePage> {
  ScheduleRangeMode _mode = ScheduleRangeMode.week;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(financeScheduleSchemesProvider);
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      appBar: AppTopBar(title: const Text('접수 일정')),
      body: async.when(
        loading: () => const LoadingView(message: '일정을 불러오는 중…'),
        error: (e, _) => ErrorView(
          message: errorMessage(e),
          onRetry: () => ref.invalidate(financeScheduleSchemesProvider),
        ),
        data: (data) {
          final events = buildSchemeSchedule(today: data.today, mode: _mode, notices: data.items);
          final standing = standingSchemes(today: data.today, notices: data.items);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedButton<ScheduleRangeMode>(
                  segments: const [
                    ButtonSegment(value: ScheduleRangeMode.week, label: Text('이번 주')),
                    ButtonSegment(value: ScheduleRangeMode.month, label: Text('이번 달')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (next) => setState(() => _mode = next.first),
                ),
              ),
              if (events.isEmpty && standing.isEmpty)
                Expanded(
                  child: EmptyView(
                    message: ServiceAccent.finance.scheduleEmptyMessage,
                    hint: ServiceAccent.finance.scheduleEmptyHint,
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (var index = 0; index < events.length; index++) ...[
                        if (index == 0 || events[index - 1].date != events[index].date) ...[
                          if (index > 0) const SizedBox(height: 12),
                          Text(
                            formatDate(events[index].date),
                            style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 88,
                              child: Text(
                                events[index].kindLabel,
                                style: textTheme.labelLarge?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: AppFonts.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: SchemeCard(
                                scheme: events[index].notice,
                                onTap: () => context.push(FinanceRoutes.scheme(events[index].notice.id)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (standing.isNotEmpty) ...[
                        if (events.isNotEmpty) const SizedBox(height: 16),
                        Text('상시 신청', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
                        const SizedBox(height: 4),
                        Text(
                          '접수 마감일이 없는 제도입니다.',
                          style: textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        for (final scheme in standing) ...[
                          SchemeCard(
                            scheme: scheme,
                            onTap: () => context.push(FinanceRoutes.scheme(scheme.id)),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
