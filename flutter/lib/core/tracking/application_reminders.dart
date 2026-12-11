import '../notifications/deadline_notification_service.dart';
import '../notifications/next_reminder.dart';
import 'application_record.dart';

/// 관심 항목 한 건의 알림 대상. 신청 전이면 접수 알림, 신청 완료면 결과 발표 알림, 결과가 나왔으면 null.
SavedNoticeReminderTarget? savedReminderTarget({
  required String id,
  required String title,
  String? applicationStart,
  String? applicationEnd,
  ApplicationRecord? record,
  int deadlineLeadDays = 1,
}) {
  if (record != null && record.stage.hasResult) return null;
  final applied = record?.stage == ApplicationStage.applied;
  return SavedNoticeReminderTarget(
    id: id,
    title: title,
    applicationStart: applicationStart,
    applicationEnd: applicationEnd,
    applied: applied,
    resultDate: applied ? record!.resultDate : null,
    deadlineLeadDays: normalizeReminderLeadDays(deadlineLeadDays),
  );
}
