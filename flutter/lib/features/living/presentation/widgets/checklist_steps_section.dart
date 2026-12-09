import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/copy/service_copy.dart';
import '../../../../core/launch.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domain/checklist_progress.dart';
import '../../domain/living_guide.dart';
import '../providers.dart';

/// 가이드 상세의 체크리스트 단계 목록. 끝낸 단계를 체크하면 이 기기에 남는다.
class ChecklistStepsSection extends ConsumerWidget {
  const ChecklistStepsSection({super.key, required this.guideId, required this.steps});

  final String guideId; // 가이드 id
  final List<ChecklistStep> steps; // 체크리스트 단계

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final sorted = [...steps]..sort((a, b) => a.order.compareTo(b.order));
    final progress = ref.watch(checklistProgressProvider)[guideId] ?? ChecklistProgress.empty;
    final done = progress.doneAmong(sorted.map((step) => step.order));
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tracker = ref.read(checklistProgressProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('진행 단계', style: textTheme.titleMedium?.copyWith(fontWeight: AppFonts.bold)),
            ),
            Text(
              done == sorted.length ? '모두 완료' : '${sorted.length}단계 중 $done단계 완료',
              style: TextStyle(fontSize: 13, color: done == 0 ? scheme.outline : scheme.primary),
            ),
            if (done > 0) TextButton(onPressed: () => tracker.reset(guideId), child: const Text('체크 풀기')),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: done / sorted.length, minHeight: 4, borderRadius: BorderRadius.circular(2)),
        const SizedBox(height: 10),
        for (final step in sorted) ...[
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: progress.doneOrders.contains(step.order),
                    semanticLabel: '${step.order}단계 완료',
                    onChanged: (_) => tracker.toggle(guideId, step.order, total: sorted.length),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${step.order}. ${step.title}',
                            style: TextStyle(
                              fontWeight: AppFonts.bold,
                              decoration: progress.doneOrders.contains(step.order) ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          if (step.summary.isNotEmpty) ...[const SizedBox(height: 6), Text(step.summary)],
                          if (step.url != null) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => openExternal(context, step.url!),
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: const Text(ServiceCopy.sourceLinkLabel),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 목록·관심 카드에 붙는 체크리스트 진행 한 줄. 체크한 적이 없으면 비어 있다.
class ChecklistProgressLine extends ConsumerWidget {
  const ChecklistProgressLine({super.key, required this.guideId});

  final String guideId; // 가이드 id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(checklistProgressProvider)[guideId];
    if (progress == null || progress.isEmpty || progress.total <= 0) return const SizedBox.shrink();
    final done = progress.doneCount;
    final text = done >= progress.total ? '체크리스트 모두 완료' : '체크리스트 ${progress.total}단계 중 $done단계 완료';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, fontWeight: AppFonts.bold, color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
