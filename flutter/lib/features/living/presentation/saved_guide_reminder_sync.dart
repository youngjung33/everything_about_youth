import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import 'providers.dart';
import 'saved_guide_reminder_logic.dart';

/// 관심 생활 안내 알림을 시작 작업에서 맞춘다.
Future<ReminderSyncOutcome> syncSavedGuideRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedGuideListProvider.future);
  return applySavedGuideReminders(
    prefs: ref.read(livingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(livingContainerProvider).applicationStore.load(),
  );
}

/// 관심 생활 안내 알림을 화면 동작 뒤에 맞춘다.
Future<ReminderSyncOutcome> syncSavedGuideReminders(WidgetRef ref) async {
  final list = await ref.read(savedGuideListProvider.future);
  return applySavedGuideReminders(
    prefs: ref.read(livingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(livingContainerProvider).applicationStore.load(),
  );
}
