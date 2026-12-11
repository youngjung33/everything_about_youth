import 'package:flutter/material.dart';

import '../recent/recent_views_store.dart';
import '../theme/app_fonts.dart';

/// 목록 위 최근 본 줄. 항목이 없으면 그리지 않는다.
class RecentViewsSection extends StatelessWidget {
  const RecentViewsSection({super.key, required this.entries, required this.onOpen});

  final List<RecentViewEntry> entries; // 최근 본 (앞이 최신)
  final void Function(RecentViewEntry entry) onOpen; // 상세로 이동

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('최근 본', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return ActionChip(
                label: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () => onOpen(entry),
                backgroundColor: scheme.surfaceContainerHighest,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
