/// 관심 정책 로컬 알림 on/off·마감 N일 전 (기기 저장). 구현은 [data].
abstract interface class SavedProgramReminderPrefsStore {
  bool get enabled;

  Future<void> setEnabled(bool value);

  /// 마감 며칠 전 알림. 1 또는 3.
  int get deadlineLeadDays;

  Future<void> setDeadlineLeadDays(int days);
}
