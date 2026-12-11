import '../format/format.dart';
import '../tracking/application_record.dart';

/// 마감 N일 전 알림으로 고를 수 있는 값. 하루 전(1) 또는 3일 전(3).
const reminderLeadDayChoices = [1, 3];

/// 저장·화면용으로 1 또는 3 만 남긴다. 그 외는 하루 전.
int normalizeReminderLeadDays(int? value) => value == 3 ? 3 : 1;

/// [iso] 날짜에서 [days] 일을 뺀다. 형식이 아니면 null.
String? isoDateMinusDays(String iso, int days) {
  if (!isIsoDate(iso) || days < 0) return null;
  final parsed = DateTime.parse(iso);
  return isoDateOf(parsed.subtract(Duration(days: days)));
}

/// 관심 카드에 붙일 다음 알림 한 줄. 더 예약할 알림이 없으면 null.
///
/// [today] 는 `YYYY-MM-DD`. 예약 규칙(시작·마감 N일 전·마감 당일·결과 발표)과 같다.
String? nextReminderLabel({
  required String today,
  String? applicationStart,
  String? applicationEnd,
  ApplicationRecord? record,
  int deadlineLeadDays = 1,
}) {
  if (!isIsoDate(today)) return null;
  if (record != null && record.stage.hasResult) return null;

  final lead = normalizeReminderLeadDays(deadlineLeadDays);

  if (record?.stage == ApplicationStage.applied) {
    final result = record!.resultDate;
    if (result == null || !isIsoDate(result) || result.compareTo(today) < 0) return null;
    return '다음 알림: 결과 발표 ${formatDate(result)} 오전 9시';
  }

  final candidates = <({String date, String text})>[];
  if (applicationStart != null && isIsoDate(applicationStart) && applicationStart.compareTo(today) >= 0) {
    candidates.add((date: applicationStart, text: '접수 시작 ${formatDate(applicationStart)} 오전 9시'));
  }
  if (applicationEnd != null && isIsoDate(applicationEnd)) {
    final leadDate = isoDateMinusDays(applicationEnd, lead);
    if (leadDate != null && leadDate.compareTo(today) >= 0 && leadDate.compareTo(applicationEnd) < 0) {
      final when = lead == 1 ? '마감 하루 전' : '마감 $lead일 전';
      candidates.add((date: leadDate, text: '$when ${formatDate(leadDate)} 오전 9시'));
    }
    if (applicationEnd.compareTo(today) >= 0) {
      candidates.add((date: applicationEnd, text: '마감 당일 ${formatDate(applicationEnd)} 오전 9시'));
    }
  }
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) => a.date.compareTo(b.date));
  return '다음 알림: ${candidates.first.text}';
}
