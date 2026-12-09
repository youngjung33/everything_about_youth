import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tracking/application_status_panel.dart';
import '../providers.dart';
import '../saved_posting_reminder_sync.dart';

/// 채용 공고 상세의 신청 상태. 관심 저장 여부와 신청 기록, 알림을 잇는다.
class PostingApplicationPanel extends ConsumerWidget {
  const PostingApplicationPanel({super.key, required this.postingId});

  final String postingId; // 항목 id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedPostingsProvider).value?.contains(postingId) ?? false;
    final record = ref.watch(jobsApplicationsProvider)[postingId];
    final tracker = ref.read(jobsApplicationsProvider.notifier);
    return ApplicationStatusPanel(
      saved: saved,
      record: record,
      onStageChanged: (stage, resultDate) async {
        await tracker.mark(postingId, stage, resultDate: resultDate);
        await syncSavedPostingReminders(ref);
      },
      onResultDateChanged: (date) async {
        await tracker.setResultDate(postingId, date);
        await syncSavedPostingReminders(ref);
      },
    );
  }
}
