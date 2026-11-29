import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/deadline_notification_provider.dart';
import 'providers.dart';
import 'saved_notice_reminder_logic.dart';

/// 관심 공고 알림을 시작 작업에서 맞춘다.
Future<void> syncSavedNoticeRemindersBootstrap(Ref ref) async {
  await applySavedNoticeReminders(
    prefs: ref.read(housingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: await ref.read(savedNoticeListProvider.future),
  );
}

/// 관심 공고 알림을 화면 동작 뒤에 맞춘다.
Future<void> syncSavedNoticeReminders(WidgetRef ref) async {
  await applySavedNoticeReminders(
    prefs: ref.read(housingContainerProvider).reminderPrefs,
    service: ref.read(deadlineNotificationServiceProvider),
    list: await ref.read(savedNoticeListProvider.future),
  );
}
