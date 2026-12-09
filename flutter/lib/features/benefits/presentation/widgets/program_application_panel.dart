import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tracking/application_status_panel.dart';
import '../providers.dart';
import '../saved_program_reminder_sync.dart';

/// 정책 상세의 신청 상태. 관심 저장 여부와 신청 기록, 알림을 잇는다.
class ProgramApplicationPanel extends ConsumerWidget {
  const ProgramApplicationPanel({super.key, required this.programId});

  final String programId; // 항목 id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedProgramsProvider).value?.contains(programId) ?? false;
    final record = ref.watch(benefitsApplicationsProvider)[programId];
    final tracker = ref.read(benefitsApplicationsProvider.notifier);
    return ApplicationStatusPanel(
      saved: saved,
      record: record,
      onStageChanged: (stage, resultDate) async {
        await tracker.mark(programId, stage, resultDate: resultDate);
        await syncSavedProgramReminders(ref);
      },
      onResultDateChanged: (date) async {
        await tracker.setResultDate(programId, date);
        await syncSavedProgramReminders(ref);
      },
    );
  }
}
