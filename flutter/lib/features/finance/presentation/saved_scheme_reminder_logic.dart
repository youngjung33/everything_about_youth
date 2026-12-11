import '../../../core/notifications/deadline_notification_service.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import '../../../core/tracking/application_record.dart';
import '../../../core/tracking/application_reminders.dart';
import '../domain/finance_scheme.dart';
import '../domain/repositories/saved_scheme_reminder_prefs_store.dart';

/// 청년 주거·자금 알림 scope.
const financeReminderScope = 'finance';

/// 관심 제도 로컬 알림 동기화 규칙.
Future<ReminderSyncOutcome> applySavedSchemeReminders({
  required SavedSchemeReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedSchemeList list,
  Map<String, ApplicationRecord> records = const {},
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(financeReminderScope);
    return ReminderSyncOutcome.off;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await prefs.setEnabled(false);
    await service.cancelScope(financeReminderScope);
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
  await service.syncSavedNotices(financeReminderScope, targets);
  return ReminderSyncOutcome.synced;
}
