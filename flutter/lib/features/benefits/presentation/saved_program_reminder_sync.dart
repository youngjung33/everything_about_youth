import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import 'providers.dart';
import 'saved_program_reminder_logic.dart';

/// 관심 정책 알림을 시작 작업에서 맞춘다.
Future<void> syncSavedProgramRemindersBootstrap(Ref ref) async {
  final list = await ref.read(savedProgramListProvider.future);
  await applySavedProgramReminders(
    prefs: ref.read(benefitsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
  );
}

/// 관심 정책 알림을 화면 동작 뒤에 맞춘다.
Future<void> syncSavedProgramReminders(WidgetRef ref) async {
  final list = await ref.read(savedProgramListProvider.future);
  await applySavedProgramReminders(
    prefs: ref.read(benefitsContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: list,
  );
}
