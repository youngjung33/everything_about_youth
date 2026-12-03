import '../../../core/notifications/deadline_notification_service.dart';
import '../domain/finance_scheme.dart';
import '../domain/repositories/saved_scheme_reminder_prefs_store.dart';

/// 청년 주거·자금 알림 scope.
const financeReminderScope = 'finance';

/// 관심 제도 로컬 알림 동기화 규칙.
Future<void> applySavedSchemeReminders({
  required SavedSchemeReminderPrefsStore prefs,
  required DeadlineNotificationService service,
  required SavedSchemeList list,
}) async {
  if (!prefs.enabled) {
    await service.cancelScope(financeReminderScope);
    return;
  }

  final allowed = await service.requestPermission();
  if (!allowed) {
    await service.cancelScope(financeReminderScope);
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
  await service.syncSavedNotices(financeReminderScope, targets);
}
