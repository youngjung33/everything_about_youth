import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/feature/feature_flags.dart';
import '../core/navigation/app_back.dart';
import '../core/feature/profile_home.dart';
import '../core/feature/saved_home.dart';
import '../core/feature/week_deadline.dart';
import '../core/format/format.dart';
import '../core/recent/recent_home.dart';
import '../core/theme/app_fonts.dart';

/// 켜져 있는 서비스의 이번 주 접수 시작·마감, 마감일 없는 항목, 관심·내 조건·최근 본을 홈에 모은다.
class WeekAgenda extends ConsumerWidget {
  const WeekAgenda({super.key});

  static const _visibleLimit = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final features = ref.watch(enabledFeaturesProvider);
    final snapshots = [
      for (final feature in features) feature.loadWeekDeadlines(ref),
    ].where((snapshot) => snapshot.active).toList();
    final saved = [
      for (final feature in features) feature.loadSaved(ref),
    ].where((snapshot) => snapshot.active && !snapshot.loading && !snapshot.failed && snapshot.count > 0).toList()
      ..sort((a, b) => a.section.compareTo(b.section));
    final profiles = [
      for (final feature in features) feature.loadProfileStatus(ref),
    ].where((snapshot) => snapshot.active && snapshot.empty && snapshot.route != null).toList()
      ..sort((a, b) => a.section.compareTo(b.section));
    final recent = [
      for (final feature in features) feature.loadRecent(ref),
    ].where((snapshot) => snapshot.active && snapshot.count > 0).toList()
      ..sort((a, b) => a.section.compareTo(b.section));
    if (snapshots.isEmpty && saved.isEmpty && profiles.isEmpty && recent.isEmpty) return const SizedBox.shrink();

    final loading = snapshots.any((snapshot) => snapshot.loading);
    final failed = snapshots.where((snapshot) => snapshot.failed).length;
    final merged = mergeWeekDeadlines([
      for (final snapshot in snapshots) ...snapshot.items,
    ]);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final standing = [
      for (final snapshot in snapshots)
        if (snapshot.standingCount > 0 && snapshot.standingLabel.isNotEmpty && snapshot.standingRoute != null) snapshot,
    ];
    if (loading && merged.isEmpty && standing.isEmpty && saved.isEmpty && profiles.isEmpty && recent.isEmpty) {
      return Text('이번 주 마감을 불러오는 중', style: TextStyle(color: scheme.onSurfaceVariant));
    }
    if (!loading &&
        failed == snapshots.length &&
        snapshots.isNotEmpty &&
        merged.isEmpty &&
        standing.isEmpty &&
        saved.isEmpty &&
        profiles.isEmpty &&
        recent.isEmpty) {
      return Text('이번 주 마감을 불러오지 못했습니다.', style: TextStyle(color: scheme.error));
    }

    final shown = merged.take(_visibleLimit).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (snapshots.isNotEmpty) ...[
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
                  onTap: () => AppBack.open(context, item.route),
                ),
              ),
          if (merged.length > shown.length)
            Text(
              '외 ${merged.length - shown.length}건은 각 서비스 일정에서 볼 수 있습니다.',
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          for (final snapshot in standing)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => AppBack.open(context, snapshot.standingRoute!),
                child: Text(snapshot.standingLabel),
              ),
            ),
        ],
        if (profiles.isNotEmpty) ...[
          if (snapshots.isNotEmpty) const SizedBox(height: 8),
          Text('내 조건', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
          for (final snapshot in profiles)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => AppBack.open(context, snapshot.route!),
                child: Text(profileHomeLabel(section: snapshot.section, empty: snapshot.empty)),
              ),
            ),
        ],
        if (saved.isNotEmpty) ...[
          if (snapshots.isNotEmpty || profiles.isNotEmpty) const SizedBox(height: 8),
          Text('관심', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
          for (final snapshot in saved)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: snapshot.route == null ? null : () => AppBack.open(context, snapshot.route!),
                child: Text(
                  savedHomeLabel(section: snapshot.section, count: snapshot.count, waitingCount: snapshot.waitingCount),
                ),
              ),
            ),
        ],
        if (recent.isNotEmpty) ...[
          if (snapshots.isNotEmpty || profiles.isNotEmpty || saved.isNotEmpty) const SizedBox(height: 8),
          Text('최근 본', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
          for (final snapshot in recent) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: snapshot.route == null ? null : () => AppBack.open(context, snapshot.route!),
                child: Text(recentHomeLabel(section: snapshot.section, count: snapshot.count)),
              ),
            ),
            for (final item in snapshot.items.take(3))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(snapshot.section),
                  onTap: () => AppBack.open(context, item.route),
                ),
              ),
          ],
        ],
      ],
    );
  }
}
