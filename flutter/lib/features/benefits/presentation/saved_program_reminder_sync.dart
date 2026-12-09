import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import 'providers.dart';
import 'saved_program_reminder_logic.dart';

/// 관심 정책 알림을 시작 작업에서 맞춘다.
Future<ReminderSyncOutcome> syncSavedProgramRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedProgramListProvider.future);
  return applySavedProgramReminders(
    prefs: ref.read(benefitsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(benefitsContainerProvider).applicationStore.load(),
  );
}

/// 관심 정책 알림을 화면 동작 뒤에 맞춘다.
Future<ReminderSyncOutcome> syncSavedProgramReminders(WidgetRef ref) async {
  final list = await ref.read(savedProgramListProvider.future);
  return applySavedProgramReminders(
    prefs: ref.read(benefitsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(benefitsContainerProvider).applicationStore.load(),
  );
}
