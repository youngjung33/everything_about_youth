import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import 'providers.dart';
import 'saved_posting_reminder_logic.dart';

/// 관심 채용 알림을 시작 작업에서 맞춘다.
Future<ReminderSyncOutcome> syncSavedPostingRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedPostingListProvider.future);
  return applySavedPostingReminders(
    prefs: ref.read(jobsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(jobsContainerProvider).applicationStore.load(),
  );
}

/// 관심 채용 알림을 화면 동작 뒤에 맞춘다.
Future<ReminderSyncOutcome> syncSavedPostingReminders(WidgetRef ref) async {
  final list = await ref.read(savedPostingListProvider.future);
  return applySavedPostingReminders(
    prefs: ref.read(jobsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(jobsContainerProvider).applicationStore.load(),
  );
}
