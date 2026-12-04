import '../../../core/notifications/deadline_notification_service.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import '../domain/notice.dart';
import '../domain/repositories/saved_notice_reminder_prefs_store.dart';

/// 임대주택 알림 scope.
const housingReminderScope = 'housing';

/// 관심 공고 로컬 알림 동기화 규칙 (presentation·테스트 공용).
Future<ReminderSyncOutcome> applySavedNoticeReminders({
  required SavedNoticeReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedNoticeList list,
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(housingReminderScope);
    return ReminderSyncOutcome.off;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await prefs.setEnabled(false);
    await service.cancelScope(housingReminderScope);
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
  await service.syncSavedNotices(housingReminderScope, targets);
  return ReminderSyncOutcome.synced;
}
