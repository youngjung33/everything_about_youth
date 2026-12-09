import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tracking/application_status_panel.dart';
import '../providers.dart';
import '../saved_guide_reminder_sync.dart';

/// 생활 안내 상세의 신청 상태. 관심 저장 여부와 신청 기록, 알림을 잇는다.
class GuideApplicationPanel extends ConsumerWidget {
  const GuideApplicationPanel({super.key, required this.guideId});

  final String guideId; // 항목 id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedGuidesProvider).value?.contains(guideId) ?? false;
    final record = ref.watch(livingApplicationsProvider)[guideId];
    final tracker = ref.read(livingApplicationsProvider.notifier);
    return ApplicationStatusPanel(
      saved: saved,
      record: record,
      onStageChanged: (stage, resultDate) async {
        await tracker.mark(guideId, stage, resultDate: resultDate);
        await syncSavedGuideReminders(ref);
      },
      onResultDateChanged: (date) async {
        await tracker.setResultDate(guideId, date);
        await syncSavedGuideReminders(ref);
      },
    );
  }
}
