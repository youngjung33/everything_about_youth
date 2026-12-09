import 'package:flutter/material.dart';

import '../format/format.dart';
import '../theme/app_fonts.dart';
import 'application_record.dart';

/// 단계를 바꿀 때 부른다. [stage] 가 null 이면 신청 전. [resultDate] 는 새로 정할 결과 발표일.
typedef ApplicationStageChanged = Future<void> Function(ApplicationStage? stage, String? resultDate);

/// 상세 화면의 신청 상태 카드. 관심에 저장한 항목만 기록할 수 있다.
class ApplicationStatusPanel extends StatelessWidget {
  const ApplicationStatusPanel({
    super.key,
    required this.saved,
    required this.record,
    required this.onStageChanged,
    required this.onResultDateChanged,
    this.suggestedResultDate,
    this.today,
  });

  final bool saved; // 관심에 저장됨
  final ApplicationRecord? record; // 현재 기록. 없으면 신청 전
  final ApplicationStageChanged onStageChanged; // 단계 변경
  final Future<void> Function(String? date) onResultDateChanged; // 결과 발표일 변경
  final String? suggestedResultDate; // 공고에 적힌 발표일. 신청 완료로 바꿀 때 기본값
  final DateTime? today; // 날짜 선택 기준일. 테스트용

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    if (!saved) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('관심에 저장하면 신청 여부와 결과 발표일을 기록할 수 있습니다.', style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
      );
    }

    final current = record?.stage;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('신청 상태', style: textTheme.titleMedium?.copyWith(fontWeight: AppFonts.bold)),
            const SizedBox(height: 4),
            Text('이 기기에만 기록됩니다.', style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('신청 전'),
                  selected: current == null,
                  onSelected: current == null ? null : (_) => onStageChanged(null, null),
                ),
                for (final stage in ApplicationStage.values)
                  ChoiceChip(
                    label: Text(stage.label),
                    selected: current == stage,
                    onSelected: current == stage
                        ? null
                        : (_) => onStageChanged(
                            stage,
                            stage == ApplicationStage.applied ? record?.resultDate ?? suggestedResultDate : null,
                          ),
                  ),
              ],
            ),
            if (current == ApplicationStage.applied) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record?.resultDate == null
                          ? '결과 발표일 미정'
                          : '결과 발표일 ${formatDate(record!.resultDate)} · 알림을 켜 두면 그날 아침에 알려 드립니다.',
                    ),
                  ),
                  TextButton(
                    onPressed: () => _pickResultDate(context),
                    child: Text(record?.resultDate == null ? '날짜 정하기' : '바꾸기'),
                  ),
                  if (record?.resultDate != null)
                    TextButton(onPressed: () => onResultDateChanged(null), child: const Text('지우기')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickResultDate(BuildContext context) async {
    final base = today ?? DateTime.now();
    final initial = DateTime.tryParse(record?.resultDate ?? '') ?? base;
    final first = DateTime(base.year - 1, base.month, base.day);
    final last = DateTime(base.year + 2, base.month, base.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) || initial.isAfter(last) ? base : initial,
      firstDate: first,
      lastDate: last,
      helpText: '결과 발표일',
      cancelText: '취소',
      confirmText: '확인',
    );
    if (picked != null) await onResultDateChanged(isoDateOf(picked));
  }
}

/// 관심 화면 카드 위에 붙는 결과 표시. 결과가 없으면 비어 있다.
class ApplicationStageTag extends StatelessWidget {
  const ApplicationStageTag({super.key, required this.record});

  final ApplicationRecord? record; // 신청 기록

  @override
  Widget build(BuildContext context) {
    final current = record;
    if (current == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final text = switch (current.stage) {
      ApplicationStage.applied =>
        current.resultDate == null ? '신청 완료 · 발표일 미정' : '신청 완료 · 발표 ${formatDate(current.resultDate)}',
      ApplicationStage.selected => '선정',
      ApplicationStage.rejected => '미선정',
    };
    final color = switch (current.stage) {
      ApplicationStage.selected => scheme.primary,
      ApplicationStage.rejected => scheme.outline,
      ApplicationStage.applied => scheme.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 4, left: 4),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, fontWeight: AppFonts.bold, color: color),
      ),
    );
  }
}

/// 관심 화면의 묶음 제목.
class SavedStageHeader extends StatelessWidget {
  const SavedStageHeader({super.key, required this.group, required this.count});

  final SavedStageGroup group; // 묶음
  final int count; // 묶음 안 건수

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        '${group.label} $count',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: AppFonts.bold),
      ),
    );
  }
}
