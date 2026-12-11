import '../../../core/notifications/deadline_notification_service.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import '../../../core/tracking/application_record.dart';
import '../../../core/tracking/application_reminders.dart';
import '../domain/living_guide.dart';
import '../domain/repositories/saved_guide_reminder_prefs_store.dart';

/// 이사·생활 알림 scope.
const livingReminderScope = 'living';

/// 관심 생활 안내 로컬 알림 동기화 규칙.
Future<ReminderSyncOutcome> applySavedGuideReminders({
  required SavedGuideReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedGuideList list,
  Map<String, ApplicationRecord> records = const {},
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(livingReminderScope);
    return ReminderSyncOutcome.off;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await prefs.setEnabled(false);
    await service.cancelScope(livingReminderScope);
    return ReminderSyncOutcome.denied;
  }

  final leadDays = prefs.deadlineLeadDays;
  final targets = [
    for (final item in list.items)
      ?savedReminderTarget(
        id: item.id,
        title: item.title,
        applicationStart: item.applicationStart,
        applicationEnd: item.applicationEnd,
        record: records[item.id],
        deadlineLeadDays: leadDays,
      ),
  ];
  await service.syncSavedNotices(livingReminderScope, targets);
  return ReminderSyncOutcome.synced;
}
