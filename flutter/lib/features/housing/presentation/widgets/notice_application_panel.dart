import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tracking/application_status_panel.dart';
import '../providers.dart';
import '../saved_notice_reminder_sync.dart';

/// 임대주택 공고 상세의 신청 상태. 관심 저장 여부와 신청 기록, 알림을 잇는다.
class NoticeApplicationPanel extends ConsumerWidget {
  const NoticeApplicationPanel({super.key, required this.noticeId, this.suggestedResultDate});

  final String noticeId; // 항목 id
  final String? suggestedResultDate; // 공고에 적힌 결과 발표일

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedNoticesProvider).value?.contains(noticeId) ?? false;
    final record = ref.watch(housingApplicationsProvider)[noticeId];
    final tracker = ref.read(housingApplicationsProvider.notifier);
    return ApplicationStatusPanel(
      saved: saved,
      record: record,
      suggestedResultDate: suggestedResultDate,
      onStageChanged: (stage, resultDate) async {
        await tracker.mark(noticeId, stage, resultDate: resultDate);
        await syncSavedNoticeReminders(ref);
      },
      onResultDateChanged: (date) async {
        await tracker.setResultDate(noticeId, date);
        await syncSavedNoticeReminders(ref);
      },
    );
  }
}
