import '../../../core/notifications/deadline_notification_service.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import '../domain/job_posting.dart';
import '../domain/repositories/saved_posting_reminder_prefs_store.dart';

/// 일자리 알림 scope.
const jobsReminderScope = 'jobs';

/// 관심 채용 로컬 알림 동기화 규칙.
Future<ReminderSyncOutcome> applySavedPostingReminders({
  required SavedPostingReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedPostingList list,
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(jobsReminderScope);
    return ReminderSyncOutcome.off;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await prefs.setEnabled(false);
    await service.cancelScope(jobsReminderScope);
    return ReminderSyncOutcome.denied;
  }

  final targets = [
    for (final item in list.items)
      SavedNoticeReminderTarget(
        id: item.id,
        title: item.title,
        applicationStart: item.applicationStart,
        applicationEnd: item.applicationEnd,
      ),
  ];
  await service.syncSavedNotices(jobsReminderScope, targets);
  return ReminderSyncOutcome.synced;
}
