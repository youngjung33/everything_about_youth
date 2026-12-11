import 'package:everything_about_youth/core/notifications/next_reminder.dart';
import 'package:everything_about_youth/core/tracking/application_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeReminderLeadDays', () {
    test('3 이 아니면 하루 전으로 맞춘다', () {
      expect(normalizeReminderLeadDays(null), 1);
      expect(normalizeReminderLeadDays(0), 1);
      expect(normalizeReminderLeadDays(2), 1);
      expect(normalizeReminderLeadDays(7), 1);
      expect(normalizeReminderLeadDays(3), 3);
    });
  });

  group('isoDateMinusDays', () {
    test('형식이 아니거나 음수면 null 이다', () {
      expect(isoDateMinusDays('2026-13-01', 1), isNull);
      expect(isoDateMinusDays('bad', 1), isNull);
      expect(isoDateMinusDays('2026-10-10', -1), isNull);
    });

    test('성공 시 날짜를 뺀다', () {
      expect(isoDateMinusDays('2026-10-10', 3), '2026-10-07');
      expect(isoDateMinusDays('2026-10-01', 1), '2026-09-30');
    });
  });

  group('nextReminderLabel', () {
    test('오늘 날짜가 잘못되었거나 결과가 나면 null 이다', () {
      expect(nextReminderLabel(today: 'bad', applicationEnd: '2099-01-01'), isNull);
      expect(
        nextReminderLabel(
          today: '2026-12-01',
          applicationEnd: '2099-01-01',
          record: const ApplicationRecord(stage: ApplicationStage.selected, updatedOn: '2026-11-01'),
        ),
        isNull,
      );
    });

    test('신청 완료인데 발표일이 없거나 지났으면 null 이다', () {
      expect(
        nextReminderLabel(
          today: '2026-12-10',
          record: const ApplicationRecord(stage: ApplicationStage.applied, updatedOn: '2026-12-01'),
        ),
        isNull,
      );
      expect(
        nextReminderLabel(
          today: '2026-12-10',
          record: const ApplicationRecord(
            stage: ApplicationStage.applied,
            updatedOn: '2026-12-01',
            resultDate: '2026-12-01',
          ),
        ),
        isNull,
      );
    });

    test('마감 전 알림이 없으면 null 이다', () {
      expect(nextReminderLabel(today: '2026-12-10'), isNull);
      expect(nextReminderLabel(today: '2026-12-10', applicationEnd: '2026-12-01'), isNull);
    });

    test('신청 완료면 결과 발표 알림을 보여 준다', () {
      expect(
        nextReminderLabel(
          today: '2026-12-10',
          applicationStart: '2026-11-01',
          applicationEnd: '2026-12-20',
          record: const ApplicationRecord(
            stage: ApplicationStage.applied,
            updatedOn: '2026-12-01',
            resultDate: '2026-12-15',
          ),
        ),
        '다음 알림: 결과 발표 2026.12.15 오전 9시',
      );
    });

    test('성공 시 가장 가까운 접수·마감 알림을 고른다', () {
      expect(
        nextReminderLabel(
          today: '2026-12-01',
          applicationStart: '2026-12-05',
          applicationEnd: '2026-12-20',
          deadlineLeadDays: 1,
        ),
        '다음 알림: 접수 시작 2026.12.05 오전 9시',
      );
      expect(
        nextReminderLabel(
          today: '2026-12-10',
          applicationStart: '2026-12-01',
          applicationEnd: '2026-12-20',
          deadlineLeadDays: 3,
        ),
        '다음 알림: 마감 3일 전 2026.12.17 오전 9시',
      );
      expect(
        nextReminderLabel(
          today: '2026-12-19',
          applicationEnd: '2026-12-20',
          deadlineLeadDays: 1,
        ),
        '다음 알림: 마감 하루 전 2026.12.19 오전 9시',
      );
      expect(
        nextReminderLabel(today: '2026-12-20', applicationEnd: '2026-12-20'),
        '다음 알림: 마감 당일 2026.12.20 오전 9시',
      );
    });
  });
}
