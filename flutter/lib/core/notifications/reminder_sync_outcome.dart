/// 관심 알림을 기기 예약과 맞춘 결과.
enum ReminderSyncOutcome {
  /// 알림이 꺼져 있어 그 섹션 예약을 지웠다.
  off,

  /// 권한을 거절해 스위치를 끄고 예약을 지웠다.
  denied,

  /// 권한을 받아 예약을 맞췄다.
  synced,
}

/// 권한 거절 때 관심 화면에 보여 주는 문구.
const reminderPermissionDeniedMessage = '알림 권한이 없어 예약을 껐습니다.';
