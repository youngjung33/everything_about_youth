import '../../../core/notifications/deadline_notification_service.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import '../../../core/tracking/application_record.dart';
import '../../../core/tracking/application_reminders.dart';
import '../domain/benefit_program.dart';
import '../domain/repositories/saved_program_reminder_prefs_store.dart';

/// 청년 혜택 알림 scope.
const benefitsReminderScope = 'benefits';

/// 관심 정책 로컬 알림 동기화 규칙.
Future<ReminderSyncOutcome> applySavedProgramReminders({
  required SavedProgramReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedProgramList list,
  Map<String, ApplicationRecord> records = const {},
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(benefitsReminderScope);
    return ReminderSyncOutcome.off;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await prefs.setEnabled(false);
    await service.cancelScope(benefitsReminderScope);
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
  await service.syncSavedNotices(benefitsReminderScope, targets);
  return ReminderSyncOutcome.synced;
}
