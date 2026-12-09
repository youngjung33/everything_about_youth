import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tracking/application_status_panel.dart';
import '../providers.dart';
import '../saved_scheme_reminder_sync.dart';

/// 자금 제도 상세의 신청 상태. 관심 저장 여부와 신청 기록, 알림을 잇는다.
class SchemeApplicationPanel extends ConsumerWidget {
  const SchemeApplicationPanel({super.key, required this.schemeId});

  final String schemeId; // 항목 id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedSchemesProvider).value?.contains(schemeId) ?? false;
    final record = ref.watch(financeApplicationsProvider)[schemeId];
    final tracker = ref.read(financeApplicationsProvider.notifier);
    return ApplicationStatusPanel(
      saved: saved,
      record: record,
      onStageChanged: (stage, resultDate) async {
        await tracker.mark(schemeId, stage, resultDate: resultDate);
        await syncSavedSchemeReminders(ref);
      },
      onResultDateChanged: (date) async {
        await tracker.setResultDate(schemeId, date);
        await syncSavedSchemeReminders(ref);
      },
    );
  }
}
