import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import 'providers.dart';
import 'saved_notice_reminder_logic.dart';

/// 관심 공고 알림을 시작 작업에서 맞춘다.
Future<ReminderSyncOutcome> syncSavedNoticeRemindersBootstrap(Ref ref) async {
  return applySavedNoticeReminders(
    prefs: ref.read(housingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: await ref.read(savedNoticeListProvider.future),
    records: await ref.read(housingContainerProvider).applicationStore.load(),
  );
}

/// 관심 공고 알림을 화면 동작 뒤에 맞춘다.
Future<ReminderSyncOutcome> syncSavedNoticeReminders(WidgetRef ref) async {
  return applySavedNoticeReminders(
    prefs: ref.read(housingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: await ref.read(savedNoticeListProvider.future),
    records: await ref.read(housingContainerProvider).applicationStore.load(),
  );
}
