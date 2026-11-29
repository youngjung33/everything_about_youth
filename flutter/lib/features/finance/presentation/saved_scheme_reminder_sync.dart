import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import 'providers.dart';
import 'saved_scheme_reminder_logic.dart';

/// 관심 제도 알림을 시작 작업에서 맞춘다.
Future<void> syncSavedSchemeRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedSchemeListProvider.future);
  await applySavedSchemeReminders(
    prefs: ref.read(financeContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
  );
}

/// 관심 제도 알림을 화면 동작 뒤에 맞춘다.
Future<void> syncSavedSchemeReminders(WidgetRef ref) async {
  final list = await ref.read(savedSchemeListProvider.future);
  await applySavedSchemeReminders(
    prefs: ref.read(financeContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
  );
}
