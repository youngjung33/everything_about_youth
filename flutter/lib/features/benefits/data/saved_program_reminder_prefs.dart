import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/reminder_settings_prefs.dart';
import '../domain/repositories/saved_program_reminder_prefs_store.dart';

/// 관심 정책 마감·접수 로컬 알림 설정 (기본 켜짐, 웹에서는 사용하지 않음).
class SavedProgramReminderPrefs implements SavedProgramReminderPrefsStore {
  SavedProgramReminderPrefs(SharedPreferences prefs)
    : _settings = ReminderSettingsPrefs(prefs, enabledKey: key, leadDaysKey: leadKey);

  static const key = 'benefits.savedProgramReminders.enabled';
  static const leadKey = 'benefits.savedProgramReminders.leadDays';

  final ReminderSettingsPrefs _settings; // on/off·N일 전

  @override
  bool get enabled => _settings.enabled;

  @override
  Future<void> setEnabled(bool value) => _settings.setEnabled(value);

  @override
  int get deadlineLeadDays => _settings.deadlineLeadDays;

  @override
  Future<void> setDeadlineLeadDays(int days) => _settings.setDeadlineLeadDays(days);
}
