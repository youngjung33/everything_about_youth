import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import '../../../core/notifications/reminder_sync_outcome.dart';
import 'providers.dart';
import 'saved_scheme_reminder_logic.dart';

/// 관심 제도 알림을 시작 작업에서 맞춘다.
Future<ReminderSyncOutcome> syncSavedSchemeRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedSchemeListProvider.future);
  return applySavedSchemeReminders(
    prefs: ref.read(financeContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(financeContainerProvider).applicationStore.load(),
  );
}

/// 관심 제도 알림을 화면 동작 뒤에 맞춘다.
Future<ReminderSyncOutcome> syncSavedSchemeReminders(WidgetRef ref) async {
  final list = await ref.read(savedSchemeListProvider.future);
  return applySavedSchemeReminders(
    prefs: ref.read(financeContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
    records: await ref.read(financeContainerProvider).applicationStore.load(),
  );
}
