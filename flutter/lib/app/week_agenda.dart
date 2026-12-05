import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/feature/feature_flags.dart';
import '../core/feature/week_deadline.dart';
import '../core/format/format.dart';
import '../core/theme/app_fonts.dart';

/// 켜져 있는 서비스의 이번 주 접수 시작·마감을 홈에 모은다.
class WeekAgenda extends ConsumerWidget {
  const WeekAgenda({super.key});

  static const _visibleLimit = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshots = [
      for (final feature in ref.watch(enabledFeaturesProvider)) feature.loadWeekDeadlines(ref),
    ].where((snapshot) => snapshot.active).toList();
    if (snapshots.isEmpty) return const SizedBox.shrink();

    final loading = snapshots.any((snapshot) => snapshot.loading);
    final failed = snapshots.where((snapshot) => snapshot.failed).length;
    final merged = mergeWeekDeadlines([
      for (final snapshot in snapshots) ...snapshot.items,
    ]);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final standingCount = snapshots.fold<int>(0, (sum, snapshot) => sum + snapshot.standingCount);
    if (loading && merged.isEmpty && standingCount == 0) {
      return Text('이번 주 마감을 불러오는 중', style: TextStyle(color: scheme.onSurfaceVariant));
    }
    if (!loading && failed == snapshots.length && merged.isEmpty && standingCount == 0) {
      return Text('이번 주 마감을 불러오지 못했습니다.', style: TextStyle(color: scheme.error));
    }

    final shown = merged.take(_visibleLimit).toList();
    final standingRoutes = {
      for (final snapshot in snapshots)
        if (snapshot.standingCount > 0 && snapshot.standingRoute != null) snapshot.standingRoute!,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('이번 주 마감', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          Text(
            loading ? '이번 주 마감을 불러오는 중' : '이번 주 접수 시작·마감이 없습니다.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          )
        else
          for (final item in shown)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${item.section} · ${item.kindLabel} · ${formatDate(item.date)}'),
                onTap: () => context.push(item.route),
              ),
            ),
        if (merged.length > shown.length)
          Text(
            '외 ${merged.length - shown.length}건은 각 서비스 일정에서 볼 수 있습니다.',
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        if (standingCount > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: standingRoutes.length == 1 ? () => context.push(standingRoutes.single) : null,
              child: Text('상시 신청 $standingCount건'),
            ),
          ),
      ],
    );
  }
}
