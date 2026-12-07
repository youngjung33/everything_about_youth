import 'package:flutter/material.dart';

import '../theme/app_fonts.dart';

/// 일정 목록 아래, 마감일을 받지 못한 항목. 상시 모집이라고 쓰지 않는다.
class MissingDeadlineSection extends StatelessWidget {
  const MissingDeadlineSection({super.key, required this.showGap, required this.children});

  final bool showGap; // 위에 날짜 있는 일정이 있으면 간격을 둔다
  final List<Widget> children; // 항목 카드

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showGap) const SizedBox(height: 16),
        Text('마감일 없음', style: textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold)),
        const SizedBox(height: 4),
        Text('접수 마감일을 받지 못한 항목입니다.', style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }
}
