import '../../../core/notifications/deadline_notification_service.dart';
import '../domain/benefit_program.dart';
import '../domain/repositories/saved_program_reminder_prefs_store.dart';

/// 청년 혜택 알림 scope.
const benefitsReminderScope = 'benefits';

/// 관심 정책 로컬 알림 동기화 규칙.
Future<void> applySavedProgramReminders({
  required SavedProgramReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedProgramList list,
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(benefitsReminderScope);
    return;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await service.cancelScope(benefitsReminderScope);
    return;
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
  await service.syncSavedNotices(benefitsReminderScope, targets);
}
