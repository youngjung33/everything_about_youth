import 'package:shared_preferences/shared_preferences.dart';

import 'next_reminder.dart';

/// 관심 알림 on/off 와 마감 N일 전 선택을 기기 prefs 에 둔다. 서비스별 키만 다르다.
class ReminderSettingsPrefs {
  ReminderSettingsPrefs(this._prefs, {required this.enabledKey, required this.leadDaysKey});

  final SharedPreferences _prefs; // 기기 저장소
  final String enabledKey; // on/off 키
  final String leadDaysKey; // 마감 N일 전 키

  /// 기본 켜짐.
  bool get enabled => _prefs.getBool(enabledKey) ?? true;

  Future<void> setEnabled(bool value) => _prefs.setBool(enabledKey, value);

  /// 1 또는 3. 없거나 다른 값이면 1.
  int get deadlineLeadDays => normalizeReminderLeadDays(_prefs.getInt(leadDaysKey));

  Future<void> setDeadlineLeadDays(int days) =>
      _prefs.setInt(leadDaysKey, normalizeReminderLeadDays(days));
}
